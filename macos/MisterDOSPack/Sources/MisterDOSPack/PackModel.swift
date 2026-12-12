import AppKit
import Foundation

struct PreflightItem: Identifiable {
    let id: String
    let title: String
    let ok: Bool
    let detail: String
    let technicalDetail: String?
}

enum GameFilterMode: String, CaseIterable, Identifiable {
    case all = "All"
    case selected = "Selected"
    var id: String { rawValue }
}

enum CDFilterMode: String, CaseIterable, Identifiable {
    case all = "All Media"
    case cdOnly = "CD Games"
    case noCD = "No CD"
    var id: String { rawValue }
}

struct FacetCount: Identifiable, Hashable {
    var id: String { name }
    let name: String
    let count: Int
}

enum BuildOutcome: Equatable {
    case idle
    case running(phase: String)
    case succeeded(packDir: String, vhdPath: String?)
    case failed(summary: String)
    case cancelled
}

@MainActor
final class PackModel: ObservableObject {
    @Published var converter: String
    @Published var collection: String
    @Published var dosassets: String
    @Published var output: String
    @Published var targetCore: TargetCore
    @Published var dosBase: DosBase
    @Published var audioMode: AudioMode
    @Published var singleGameLaunchMode: SingleGameLaunchMode
    @Published var saveBufferPercent: Int
    @Published var includeQemm: Bool
    @Published var generateReadmeAns: Bool
    @Published var hasCompletedWizard: Bool
    @Published var showWizard = false
    @Published var packName: String = ""
    @Published var query = ""
    @Published var filterMode: GameFilterMode = .all
    @Published var selectedGenres = Set<String>()
    @Published var selectedYears = Set<String>()
    @Published var cdFilter: CDFilterMode = .all
    @Published var availableGenres: [FacetCount] = []
    @Published var availableYears: [FacetCount] = []
    @Published var totalCDGames: Int = 0
    @Published var games: [Game] = []
    @Published var selection = Set<String>()
    @Published var log = ""
    @Published var running = false
    @Published var isInstallingTools = false
    @Published var catalogNote = ""
    @Published var pythonPath = ""
    @Published var missingTools: [String] = []
    @Published var buildOutcome: BuildOutcome = .idle
    @Published var logExpanded = false
    @Published var showSetupDetails = false
    @Published var transientError: String?

    private var process: Process?
    private var cancelledByUser = false
    private var detectedPackDir: String?
    private var detectedVhdPath: String?
    private var lastErrorLine: String?

    init() {
        let defaults = UserDefaults.standard
        let home = HostTools.home

        let storedConverter = defaults.string(forKey: "converter") ?? ""
        if !storedConverter.isEmpty,
           FileManager.default.fileExists(atPath: "\(storedConverter)/packcli/__main__.py") {
            converter = storedConverter
        } else {
            converter = HostTools.defaultConverter() ?? "\(home)/Projects/ExoDOSConverter"
        }

        let mounted = "/Volumes/exodos/eXoDOS"
        let storedCollection = defaults.string(forKey: "collection") ?? ""
        if !storedCollection.isEmpty {
            collection = HostTools.normalizeCollectionRoot(storedCollection)
        } else if FileManager.default.fileExists(atPath: "\(mounted)/eXo/eXoDOS") {
            collection = mounted
        } else {
            collection = ""
        }

        let storedAssets = defaults.string(forKey: "dosassets") ?? ""
        if !storedAssets.isEmpty, HostTools.msdos71BootImage(dosassets: storedAssets) != nil {
            dosassets = storedAssets
        } else if HostTools.msdos71BootImage(dosassets: HostTools.managedDosassetsRoot) != nil {
            dosassets = HostTools.managedDosassetsRoot
        } else {
            let devAssets = "\(home)/Projects/dosforge/dosassets"
            if HostTools.msdos71BootImage(dosassets: devAssets) != nil {
                dosassets = devAssets
            } else {
                dosassets = storedAssets
            }
        }

        let storedOutput = defaults.string(forKey: "output") ?? ""
        output = storedOutput.isEmpty ? "\(home)/MisterPacks" : storedOutput
        targetCore = TargetCore(rawValue: defaults.string(forKey: "targetCore") ?? "") ?? .misterAO486
        dosBase = DosBase(rawValue: defaults.string(forKey: "dosBase") ?? "") ?? .msdos71
        audioMode = AudioMode(rawValue: defaults.string(forKey: "audioMode") ?? "") ?? .sb
        singleGameLaunchMode = SingleGameLaunchMode(rawValue: defaults.string(forKey: "singleGameLaunchMode") ?? "") ?? .direct
        let storedBuffer = defaults.object(forKey: "saveBufferPercent") as? Int
        saveBufferPercent = (storedBuffer != nil && storedBuffer! >= 5 && storedBuffer! <= 50) ? storedBuffer! : 10
        includeQemm = (defaults.object(forKey: "includeQemm") as? Bool) ?? true
        generateReadmeAns = (defaults.object(forKey: "generateReadmeAns") as? Bool) ?? true
        hasCompletedWizard = defaults.bool(forKey: "hasCompletedWizard")
        // Never persist packName across launches so old pack names don't silently overwrite new packs.
        packName = ""
    }

