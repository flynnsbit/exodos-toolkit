import AppKit
import Foundation

struct Game: Identifiable, Hashable {
    var id: String { title }
    let title: String
    let dosname: String
    let displayName: String
    let year: String?
    let genres: [String]
    let hasCD: Bool
    let isFavorite: Bool
    let communityRank: Int?
    let communityRating: Double?
    let inTop300Pack: Bool
    let playlists: Set<String>

    // Precomputed lowercase search fields & AI cache slug (avoids 7,666+ allocations per redraw)
    let searchTitleLower: String
    let searchDosnameLower: String
    let searchGenresLower: [String]
    let aiCacheSlug: String

    init(
        title: String,
        dosname: String,
        genres: [String] = [],
        hasCD: Bool = false,
        yearOverride: String? = nil,
        isFavorite: Bool = false,
        communityRank: Int? = nil,
        communityRating: Double? = nil,
        inTop300Pack: Bool = false,
        playlists: Set<String> = []
    ) {
        self.title = title
        self.dosname = dosname
        let parsed = Game.splitTitleAndYear(title)
        self.displayName = parsed.name
        self.year = parsed.year ?? yearOverride
        self.genres = genres
        self.hasCD = hasCD
        self.isFavorite = isFavorite
        self.communityRank = communityRank
        self.communityRating = communityRating
        self.inTop300Pack = inTop300Pack
        self.playlists = playlists
        self.searchTitleLower = title.lowercased()
        self.searchDosnameLower = dosname.lowercased()
        self.searchGenresLower = genres.map { $0.lowercased() }
        self.aiCacheSlug = Game.computeAiCacheSlug(title: title, dosname: dosname)
    }

    /// Matches `ansi_studio._game_slug` on disk so cache checks are O(1) set lookups.
    static func computeAiCacheSlug(title: String, dosname: String) -> String {
        let rawBase = (dosname.isEmpty ? title : dosname)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        var slug = ""
        slug.reserveCapacity(min(rawBase.count, 64))
        var prevWasUnderscore = false
        for scalar in rawBase.unicodeScalars {
            let isAsciiAlnum = (scalar.value >= 48 && scalar.value <= 57) || (scalar.value >= 97 && scalar.value <= 122)
            if isAsciiAlnum {
                slug.unicodeScalars.append(scalar)
                prevWasUnderscore = false
            } else if !prevWasUnderscore && !slug.isEmpty {
                slug.append("_")
                prevWasUnderscore = true
            }
        }
        while slug.hasSuffix("_") { slug.removeLast() }
        if slug.isEmpty { slug = "game" }
        if slug.count > 64 { slug = String(slug.prefix(64)) }
        return slug
    }

    private static func splitTitleAndYear(_ title: String) -> (name: String, year: String?) {
        guard title.hasSuffix(")"),
              let openParen = title.lastIndex(of: "(")
        else {
            return (title, nil)
        }
        let yearStart = title.index(after: openParen)
        let yearEnd = title.index(before: title.endIndex)
        let candidate = String(title[yearStart..<yearEnd])
        guard candidate.count == 4, candidate.allSatisfy(\.isNumber) else {
            return (title, nil)
        }
        let name = String(title[..<openParen]).trimmingCharacters(in: .whitespaces)
        return (name.isEmpty ? title : name, candidate)
    }
}

enum Catalog {
    private struct MetaEntry {
        let genres: [String]
        let hasCD: Bool
        let year: String?
        let isFavorite: Bool
        let communityRank: Int?
        let communityRating: Double?
        let inTop300Pack: Bool
        let playlists: Set<String>
    }