    func save() {
        let defaults = UserDefaults.standard
        defaults.set(converter, forKey: "converter")
        defaults.set(collection, forKey: "collection")
        defaults.set(dosassets, forKey: "dosassets")
        defaults.set(output, forKey: "output")
        defaults.set(targetCore.rawValue, forKey: "targetCore")
        defaults.set(dosBase.rawValue, forKey: "dosBase")
        defaults.set(audioMode.rawValue, forKey: "audioMode")
        defaults.set(singleGameLaunchMode.rawValue, forKey: "singleGameLaunchMode")
        defaults.set(saveBufferPercent, forKey: "saveBufferPercent")
        defaults.set(includeQemm, forKey: "includeQemm")
        defaults.set(generateReadmeAns, forKey: "generateReadmeAns")
        defaults.set(hasCompletedWizard, forKey: "hasCompletedWizard")
    }

    func selectTargetCore(_ core: TargetCore) {
        targetCore = core
        if core == .misterPCXT {
            includeQemm = false
            if dosBase == .msdos71 {
                dosBase = .freedos
            }
            if audioMode == .gus {
                audioMode = .sb
            }
        } else if core == .picoGUS {
            audioMode = .gus
        } else if core == .misterAO486 {
            includeQemm = true
            audioMode = .sb
        }
        save()
        refreshEnvironment()
    }

    func completeWizard() {
        hasCompletedWizard = true
        showWizard = false
        save()
        refreshEnvironment()
    }

    func openWizardIfNeededOnLaunch() {
        if !hasCompletedWizard && !allPreflightOK {
            showWizard = true
        }
    }

    var csvPath: String {
        URL(fileURLWithPath: converter)
            .appendingPathComponent("data/eXoDOSv6.csv")
            .path
    }

    func reloadCatalog() {
        let loaded = Catalog.load(csvPath: csvPath)
        games = loaded
        let validTitles = Set(loaded.map(\.title))
        selection = selection.intersection(validTitles)

        var genreCounts: [String: Int] = [:]
        var yearCounts: [String: Int] = [:]
        var cdCount = 0
        for game in loaded {
            if game.hasCD { cdCount += 1 }
            for g in game.genres {
                genreCounts[g, default: 0] += 1
            }
            if let y = game.year {
                yearCounts[y, default: 0] += 1
            }
        }
        availableGenres = genreCounts
            .map { FacetCount(name: $0.key, count: $0.value) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        availableYears = yearCounts
            .map { FacetCount(name: $0.key, count: $0.value) }
            .sorted { $0.name < $1.name }
        totalCDGames = cdCount

        selectedGenres = selectedGenres.intersection(Set(genreCounts.keys))
        selectedYears = selectedYears.intersection(Set(yearCounts.keys))

        if loaded.isEmpty {
            catalogNote = "No games loaded"
        } else {
            catalogNote = "\(loaded.count.formatted()) games"
        }
    }

    func refreshEnvironment() {
        pythonPath = HostTools.findPython() ?? ""
        missingTools = HostTools.requiredTools(for: dosBase).filter { HostTools.locate($0) == nil }
    }

    var hasActiveFilters: Bool {
        !selectedGenres.isEmpty || !selectedYears.isEmpty || cdFilter != .all
    }

    func clearFilters() {
        selectedGenres.removeAll()
        selectedYears.removeAll()
        cdFilter = .all
    }

    func toggleGenre(_ genre: String) {
        if selectedGenres.contains(genre) {
            selectedGenres.remove(genre)
        } else {
            selectedGenres.insert(genre)
        }
    }

    func toggleYear(_ year: String) {
        if selectedYears.contains(year) {
            selectedYears.remove(year)
        } else {
            selectedYears.insert(year)
        }
    }

    func toggleYearRange(_ startYear: Int, _ endYear: Int) {
        let matching = availableYears
            .map(\.name)
            .filter { y in
                guard let n = Int(y) else { return false }
                return n >= startYear && n <= endYear
            }
        let matchingSet = Set(matching)
        guard !matchingSet.isEmpty else { return }
        if matchingSet.isSubset(of: selectedYears) {
            selectedYears.subtract(matchingSet)
        } else {
            selectedYears.formUnion(matchingSet)
        }
    }

    func isYearRangeFullySelected(_ startYear: Int, _ endYear: Int) -> Bool {
        let matching = availableYears
            .map(\.name)
            .filter { y in
                guard let n = Int(y) else { return false }
                return n >= startYear && n <= endYear
            }
        guard !matching.isEmpty else { return false }
        return Set(matching).isSubset(of: selectedYears)
    }

    var filtered: [Game] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return games.filter { game in
            if filterMode == .selected && !selection.contains(game.title) {
                return false
            }
            switch cdFilter {
            case .all:
                break
            case .cdOnly:
                if !game.hasCD { return false }
            case .noCD:
                if game.hasCD { return false }
            }
            if !selectedGenres.isEmpty {
                if !game.genres.contains(where: { selectedGenres.contains($0) }) {
                    return false
                }
            }
            if !selectedYears.isEmpty {
                guard let y = game.year, selectedYears.contains(y) else { return false }
            }
            if !needle.isEmpty {
                let matchesTitle = game.title.lowercased().contains(needle)
                let matchesDosname = game.dosname.lowercased().contains(needle)
                let matchesGenre = game.genres.contains { $0.lowercased().contains(needle) }
                if !(matchesTitle || matchesDosname || matchesGenre) {
                    return false
                }
            }
            return true
        }
    }

    var selectedGames: [Game] {
        games.filter { selection.contains($0.title) }
    }

    var selectedCDCount: Int {
        selectedGames.filter(\.hasCD).count
    }

    func toggleSelection(_ game: Game) {
        if selection.contains(game.title) {
            selection.remove(game.title)
        } else {
            selection.insert(game.title)
        }
    }

    func removeFromSelection(_ title: String) {
        selection.remove(title)
    }

    func selectShown() {
        for game in filtered {
            selection.insert(game.title)
        }
    }

    func clearSelection() {
        selection.removeAll()
        if filterMode == .selected {
            filterMode = .all
        }
    }

    var effectivePackName: String {
        let trimmed = packName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        if selection.count == 1, let only = selection.first {
            return Game(title: only, dosname: "").displayName
        }
        return "DOS Pack"
    }

    var sanitizedOutputName: String {
        safeFileName(effectivePackName)
    }

    var expectedPackPreviewPath: String {
        let outDisplay = HostTools.displayPath(output)
        let folder = sanitizedOutputName
        return "\(outDisplay)/ao486/\(folder)/\(folder).vhd"
    }