    /// Load optional metadata TSV (`eXoDOSv6_metadata.tsv` or `eXoWin3xv2_metadata.tsv`) next to the CSV.
    private static func loadMetadata(nextTo csvPath: String, tsvName: String = "eXoDOSv6_metadata.tsv") -> [String: MetaEntry] {
        let metaURL = URL(fileURLWithPath: csvPath)
            .deletingLastPathComponent()
            .appendingPathComponent(tsvName)
        guard let text = try? String(contentsOf: metaURL, encoding: .utf8) else {
            return [:]
        }
        var map: [String: MetaEntry] = [:]
        map.reserveCapacity(8000)
        var isFirst = true
        for line in text.split(whereSeparator: \.isNewline) {
            if isFirst {
                isFirst = false
                if line.hasPrefix("dosname\t") { continue }
            }
            let cols = line.split(separator: "\t", omittingEmptySubsequences: false)
            guard cols.count >= 3 else { continue }
            let key = String(cols[0]).trimmingCharacters(in: .whitespaces).lowercased()
            if key.isEmpty { continue }
            let genres = cols[1]
                .split(separator: "|")
                .map { String($0).trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
            let hasCD = cols[2].trimmingCharacters(in: .whitespaces) == "1"
            let yearRaw = cols.count >= 4 ? String(cols[3]).trimmingCharacters(in: .whitespaces) : ""
            let year = (yearRaw.count == 4 && yearRaw.allSatisfy(\.isNumber)) ? yearRaw : nil
            let isFav = cols.count >= 5 && cols[4].trimmingCharacters(in: .whitespaces) == "1"
            let rank = cols.count >= 6 ? Int(cols[5].trimmingCharacters(in: .whitespaces)) : nil
            let rating = cols.count >= 7 ? Double(cols[6].trimmingCharacters(in: .whitespaces)) : nil
            let inTop300 = cols.count >= 8 && cols[7].trimmingCharacters(in: .whitespaces) == "1"
            let playlists: Set<String> = cols.count >= 9
                ? Set(cols[8].split(separator: "|").map { String($0).trimmingCharacters(in: .whitespaces).lowercased() }.filter { !$0.isEmpty })
                : []
            map[key] = MetaEntry(
                genres: genres,
                hasCD: hasCD,
                year: year,
                isFavorite: isFav,
                communityRank: rank,
                communityRating: rating,
                inTop300Pack: inTop300,
                playlists: playlists
            )
        }
        return map
    }

    /// Load `eXoDOSv6.csv` or `eXoWin3xv2.csv` (`Title (year);dosname`) enriched with bundled metadata TSV.
    static func load(csvPath: String, metadataTsvName: String = "eXoDOSv6_metadata.tsv") -> [Game] {
        guard let text = try? String(contentsOfFile: csvPath, encoding: .utf8) else {
            return []
        }
        let metadata = loadMetadata(nextTo: csvPath, tsvName: metadataTsvName)
        var games: [Game] = []
        games.reserveCapacity(8000)
        for line in text.split(whereSeparator: \.isNewline) {
            let raw = line.trimmingCharacters(in: .whitespaces)
            if raw.isEmpty || raw.hasPrefix("#") { continue }
            guard let semi = raw.firstIndex(of: ";") else { continue }
            let title = String(raw[..<semi].trimmingCharacters(in: .whitespaces))
            let dosname = String(raw[raw.index(after: semi)...].trimmingCharacters(in: .whitespaces))
            if title.isEmpty { continue }
            let meta = metadata[dosname.lowercased()]
            let titleLower = title.lowercased()
            let inferredCD = titleLower.contains("(cd-rom)") || titleLower.contains("(cd)")
            games.append(Game(
                title: title,
                dosname: dosname,
                genres: meta?.genres ?? [],
                hasCD: (meta?.hasCD ?? false) || inferredCD,
                yearOverride: meta?.year,
                isFavorite: meta?.isFavorite ?? false,
                communityRank: meta?.communityRank,
                communityRating: meta?.communityRating,
                inTop300Pack: meta?.inTop300Pack ?? false,
                playlists: meta?.playlists ?? []
            ))
        }
        games.sort {
            $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending
        }
        return games
    }
}

enum CollectionMode: String, CaseIterable, Identifiable {
    case exodos = "exodos"
    case exowin3x = "exowin3x"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .exodos: return "eXoDOS"
        case .exowin3x: return "eXoWin3x"
        }
    }

    var subtitle: String {
        switch self {
        case .exodos: return "MS-DOS v6"
        case .exowin3x: return "Windows 3.1 (S3)"
        }
    }

    var csvFilename: String {
        switch self {
        case .exodos: return "eXoDOSv6.csv"
        case .exowin3x: return "eXoWin3xv2.csv"
        }
    }

    var metadataTsvFilename: String {
        switch self {
        case .exodos: return "eXoDOSv6_metadata.tsv"
        case .exowin3x: return "eXoWin3xv2_metadata.tsv"
        }
    }

    var platformArg: String {
        switch self {
        case .exodos: return "dos"
        case .exowin3x: return "win3x"
        }
    }
}