    var preflight: [PreflightItem] {
        var items: [PreflightItem] = []

        // 1. eXoDOS collection
        let normalizedCol = HostTools.normalizeCollectionRoot(collection)
        let exoPath = URL(fileURLWithPath: normalizedCol).appendingPathComponent("eXo/eXoDOS").path
        let collectionOK = !normalizedCol.isEmpty && FileManager.default.fileExists(atPath: exoPath)
        items.append(PreflightItem(
            id: "collection",
            title: "eXoDOS folder",
            ok: collectionOK,
            detail: collectionOK
                ? HostTools.displayPath(normalizedCol)
                : "Choose your main eXoDOS folder (containing eXo/eXoDOS).",
            technicalDetail: collectionOK ? exoPath : nil
        ))

        // 2. DOS boot media (adapts to selected DOS base)
        switch dosBase {
        case .msdos71:
            if let image = HostTools.msdos71BootImage(dosassets: dosassets) {
                items.append(PreflightItem(
                    id: "dos",
                    title: "DOS 7.1 boot disk",
                    ok: true,
                    detail: URL(fileURLWithPath: image).lastPathComponent,
                    technicalDetail: HostTools.displayPath(image)
                ))
            } else {
                items.append(PreflightItem(
                    id: "dos",
                    title: "DOS 7.1 boot disk",
                    ok: false,
                    detail: "Choose your Windows 95 OSR2 Boot.img file (or switch DOS base to FreeDOS to test immediately).",
                    technicalDetail: nil
                ))
            }
        case .freedos:
            if let fdRoot = HostTools.freedosAssetsRoot(dosassets: dosassets) {
                items.append(PreflightItem(
                    id: "dos",
                    title: "FreeDOS boot files",
                    ok: true,
                    detail: "Built-in FreeDOS ready (no floppy needed)",
                    technicalDetail: HostTools.displayPath(fdRoot)
                ))
            } else {
                items.append(PreflightItem(
                    id: "dos",
                    title: "FreeDOS boot files",
                    ok: false,
                    detail: "Choose a folder containing a freedos/ directory with KERNEL.SYS.",
                    technicalDetail: nil
                ))
            }
        case .msdos622:
            if let found = HostTools.msdos622BootImage(dosassets: dosassets) {
                items.append(PreflightItem(
                    id: "dos",
                    title: "MS-DOS 6.22 install disks",
                    ok: true,
                    detail: "\(found.diskCount) disk \(found.diskCount == 1 ? "image" : "images") found (FAT16 · ≤ 1.9 GB)",
                    technicalDetail: HostTools.displayPath(found.root)
                ))
            } else {
                items.append(PreflightItem(
                    id: "dos",
                    title: "MS-DOS 6.22 install disks",
                    ok: false,
                    detail: "Choose your MS-DOS 6.22 Disk1–Disk3 .img/.ima files (or folder containing them).",
                    technicalDetail: nil
                ))
            }
        }

        // 3. Disk creation tools + Python runtime (unified for non-developers)
        let toolsReady = missingTools.isEmpty && !pythonPath.isEmpty
        if toolsReady {
            items.append(PreflightItem(
                id: "tools",
                title: "Disk creation tools",
                ok: true,
                detail: "Installed and ready",
                technicalDetail: "Python: \(HostTools.displayPath(pythonPath)) · qemu, mtools, cabextract"
            ))
        } else if isInstallingTools {
            items.append(PreflightItem(
                id: "tools",
                title: "Disk creation tools",
                ok: false,
                detail: "Setting up tools… Approve the macOS password prompt if shown.",
                technicalDetail: nil
            ))
        } else {
            var missingParts: [String] = []
            if pythonPath.isEmpty { missingParts.append("Python 3.10+") }
            if !missingTools.isEmpty { missingParts.append(missingTools.joined(separator: ", ")) }
            items.append(PreflightItem(
                id: "tools",
                title: "Disk creation tools",
                ok: false,
                detail: "One-time setup downloads free disk tools (~250 MB) and asks for your Mac password once.",
                technicalDetail: "Missing: \(missingParts.joined(separator: ", "))"
            ))
        }

        // 4. Bundled converter engine (only surfaced prominently if broken)
        let packcli = URL(fileURLWithPath: converter).appendingPathComponent("packcli/__main__.py").path
        let converterOK = FileManager.default.fileExists(atPath: packcli)
        items.append(PreflightItem(
            id: "converter",
            title: "Pack engine",
            ok: converterOK,
            detail: converterOK ? "Built-in converter ready" : "Converter engine not found. Check Settings → Advanced.",
            technicalDetail: HostTools.displayPath(converter)
        ))

        return items
    }