enum OutputFormat: String, CaseIterable, Identifiable {
    case vhd = "vhd"
    case directZip = "direct_zip"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .vhd: return "Bootable VHD"
        case .directZip: return "MiSTer Direct-ZIP SD"
        }
    }

    var shortLabel: String {
        switch self {
        case .vhd: return "Bootable VHD"
        case .directZip: return "Direct-ZIP SD"
        }
    }
}

enum DirectZipCachePreset: Int, CaseIterable, Identifiable {
    case gb16 = 16
    case gb32 = 32
    case gb64 = 64
    case gb128 = 128

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .gb16: return "16 GB (Small SD Card)"
        case .gb32: return "32 GB (Recommended)"
        case .gb64: return "64 GB (Large SD Card)"
        case .gb128: return "128 GB (Multi-CD Heavy)"
        }
    }
}

struct DetectedMisterSdRoot: Identifiable, Hashable {
    var id: String { path }
    let path: String
    let freeBytes: Int64?

    var displayLabel: String {
        let name = URL(fileURLWithPath: path).lastPathComponent
        if let free = freeBytes {
            return "\(name) (\(HostTools.formatBytes(free)) free)"
        }
        return name
    }
}

struct DirectZipEstimate: Equatable {
    let requestedCount: Int
    let matchedCount: Int
    let missingCount: Int
    let missingTitles: [String]
    let confFoundCount: Int
    let oversizedFat32Count: Int
    let totalZipBytes: Int64
    let alreadyPresentCount: Int
    let bytesToCopy: Int64
    let cacheGb: Int
    let cacheBytes: Int64
    let recommendedTotalBytes: Int64
    let destMode: String
    let destExportRoot: String
    let destGamesDir: String
    let destSdRoot: String
    let destFreeBytes: Int64?
    let fitsCopy: Bool
    let fitsWithCache: Bool

    var isDirectSdTarget: Bool {
        destMode != "staging_folder"
    }
}

enum TargetCore: String, CaseIterable, Identifiable {
    case misterAO486 = "ao486"
    case misterPCXT = "pcxt"
    case picoMEM = "picomem"
    case picoGUS = "picogus"
    case picoIDE = "picoide"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .misterAO486: return "MiSTer FPGA — AO486 Core"
        case .misterPCXT: return "MiSTer FPGA — PCXT Core (8088)"
        case .picoMEM: return "Retro PC — PicoMEM"
        case .picoGUS: return "Retro PC — PicoGUS"
        case .picoIDE: return "Retro PC — PicoIDE / ZuluIDE"
        }
    }

    var shortLabel: String {
        switch self {
        case .misterAO486: return "MiSTer AO486"
        case .misterPCXT: return "MiSTer PCXT"
        case .picoMEM: return "PicoMEM"
        case .picoGUS: return "PicoGUS"
        case .picoIDE: return "PicoIDE / ZuluIDE"
        }
    }

    var icon: String {
        switch self {
        case .misterAO486: return "cpu.fill"
        case .misterPCXT: return "cpu"
        case .picoMEM: return "memorychip"
        case .picoGUS: return "waveform.circle"
        case .picoIDE: return "externaldrive.connected.to.line.below"
        }
    }

    var subtitle: String {
        switch self {
        case .misterAO486:
            return "486-class MiSTer core. External cd/ and floppy/ via IMGTRY/IMGSET, Sound Blaster 16 (IRQ 7), and mt32-pi MIDI."
        case .misterPCXT:
            return "8088/XT-class MiSTer core for early 1980s DOS titles. Disables 386+ QEMM; pair with MS-DOS 6.22 or FreeDOS."
        case .picoMEM:
            return "ISA PicoMEM expansion card. Uses PMINIT audio init and BIOS-attached VHD/IMG disks."
        case .picoGUS:
            return "ISA PicoGUS sound & CD card. Adds CDMKE.SYS + MSCDEX, PGUSINIT, and PGUSCD USB CD mounting."
        case .picoIDE:
            return "IDE optical/storage emulator (PicoIDE / ZuluIDE). Adds CDMKE.SYS + MSCDEX and CD image helpers for real retro PCs."
        }
    }

    var recipeTarget: String {
        switch self {
        case .misterAO486, .misterPCXT: return "mister"
        case .picoMEM: return "picomem"
        case .picoGUS: return "picogus"
        case .picoIDE: return "picoide"
        }
    }

    var installDestinationHint: String {
        switch self {
        case .misterAO486:
            return "Copy the .vhd file and any cd/ or floppy/ folder to /media/fat/games/AO486/ on your MiSTer SD card."
        case .misterPCXT:
            return "Copy the .vhd and any floppy/ folder to /media/fat/games/PCXT/ on your MiSTer SD card."
        case .picoMEM:
            return "Copy the .vhd onto your PicoMEM microSD card and mount it as HDD0 in PicoMEM BIOS setup."
        case .picoGUS:
            return "Attach the .vhd to your retro PC storage and copy any cd/ images to the root of your PicoGUS FAT32 USB drive."
        case .picoIDE:
            return "Attach the .vhd to your retro PC and copy any cd/ images to your PicoIDE or ZuluIDE FAT32 SD card."
        }
    }

    var supports386MemoryManagers: Bool {
        self != .misterPCXT
    }

    var badgeText: String? {
        self == .misterAO486 ? "Recommended" : nil
    }
}