    var allPreflightOK: Bool {
        preflight.allSatisfy(\.ok)
    }

    var needsToolSetup: Bool {
        !missingTools.isEmpty || pythonPath.isEmpty
    }

    var canBuild: Bool {
        !running && !selection.isEmpty && allPreflightOK
    }

    func applyPickedURLs(_ urls: [URL], for field: PathField) {
        guard let first = urls.first else { return }
        transientError = nil
        switch field {
        case .collection:
            collection = HostTools.normalizeCollectionRoot(first.path)
        case .dosassets:
            var isDir: ObjCBool = false
            if FileManager.default.fileExists(atPath: first.path, isDirectory: &isDir), !isDir.boolValue {
                do {
                    if dosBase == .msdos622 {
                        dosassets = try HostTools.stageMsdos622Disks(from: urls)
                    } else {
                        dosassets = try HostTools.stageBootDiskImage(from: first)
                    }
                } catch {
                    transientError = "Could not copy boot disk image: \(error.localizedDescription)"
                }
            } else {
                dosassets = first.path
            }
        case .output:
            output = first.path
        case .converter:
            converter = first.path
            reloadCatalog()
        }
        save()
        refreshEnvironment()
    }

    func applyPickedURL(_ url: URL, for field: PathField) {
        applyPickedURLs([url], for: field)
    }

    var effectiveDosassetsForBuild: String {
        switch dosBase {
        case .freedos:
            return HostTools.freedosAssetsRoot(dosassets: dosassets) ?? dosassets
        case .msdos622:
            return HostTools.msdos622BootImage(dosassets: dosassets)?.root ?? dosassets
        case .msdos71:
            return dosassets
        }
    }

    func installTools() {
        guard !running else { return }
        guard let script = HostTools.installScript() else {
            transientError = "The tool setup script is missing from this app bundle."
            log = "The tool installer is missing from the app.\n"
            logExpanded = true
            return
        }
        transientError = nil
        cancelledByUser = false
        running = true
        isInstallingTools = true
        logExpanded = true
        buildOutcome = .running(phase: "Setting up disk creation tools…")
        log = "Setting up Python, qemu, mtools, and cabextract.\nmacOS may ask for your administrator password once to create /opt/homebrew.\n\n"

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/bin/bash")
        proc.arguments = [script]
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = HostTools.pathEnvironment()
        env["MISTER_DOSFORGE_SRC"] = HostTools.dosforgeSource()
        proc.environment = env
        attach(proc, isToolInstall: true)
    }