enum AudioMode: String, CaseIterable, Identifiable {
    case sb = "sb"
    case gus = "gus"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .sb: return "Sound Blaster 16 (A220 I7 D1 H5)"
        case .gus: return "Gravis UltraSound (GUS / PicoGUS)"
        }
    }

    var shortLabel: String {
        switch self {
        case .sb: return "Sound Blaster 16"
        case .gus: return "Gravis UltraSound"
        }
    }
}

enum SingleGameLaunchMode: String, CaseIterable, Identifiable {
    case direct = "auto"
    case mymenu = "mymenu"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .direct: return "Boot straight into game (keep sound menu)"
        case .mymenu: return "Always boot MyMenu (even for 1 game)"
        }
    }
}

enum DosBase: String, CaseIterable, Identifiable {
    case msdos71 = "msdos71"
    case freedos = "freedos"
    case msdos622 = "msdos622"

    var id: String { rawValue }

    var menuTitle: String {
        switch self {
        case .msdos71: return "MS-DOS 7.1 (Win95 OSR2 · FAT32)"
        case .freedos: return "FreeDOS (Built-in · FAT32)"
        case .msdos622: return "MS-DOS 6.22 (FAT16 · ≤ 1.9 GB)"
        }
    }

    var shortLabel: String {
        switch self {
        case .msdos71: return "MS-DOS 7.1"
        case .freedos: return "FreeDOS"
        case .msdos622: return "MS-DOS 6.22 (≤ 1.9 GB)"
        }
    }

    var note: String {
        switch self {
        case .msdos71:
            return "Best game compatibility with FAT32 (no 2 GB VHD cap). Requires your Win95 OSR2 Boot.img."
        case .freedos:
            return "Built-in open-source DOS with FAT32 support — ready to test immediately with no floppy needed."
        case .msdos622:
            return "Classic MS-DOS 6.22. Limited to FAT16 (~1.9 GB max VHD size; best for single or small packs)."
        }
    }
}

enum HostTools {
    static let home = FileManager.default.homeDirectoryForCurrentUser.path

    static let vhdTools = [
        "qemu-img",
        "qemu-system-i386",
        "mformat",
        "mcopy",
        "mmd",
        "mattrib",
        "cabextract",
    ]

    static func requiredTools(for dosBase: DosBase) -> [String] {
        switch dosBase {
        case .msdos71:
            return vhdTools
        case .freedos, .msdos622:
            return ["qemu-img", "mformat", "mcopy", "mmd", "mattrib"]
        }
    }

    static var bundledRuntimeRoot: String? {
        Bundle.main.resourceURL?.appendingPathComponent("runtime").path
    }

    static var bundledRuntimeBin: String? {
        guard let root = bundledRuntimeRoot else { return nil }
        let bin = "\(root)/bin"
        return FileManager.default.fileExists(atPath: bin) ? bin : nil
    }

    static var bundledRuntimePython: String? {
        guard let root = bundledRuntimeRoot else { return nil }
        let py = "\(root)/py/bin/python3"
        return FileManager.default.isExecutableFile(atPath: py) ? py : nil
    }

    static var bundledDosassetsRoot: String? {
        guard let root = Bundle.main.resourceURL?.appendingPathComponent("dosassets").path else {
            return nil
        }
        return FileManager.default.fileExists(atPath: root) ? root : nil
    }

    static var runtimeRoot: String {
        let primary = "\(home)/.exodos-toolkit"
        let legacy = "\(home)/.mister-dos-pack"
        if FileManager.default.fileExists(atPath: primary) {
            return primary
        }
        if FileManager.default.fileExists(atPath: legacy) {
            return legacy
        }
        return primary
    }
    static var runtimePython: String { "\(runtimeRoot)/py/bin/python3" }
    static var managedDosassetsRoot: String { "\(runtimeRoot)/dosassets" }

    static func searchDirectories() -> [String] {
        var dirs: [String] = []
        if let bundledBin = bundledRuntimeBin {
            dirs.append(bundledBin)
        }
        dirs.append(contentsOf: [
            "\(home)/.exodos-toolkit/prefix/bin",
            "\(home)/.exodos-toolkit/bin",
            "\(home)/.mister-dos-pack/prefix/bin",
            "\(home)/.mister-dos-pack/bin",
            "\(home)/Projects/dosforge/.venv/bin",
            "/opt/homebrew/bin",
            "/usr/local/bin",
            "/opt/local/bin",
            "\(home)/.local/bin",
            "/usr/bin",
            "/bin",
        ])
        return dirs
    }

    /// Converter checkout shipped inside the app, then the local Projects tree.
    static func defaultConverter() -> String? {
        if let bundled = Bundle.main.resourceURL?.appendingPathComponent("ExoDOSConverter").path,
           FileManager.default.fileExists(atPath: "\(bundled)/packcli/__main__.py") {
            return bundled
        }
        let projects = "\(home)/Projects/ExoDOSConverter"
        if FileManager.default.fileExists(atPath: "\(projects)/packcli/__main__.py") {
            return projects
        }
        return nil
    }

    static func dosforgeSource() -> String {
        if let bundled = Bundle.main.resourceURL?.appendingPathComponent("dosforge/src").path,
           FileManager.default.fileExists(atPath: "\(bundled)/dosforge/__init__.py") {
            return bundled
        }
        return "\(home)/Projects/dosforge/src"
    }

    static func installScript() -> String? {
        if let bundled = Bundle.main.url(forResource: "install-runtime", withExtension: "sh")?.path,
           FileManager.default.isExecutableFile(atPath: bundled) || FileManager.default.fileExists(atPath: bundled) {
            return bundled
        }
        let dev = "\(home)/Projects/exodos-toolkit/macos/ExoDOSToolkit/scripts/install-runtime.sh"
        if FileManager.default.fileExists(atPath: dev) {
            return dev
        }
        return nil
    }

    static func pathEnvironment() -> String {
        var parts = searchDirectories()
        if let existing = ProcessInfo.processInfo.environment["PATH"], !existing.isEmpty {
            parts.append(existing)
        }
        return parts.joined(separator: ":")
    }

    static func locate(_ name: String) -> String? {
        for directory in searchDirectories() {
            let path = "\(directory)/\(name)"
            if FileManager.default.isExecutableFile(atPath: path) {
                return path
            }
        }
        return nil
    }