    func build() {
        guard canBuild else { return }
        refreshEnvironment()
        guard canBuild, let python = HostTools.findPython() else { return }
        save()

        transientError = nil
        cancelledByUser = false
        detectedPackDir = nil
        detectedVhdPath = nil
        lastErrorLine = nil
        running = true
        isInstallingTools = false
        log = ""
        buildOutcome = .running(phase: "Preparing pack recipe…")

        let name = effectivePackName
        let launcher: String
        if singleGameLaunchMode == .mymenu {
            launcher = "mymenu"
        } else {
            launcher = selection.count == 1 ? "none" : "mymenu"
        }
        let outputURL = URL(fileURLWithPath: output)
        do {
            try FileManager.default.createDirectory(at: outputURL, withIntermediateDirectories: true)
        } catch {
            let msg = "Could not create output folder: \(error.localizedDescription)"
            log = msg + "\n"
            buildOutcome = .failed(summary: msg)
            running = false
            return
        }

        let recipesDir = outputURL.appendingPathComponent(".recipes")
        try? FileManager.default.createDirectory(at: recipesDir, withIntermediateDirectories: true)
        let recipeURL = recipesDir.appendingPathComponent("\(safeFileName(name)).yaml")
        let titles = selectedGames.map(\.title)
        let buildDosassets = effectiveDosassetsForBuild
        let effectiveQemm = targetCore.supports386MemoryManagers && includeQemm
        let yaml = recipeYAML(
            name: name,
            games: titles,
            launcher: launcher,
            target: targetCore.recipeTarget,
            audio: audioMode.rawValue,
            dosMode: dosBase.rawValue,
            includeQemm: effectiveQemm,
            generateReadmeAns: generateReadmeAns,
            saveBufferPercent: saveBufferPercent,
            collection: HostTools.normalizeCollectionRoot(collection),
            output: output,
            dosassets: buildDosassets
        )
        do {
            try yaml.write(to: recipeURL, atomically: true, encoding: .utf8)
        } catch {
            let msg = "Could not write pack recipe: \(error.localizedDescription)"
            log = msg + "\n"
            buildOutcome = .failed(summary: msg)
            running = false
            return
        }

        append("Pack: \(name) (\(titles.count) \(titles.count == 1 ? "game" : "games"))\n")
        append("Target: \(targetCore.title)\n")
        append(launcher == "none"
            ? "Mode: Direct boot into game (sound menu preserved)\n"
            : "Mode: MyMenu multi-game launcher\n")
        append("\(dosBase.shortLabel) · \(audioMode.shortLabel) · ~\(saveBufferPercent)% free space · external CD/floppy media\n\n")

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: python)
        proc.arguments = ["-u", "-m", "packcli", "build", "-f", recipeURL.path]
        proc.currentDirectoryURL = URL(fileURLWithPath: converter)
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = HostTools.pathEnvironment()
        let dosforgeSrc = HostTools.dosforgeSource()
        env["PYTHONPATH"] = "\(converter):\(dosforgeSrc)"
        env["MISTER_DOSFORGE_SRC"] = dosforgeSrc
        env["EXODOS_COLLECTION"] = HostTools.normalizeCollectionRoot(collection)
        env["DOSFORGE_DOSASSETS_DIR"] = buildDosassets
        env["MISTER_PACK_OUT"] = output
        proc.environment = env
        attach(proc, isToolInstall: false)
    }

    private func attach(_ process: Process, isToolInstall: Bool) {
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty, let text = String(data: data, encoding: .utf8) else { return }
            Task { @MainActor in
                self?.handleOutputChunk(text, isToolInstall: isToolInstall)
            }
        }
        process.terminationHandler = { [weak self] proc in
            Task { @MainActor in
                pipe.fileHandleForReading.readabilityHandler = nil
                self?.handleTermination(status: proc.terminationStatus, isToolInstall: isToolInstall)
            }
        }
        self.process = process
        do {
            try process.run()
        } catch {
            let msg = "Could not start the command: \(error.localizedDescription)"
            append(msg + "\n")
            buildOutcome = .failed(summary: msg)
            running = false
            isInstallingTools = false
            logExpanded = true
        }
    }

    private func handleOutputChunk(_ text: String, isToolInstall: Bool) {
        append(text)
        for rawLine in text.split(whereSeparator: \.isNewline) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            let upper = line.uppercased()
            if line.hasPrefix("PACK_DIR:") {
                detectedPackDir = line.dropFirst("PACK_DIR:".count).trimmingCharacters(in: .whitespaces)
            } else if line.hasPrefix("VHD:") {
                detectedVhdPath = line.dropFirst("VHD:".count).trimmingCharacters(in: .whitespaces)
            } else if upper.contains("<ERROR>") || upper.hasPrefix("ERROR:") {
                lastErrorLine = line
                    .replacingOccurrences(of: "<ERROR>", with: "")
                    .trimmingCharacters(in: .whitespaces)
            }

            if isToolInstall {
                if line.contains("Installing Python") {
                    buildOutcome = .running(phase: "Installing Python 3.12…")
                } else if line.contains("Installing Homebrew") {
                    buildOutcome = .running(phase: "Installing Homebrew…")
                } else if line.contains("Installing qemu") {
                    buildOutcome = .running(phase: "Installing qemu, mtools, and cabextract…")
                } else if line.contains("Checking tools") {
                    buildOutcome = .running(phase: "Verifying installed tools…")
                }
            } else {
                if line.contains("Loading metadatas") {
                    buildOutcome = .running(phase: "Loading eXoDOS metadata…")
                } else if line.contains("starting conversion") {
                    buildOutcome = .running(phase: "Converting game files and launch scripts…")
                } else if line.contains("Assembling MyMenu") {
                    buildOutcome = .running(phase: "Assembling MyMenu launcher…")
                } else if line.contains("Moving cd folder") {
                    buildOutcome = .running(phase: "Organizing external CD and floppy images…")
                } else if line.contains("dosforge create:") || line.contains("Building ao486 VHD") {
                    buildOutcome = .running(phase: "Building DOS 7.1 VHD image (this may take a few minutes)…")
                }
            }
        }
    }

    private func handleTermination(status: Int32, isToolInstall: Bool) {
        append("\nFinished with exit \(status).\n")
        refreshEnvironment()
        running = false
        isInstallingTools = false
        process = nil

        if cancelledByUser {
            buildOutcome = .cancelled
            return
        }

        if isToolInstall {
            if status == 0 && !needsToolSetup {
                buildOutcome = .idle
                logExpanded = false
            } else {
                let summary = status == 1
                    ? "Tool setup didn't finish (or password prompt was cancelled). You can try again anytime."
                    : (lastErrorLine ?? "Tool setup exited with code \(status).")
                buildOutcome = .failed(summary: summary)
                logExpanded = true
            }
            return
        }

        if status == 0 {
            let fallbackDir = URL(fileURLWithPath: output).appendingPathComponent("ao486").path
            buildOutcome = .succeeded(
                packDir: detectedPackDir ?? fallbackDir,
                vhdPath: detectedVhdPath
            )
        } else {
            let summary = lastErrorLine ?? "Pack build failed (exit code \(status)). See Build Log for details."
            buildOutcome = .failed(summary: summary)
            logExpanded = true
        }
    }

    func stop() {
        cancelledByUser = true
        process?.terminate()
    }

    func terminateIfRunning() {
        if running {
            cancelledByUser = true
            process?.terminate()
        }
    }

    func copyLogToClipboard() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(log, forType: .string)
    }

    func clearLog() {
        guard !running else { return }
        log = ""
    }

    private func append(_ text: String) {
        log.append(text)
    }

    private func safeFileName(_ name: String) -> String {
        let bad = CharacterSet(charactersIn: "/:\\?%*|\"<>(),'")
        let cleaned = name.components(separatedBy: bad).joined(separator: "_")
        let squashed = cleaned
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: "_")
        return squashed.isEmpty ? "DOS_Pack" : squashed
    }

    private func recipeYAML(
        name: String,
        games: [String],
        launcher: String,
        target: String,
        audio: String,
        dosMode: String,
        includeQemm: Bool,
        generateReadmeAns: Bool,
        saveBufferPercent: Int,
        collection: String,
        output: String,
        dosassets: String
    ) -> String {
        var lines = [
            "# MiSTer DOS Pack recipe.",
            "name: \(yamlQuote(name))",
            "collection: \(yamlQuote(collection))",
            "output: \(yamlQuote(output))",
            "dosassets: \(yamlQuote(dosassets))",
            "games:",
        ]
        for game in games {
            lines.append("  - \(yamlQuote(game))")
        }
        lines.append(contentsOf: [
            "options:",
            "  launcher: \(launcher)",
            "  target: \(target)",
            "  audio: \(audio)",
            "  prefer_gus: \(audio == "gus" ? "true" : "false")",
            "  dos: \(dosMode)",
            "  include_qemm: \(includeQemm ? "true" : "false")",
            "  generate_readme_ans: \(generateReadmeAns ? "true" : "false")",
            "  save_buffer_percent: \(saveBufferPercent)",
            "",
        ])
        return lines.joined(separator: "\n")
    }

    private func yamlQuote(_ value: String) -> String {
        let escaped = value
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        return "\"\(escaped)\""
    }
}