    static func pythonVersionOK(_ path: String) -> Bool {
        guard FileManager.default.isExecutableFile(atPath: path) else { return false }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = [
            "-c",
            "import sys; raise SystemExit(0 if sys.version_info >= (3, 10) else 1)",
        ]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus == 0
        } catch {
            return false
        }
    }

    /// Prefer the app-bundled runtime Python, then managed runtime, then dosforge virtualenv, then uv/PATH.
    static func findPython() -> String? {
        var candidates: [String] = []
        if let bundled = bundledRuntimePython {
            candidates.append(bundled)
        }
        candidates.append(contentsOf: [
            runtimePython,
            "\(home)/Projects/dosforge/.venv/bin/python3",
            "\(home)/Projects/dosforge/.venv/bin/python3.12",
        ])
        for candidate in candidates where pythonVersionOK(candidate) {
            return candidate
        }
        if let uv = locate("uv") {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: uv)
            process.arguments = ["python", "find", "3.12"]
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = FileHandle.nullDevice
            if (try? process.run()) != nil {
                process.waitUntilExit()
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                let found = String(data: data, encoding: .utf8)?
                    .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                if process.terminationStatus == 0, pythonVersionOK(found) {
                    return found
                }
            }
        }
        for name in ["python3.13", "python3.12", "python3.11", "python3.10", "python3"] {
            if let path = locate(name), pythonVersionOK(path) {
                return path
            }
        }
        return nil
    }

    /// Normalize if a user picked `.../eXoDOS/eXo/eXoDOS` or `.../eXoDOS/eXo` instead of the root.
    static func normalizeCollectionRoot(_ path: String) -> String {
        let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        let url = URL(fileURLWithPath: trimmed).standardizedFileURL
        if FileManager.default.fileExists(atPath: url.appendingPathComponent("eXo/eXoDOS").path) {
            return url.path
        }
        let parent = url.deletingLastPathComponent()
        if FileManager.default.fileExists(atPath: parent.appendingPathComponent("eXo/eXoDOS").path) {
            return parent.path
        }
        let grandParent = parent.deletingLastPathComponent()
        if FileManager.default.fileExists(atPath: grandParent.appendingPathComponent("eXo/eXoDOS").path) {
            return grandParent.path
        }
        return url.path
    }

    /// Normalize if a user picked `.../eXoWin3x/eXo/eXoWin3x` or `.../eXoWin3x/eXo` instead of the root.
    static func normalizeWin3xCollectionRoot(_ path: String) -> String {
        let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        let url = URL(fileURLWithPath: trimmed).standardizedFileURL
        let fm = FileManager.default
        let hasWin3x: (URL) -> Bool = { dir in
            fm.fileExists(atPath: dir.appendingPathComponent("eXo/eXoWin3x").path)
                || fm.fileExists(atPath: dir.appendingPathComponent("eXo/eXoWin3X").path)
        }
        if hasWin3x(url) { return url.path }
        let parent = url.deletingLastPathComponent()
        if hasWin3x(parent) { return parent.path }
        let grandParent = parent.deletingLastPathComponent()
        if hasWin3x(grandParent) { return grandParent.path }
        return url.path
    }

    static func win3xCollectionZipsDir(_ path: String) -> String? {
        let norm = normalizeWin3xCollectionRoot(path)
        guard !norm.isEmpty else { return nil }
        let fm = FileManager.default
        for sub in ["eXo/eXoWin3x", "eXo/eXoWin3X"] {
            let full = URL(fileURLWithPath: norm).appendingPathComponent(sub).path
            if fm.fileExists(atPath: full) {
                return full
            }
        }
        return nil
    }

    /// Locate a ready W3XSTART MS-DOS 7.1 base (cached dos71_base, exowin3x_base.zip, or Win95 OSR2 Boot.img).
    static func win3xBootBaseStatus(dosassets: String, converter: String) -> (ok: Bool, detail: String, technical: String?) {
        let fm = FileManager.default
        let cachedBase = "\(home)/Library/Caches/eXoDOS Toolkit/win3x/dos71_base"
        let baseCandidates = [
            cachedBase,
            "\(dosassets)/dos71_base",
            "\(dosassets)/win3x_base",
            dosassets,
            "\(managedDosassetsRoot)/dos71_base",
        ]
        for cand in baseCandidates where !cand.isEmpty {
            if fm.fileExists(atPath: "\(cand)/mbr.bin"),
               fm.fileExists(atPath: "\(cand)/vbr0.bin"),
               fm.fileExists(atPath: "\(cand)/vbr2.bin"),
               fm.fileExists(atPath: "\(cand)/root/IO.SYS") {
                return (true, "W3XSTART MS-DOS 7.1 base cached & ready", displayPath(cand))
            }
        }
        let zipCandidates = [
            dosassets.lowercased().hasSuffix(".zip") ? dosassets : "\(dosassets)/exowin3x_base.zip",
            "\(converter)/data/mister/exowin3x_base.zip",
            "\(managedDosassetsRoot)/exowin3x_base.zip",
        ]
        for z in zipCandidates where !z.isEmpty && fm.fileExists(atPath: z) {
            return (true, "exowin3x_base.zip ready (extracts automatically)", displayPath(z))
        }
        if let bootImg = msdos71BootImage(dosassets: dosassets) {
            return (true, "Win95 OSR2 Boot.img ready (auto-patches W3XSTART)", displayPath(bootImg))
        }
        return (
            false,
            "Choose your Windows 95 OSR2 Boot.img (or exowin3x_base.zip) to build FAT32 Windows 3.1 VHDs.",
            nil
        )
    }

    /// Find an MS-DOS 7.1 / Win95 OSR2 boot floppy image inside a dosassets root,
    /// a `w95`/`msdos71` folder, or directly at a selected `.img`/`.ima` file.
    static func msdos71BootImage(dosassets: String) -> String? {
        let trimmed = dosassets.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: trimmed, isDirectory: &isDir) else {
            return nil
        }
        if !isDir.boolValue {
            let ext = URL(fileURLWithPath: trimmed).pathExtension.lowercased()
            return (ext == "img" || ext == "ima") ? trimmed : nil
        }
        let root = URL(fileURLWithPath: trimmed)
        let preferredNames = ["Boot.img", "BOOT.IMG", "boot.img", "BOOT.IMA", "boot.ima"]
        for sub in ["w95", "msdos71", ""] {
            let dir = sub.isEmpty ? root : root.appendingPathComponent(sub)
            for name in preferredNames {
                let url = dir.appendingPathComponent(name)
                if FileManager.default.fileExists(atPath: url.path) {
                    return url.path
                }
            }
            if let entries = try? FileManager.default.contentsOfDirectory(atPath: dir.path) {
                for entry in entries.sorted() {
                    let ext = (entry as NSString).pathExtension.lowercased()
                    if ext == "img" || ext == "ima" {
                        return dir.appendingPathComponent(entry).path
                    }
                }
            }
        }
        return nil
    }

    /// Stage a user-selected `.img`/`.ima` boot floppy into `~/.exodos-toolkit/dosassets/w95/Boot.img`
    /// so non-developers never have to create `w95/Boot.img` manually.
    static func stageBootDiskImage(from fileURL: URL) throws -> String {
        let w95Dir = URL(fileURLWithPath: managedDosassetsRoot).appendingPathComponent("w95")
        try FileManager.default.createDirectory(at: w95Dir, withIntermediateDirectories: true)
        let dest = w95Dir.appendingPathComponent("Boot.img")
        if FileManager.default.fileExists(atPath: dest.path) {
            try FileManager.default.removeItem(at: dest)
        }
        try FileManager.default.copyItem(at: fileURL, to: dest)
        return managedDosassetsRoot
    }

    /// Find FreeDOS assets (either in user dosassets, app-bundled dosassets, or local Projects/dosforge).
    static func freedosAssetsRoot(dosassets: String) -> String? {
        let candidates = [
            dosassets.trimmingCharacters(in: .whitespacesAndNewlines),
            bundledDosassetsRoot ?? "",
            managedDosassetsRoot,
            "\(home)/Projects/dosforge/dosassets",
        ]
        for root in candidates where !root.isEmpty {
            let url = URL(fileURLWithPath: root)
            if FileManager.default.fileExists(atPath: url.appendingPathComponent("freedos/KERNEL.SYS").path) {
                return root
            }
            if FileManager.default.fileExists(atPath: url.appendingPathComponent("KERNEL.SYS").path) {
                return url.deletingLastPathComponent().path
            }
        }
        return nil
    }

    /// Find MS-DOS 6.22 install disk images (Disk1.img / Disk1.ima) inside dosassets/msdos622 or root.
    static func msdos622BootImage(dosassets: String) -> (root: String, diskCount: Int)? {
        let candidates = [
            dosassets.trimmingCharacters(in: .whitespacesAndNewlines),
            managedDosassetsRoot,
            "\(home)/Projects/dosforge/dosassets",
        ]
        for root in candidates where !root.isEmpty {
            let base = URL(fileURLWithPath: root)
            for sub in ["msdos622", ""] {
                let dir = sub.isEmpty ? base : base.appendingPathComponent(sub)
                guard let entries = try? FileManager.default.contentsOfDirectory(atPath: dir.path) else {
                    continue
                }
                let imgs = entries.filter { entry in
                    let ext = (entry as NSString).pathExtension.lowercased()
                    return ext == "img" || ext == "ima"
                }
                if !imgs.isEmpty {
                    let effectiveRoot = sub.isEmpty ? base.deletingLastPathComponent().path : root
                    return (effectiveRoot, imgs.count)
                }
            }
        }
        return nil
    }

    /// Stage user-selected MS-DOS 6.22 disk images (Disk1-3.img/.ima) into ~/.exodos-toolkit/dosassets/msdos622/.
    static func stageMsdos622Disks(from urls: [URL]) throws -> String {
        let destDir = URL(fileURLWithPath: managedDosassetsRoot).appendingPathComponent("msdos622")
        try FileManager.default.createDirectory(at: destDir, withIntermediateDirectories: true)
        for url in urls {
            let dest = destDir.appendingPathComponent(url.lastPathComponent)
            if FileManager.default.fileExists(atPath: dest.path) {
                try FileManager.default.removeItem(at: dest)
            }
            try FileManager.default.copyItem(at: url, to: dest)
        }
        return managedDosassetsRoot
    }

    static func displayPath(_ path: String) -> String {
        let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        if trimmed.hasPrefix(home) {
            return "~" + trimmed.dropFirst(home.count)
        }
        return trimmed
    }

    static func formatBytes(_ bytes: Int64) -> String {
        let b = max(Int64(0), bytes)
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB, .useTB]
        formatter.countStyle = .binary
        formatter.includesUnit = true
        return formatter.string(fromByteCount: b)
    }

    static func freeSpaceBytes(at path: String) -> Int64? {
        let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        var url = URL(fileURLWithPath: trimmed)
        let fm = FileManager.default
        for _ in 0..<12 {
            if fm.fileExists(atPath: url.path) {
                if let vals = try? url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeAvailableCapacityKey]) {
                    if let important = vals.volumeAvailableCapacityForImportantUsage, important > 0 {
                        return important
                    }
                    if let avail = vals.volumeAvailableCapacity {
                        return Int64(avail)
                    }
                }
                return nil
            }
            let parent = url.deletingLastPathComponent()
            if parent.path == url.path { break }
            url = parent
        }
        return nil
    }

    static func isMisterSdRoot(_ path: String) -> Bool {
        let fm = FileManager.default
        guard let items = try? fm.contentsOfDirectory(atPath: path) else { return false }
        let lower = Set(items.map { $0.lowercased() })
        if lower.contains("mister.ini") || lower.contains("downloader.ini")
            || lower.contains("mister") || lower.contains("mister_exo")
            || lower.contains("_computer") || lower.contains("_console") {
            return true
        }
        if lower.contains("games") {
            let gPath = "\(path)/games"
            for sub in ["Z486", "AO486", "eXoDOS", "eXoWin3x"] {
                if fm.fileExists(atPath: "\(gPath)/\(sub)") { return true }
            }
        }
        return false
    }

    static func detectMisterSdRoots() -> [DetectedMisterSdRoot] {
        let fm = FileManager.default
        guard let vols = try? fm.contentsOfDirectory(atPath: "/Volumes") else { return [] }
        var found: [DetectedMisterSdRoot] = []
        for vol in vols.sorted() where !vol.hasPrefix(".") {
            let base = "/Volumes/\(vol)"
            if isMisterSdRoot(base) {
                found.append(DetectedMisterSdRoot(path: base, freeBytes: freeSpaceBytes(at: base)))
            }
        }
        return found
    }

    @MainActor
    static func revealInFinder(_ path: String) {
        let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let url = URL(fileURLWithPath: trimmed)
        if FileManager.default.fileExists(atPath: trimmed) {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } else {
            let parent = url.deletingLastPathComponent()
            if FileManager.default.fileExists(atPath: parent.path) {
                NSWorkspace.shared.open(parent)
            }
        }
    }
}
