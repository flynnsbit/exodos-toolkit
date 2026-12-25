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

enum StarterPackPreset: String, CaseIterable, Identifiable {
    case dosClassics10 = "DOS Classics (10)"
    case lucasArts = "LucasArts Adventures"
    case idShooters = "id Software Shooters"
    case top25Community = "Top 25 Community"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .dosClassics10: return "sparkles"
        case .lucasArts: return "map"
        case .idShooters: return "scope"
        case .top25Community: return "star.fill"
        }
    }

    var packName: String {
        switch self {
        case .dosClassics10: return "DOS_Classics_Sampler"
        case .lucasArts: return "LucasArts_Adventures"
        case .idShooters: return "id_Software_Shooters"
        case .top25Community: return "Top_25_Community"
        }
    }
}

enum Win3xStarterPackPreset: String, CaseIterable, Identifiable {
    case win31Classics10 = "Win3.1 Classics (10)"
    case cdShowcase = "CD-ROM Showcase (10)"
    case top25Win3x = "Top 25 Win3.1"
    case top100Verified = "Top 100 Verified"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .win31Classics10: return "sparkles"
        case .cdShowcase: return "opticaldisc"
        case .top25Win3x: return "star.fill"
        case .top100Verified: return "checkmark.seal.fill"
        }
    }

    var packName: String {
        switch self {
        case .win31Classics10: return "Win3x_Classics_10"
        case .cdShowcase: return "Win3x_CD_Showcase"
        case .top25Win3x: return "Win3x_Top_25"
        case .top100Verified: return "eXoWin3x_Top100"
        }
    }
}

enum Win3xStreamVhdSize: Int, CaseIterable, Identifiable {
    case auto = 0
    case gb4 = 4096
    case gb8 = 8192
    case gb16 = 16384
    case gb24 = 24576

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .auto: return "Auto-size Standard VHD (Recommended)"
        case .gb4: return "4 GB Streaming FAT32 VHD"
        case .gb8: return "8 GB Streaming FAT32 VHD"
        case .gb16: return "16 GB Streaming FAT32 VHD"
        case .gb24: return "24 GB Streaming FAT32 VHD (Full Collection)"
        }
    }

    var shortLabel: String {
        switch self {
        case .auto: return "Auto VHD"
        case .gb4: return "4 GB Stream"
        case .gb8: return "8 GB Stream"
        case .gb16: return "16 GB Stream"
        case .gb24: return "24 GB Stream"
        }
    }
}

enum CuratedListFilter: String, CaseIterable, Identifiable {
    case all = "all"
    case exodosFavorites = "favs"
    case communityTop300 = "top300"
    case communityTop500 = "top500"
    case misterTop300 = "pack300"
    case mt32 = "mt32"
    case sc55 = "sc55"
    case gus = "gus"
    case glide3dfx = "3dfx"
    case qualityFreeware = "freeware"

    var id: String { rawValue }

    var menuTitle: String {
        switch self {
        case .all: return "All Games"
        case .exodosFavorites: return "eXoDOS Favorites"
        case .communityTop300: return "Community Top 300"
        case .communityTop500: return "Community Top 500"
        case .misterTop300: return "Top 300 Packlist"
        case .mt32: return "Roland MT-32"
        case .sc55: return "Roland Sound Canvas"
        case .gus: return "Gravis Ultrasound (GUS)"
        case .glide3dfx: return "3dfx Voodoo"
        case .qualityFreeware: return "Quality Freeware"
        }
    }

    var pillTitle: String {
        switch self {
        case .all: return "Top"
        case .exodosFavorites: return "Favorites"
        case .communityTop300: return "Top 300"
        case .communityTop500: return "Top 500"
        case .misterTop300: return "Pack 300"
        case .mt32: return "MT-32"
        case .sc55: return "SC-55"
        case .gus: return "GUS"
        case .glide3dfx: return "3dfx"
        case .qualityFreeware: return "Freeware"
        }
    }

    var isRankedByCommunity: Bool {
        self == .communityTop300 || self == .communityTop500
    }

    func matches(_ game: Game) -> Bool {
        switch self {
        case .all: return true
        case .exodosFavorites: return game.isFavorite
        case .communityTop300: return (game.communityRank ?? Int.max) <= 300
        case .communityTop500: return (game.communityRank ?? Int.max) <= 500
        case .misterTop300: return game.inTop300Pack
        case .mt32: return game.playlists.contains("mt32")
        case .sc55: return game.playlists.contains("sc55")
        case .gus: return game.playlists.contains("gus")
        case .glide3dfx: return game.playlists.contains("3dfx")
        case .qualityFreeware: return game.playlists.contains("freeware")
        }
    }
}

enum ReadmePreviewStyle: String, CaseIterable, Identifiable {
    case art = "art"
    case metadata = "metadata"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .art: return "90s ANSI Art"
        case .metadata: return "Metadata Card"
        }
    }

    var shortLabel: String {
        switch self {
        case .art: return "Art Preview"
        case .metadata: return "Metadata Preview"
        }
    }

    var summary: String {
        switch self {
        case .art:
            return "1990s TheDraw (.TDF) typography + layered DOS VGA ANSI scenes in README.ANS (full metadata in README2.ANS)."
        case .metadata:
            return "Structured title, year, developer, genre & synopsis in README.ANS (90s ANSI art in README2.ANS)."
        }
    }
}

struct AiModelOption: Identifiable, Hashable {
    let id: String
    let label: String
    var isImageModel: Bool = false
    var knownFreeTier: Bool = false
}

enum AiAnsiLayout: String, CaseIterable, Identifiable {
    case full80 = "full80"
    case split40 = "split40"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .full80: return "Full 80×25 Poster (Recommended)"
        case .split40: return "Split 40×25 Art + Dossier"
        }
    }

    var shortLabel: String {
        switch self {
        case .full80: return "80×25"
        case .split40: return "40×25"
        }
    }
}

enum AiAnsiTitleStyle: String, CaseIterable, Identifiable {
    case thedraw = "thedraw"
    case integrated = "integrated"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .thedraw: return "1990s TheDraw (.TDF) · Maximized & Art-Matched (Recommended)"
        case .integrated: return "AI Painted Box-Art Logo"
        }
    }
}

enum AiAnsiProvider: String, CaseIterable, Identifiable {
    case off = "off"
    case antigravityCLI = "agy"
    case gemini = "gemini"
    case localOpenAI = "openai"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .off: return "Off (90s TheDraw Studio)"
        case .antigravityCLI: return "Antigravity CLI (Subscription · Nano Banana)"
        case .gemini: return "Gemini API (API Key)"
        case .localOpenAI: return "Local LLM (Osaurus / Ollama)"
        }
    }

    var shortTitle: String {
        switch self {
        case .off: return "Off"
        case .antigravityCLI: return "Antigravity CLI"
        case .gemini: return "Gemini API"
        case .localOpenAI: return "Local LLM"
        }
    }

    var defaultModel: String {
        switch self {
        case .off: return ""
        case .antigravityCLI: return "gemini-4-neon-high"
        case .gemini: return "gemini-3-pro-image"
        case .localOpenAI:
            return Self.discoveredLocalMLXModels().first?.id ?? "qwen2.5-coder:14b"
        }
    }

    var presetModels: [AiModelOption] {
        switch self {
        case .off:
            return []
        case .antigravityCLI:
            return [
                AiModelOption(id: "gemini-4-neon-high", label: "🎨 Nano Banana via Gemini 4 Neon (High · Best Quality · Recommended)", isImageModel: true, knownFreeTier: true),
                AiModelOption(id: "gemini-4-hydrogen-low", label: "🎨 Nano Banana via Gemini 4 Hydrogen (Fast)", isImageModel: true, knownFreeTier: true),
                AiModelOption(id: "gemini-4-neon-low", label: "🎨 Nano Banana via Gemini 4 Neon (Low)", isImageModel: true, knownFreeTier: true),
                AiModelOption(id: "gemini-4-carbon-medium", label: "🎨 Nano Banana via Gemini 4 Carbon (Medium)", isImageModel: true, knownFreeTier: true),
            ]
        case .gemini:
            return [
                AiModelOption(id: "gemini-3-pro-image", label: "🎨 Gemini 3 Pro Image (Best Art · Box-Art Guided · Paid)", isImageModel: true, knownFreeTier: false),
                AiModelOption(id: "gemini-nano-banana-3", label: "🎨 Nano Banana 3 (Best Art · Box-Art Guided · Paid)", isImageModel: true, knownFreeTier: false),
                AiModelOption(id: "gemini-3.1-flash-image", label: "🎨 Gemini 3.1 Flash Image (Fast Box-Art Guided · Paid)", isImageModel: true, knownFreeTier: false),
                AiModelOption(id: "gemini-4-hydrogen", label: "Gemini 4 Hydrogen (Box-Art Multimodal · Free)", isImageModel: false, knownFreeTier: true),
                AiModelOption(id: "gemini-3.5-flash", label: "Gemini 3.5 Flash (Box-Art Multimodal · Free)", isImageModel: false, knownFreeTier: true),
                AiModelOption(id: "gemini-3-flash-preview", label: "Gemini 3 Flash (Fast ~2s · Free)", isImageModel: false, knownFreeTier: true),
                AiModelOption(id: "gemini-3.5-flash-lite", label: "Gemini 3.5 Flash-Lite (Instant ~1.5s · Free)", isImageModel: false, knownFreeTier: true),
                AiModelOption(id: "gemini-3.1-flash-lite", label: "Gemini 3.1 Flash-Lite (Instant ~1.5s · Free)", isImageModel: false, knownFreeTier: true),
                AiModelOption(id: "gemini-4-neon", label: "Gemini 4 Neon (Paid Tier)", isImageModel: false, knownFreeTier: false),
                AiModelOption(id: "gemini-4-carbon", label: "Gemini 4 Carbon (Paid Tier)", isImageModel: false, knownFreeTier: false),
                AiModelOption(id: "gemini-3.1-pro-preview", label: "Gemini 3.1 Pro Preview (Paid Tier)", isImageModel: false, knownFreeTier: false),
            ]
        case .localOpenAI:
            var options = Self.discoveredLocalMLXModels()
            let fallbacks = [
                AiModelOption(id: "qwen2.5-coder:14b", label: "qwen2.5-coder:14b (Ollama)"),
                AiModelOption(id: "llama3.3:latest", label: "llama3.3:latest (Ollama)"),
                AiModelOption(id: "gemma3:12b", label: "gemma3:12b (Ollama)"),
            ]
            let existing = Set(options.map(\.id))
            for fb in fallbacks where !existing.contains(fb.id) {
                options.append(fb)
            }
            return options
        }
    }

    static func discoveredLocalMLXModels() -> [AiModelOption] {
        let fm = FileManager.default
        let roots = [
            "\(HostTools.home)/MLXModels/OsaurusAI",
            "\(HostTools.home)/MLXModels",
        ]
        var seen = Set<String>()
        var found: [AiModelOption] = []
        for root in roots {
            guard let items = try? fm.contentsOfDirectory(atPath: root) else { continue }
            for name in items.sorted() {
                if name.hasPrefix(".") || name == "OsaurusAI" { continue }
                let full = "\(root)/\(name)"
                var isDir: ObjCBool = false
                if fm.fileExists(atPath: full, isDirectory: &isDir), isDir.boolValue, seen.insert(name).inserted {
                    found.append(AiModelOption(id: name, label: "\(name) (Local MLX)"))
                }
            }
        }
        return found
    }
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
    @Published var collectionMode: CollectionMode
    @Published var outputFormat: OutputFormat
    @Published var directZipCacheGb: Int
    @Published var directZipConfigureIni: Bool
    @Published var directZipSkipExisting: Bool
    @Published var directZipPrune: Bool
    @Published var converter: String
    @Published var collection: String
    @Published var win3xCollection: String
    @Published var win3xStreamVhdMb: Int
    @Published var win3xResumeBuild: Bool
    @Published var dosassets: String
    @Published var output: String
    @Published var targetCore: TargetCore
    @Published var dosBase: DosBase
    @Published var audioMode: AudioMode
    @Published var singleGameLaunchMode: SingleGameLaunchMode
    @Published var saveBufferPercent: Int
    @Published var includeQemm: Bool
    @Published var generateReadmeAns: Bool
    @Published var readmePreviewStyle: ReadmePreviewStyle
    @Published var myMenuFullscreenAnsi: Bool
    @Published var myMenuOverlayDelaySecs: Double
    @Published var aiAnsiProvider: AiAnsiProvider
    @Published var aiAnsiApiKey: String
    @Published var aiAnsiModel: String
    @Published var aiAnsiEndpoint: String
    @Published var aiGeminiFreeTierOnly: Bool
    @Published var aiAnsiLayout: AiAnsiLayout
    @Published var aiAnsiTitleStyle: AiAnsiTitleStyle
    @Published var autoGenerateAiAnsiOnBuild: Bool
    @Published var regenerateExistingAiAnsiOnBuild: Bool
    @Published var aiAvailableModels: [AiModelOption] = []
    @Published var aiModelsLoading = false
    @Published var aiModelsStatus: String?
    @Published var aiModelsStatusIsError = false
    @Published var hasCompletedWizard: Bool
    private var aiVerifiedFreeModelsByKey: [String: Set<String>] = [:]
    @Published var showWizard = false
    @Published var packName: String = ""
    @Published var query = "" { didSet { if query != oldValue { recomputeFiltered() } } }
    @Published var filterMode: GameFilterMode = .all { didSet { if filterMode != oldValue { recomputeFiltered() } } }
    @Published var selectedGenres = Set<String>() { didSet { if selectedGenres != oldValue { recomputeFiltered() } } }
    @Published var selectedYears = Set<String>() { didSet { if selectedYears != oldValue { recomputeFiltered() } } }
    @Published var cdFilter: CDFilterMode = .all { didSet { if cdFilter != oldValue { recomputeFiltered() } } }
    @Published var curatedListFilter: CuratedListFilter = .all { didSet { if curatedListFilter != oldValue { recomputeFiltered() } } }
    @Published var curatedListCounts: [CuratedListFilter: Int] = [:]
    @Published var availableGenres: [FacetCount] = []
    @Published var availableYears: [FacetCount] = []
    @Published var totalCDGames: Int = 0
    @Published var games: [Game] = [] { didSet { recomputeSelectionDerived(); recomputeFiltered() } }
    @Published var selection = Set<String>() {
        didSet {
            if selection != oldValue {
                recomputeSelectionDerived()
                if filterMode == .selected {
                    recomputeFiltered()
                }
                scheduleDirectZipEstimate()
            }
        }
    }
    @Published private(set) var filtered: [Game] = []
    @Published private(set) var selectedGames: [Game] = []
    @Published private(set) var selectedCDCount: Int = 0
    @Published private(set) var aiAnsiCachedSlugs = Set<String>()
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
    @Published var detectedExoDOSPaths: [String] = []
    @Published var detectedExoWin3xPaths: [String] = []
    @Published var detectedWin95BootPaths: [String] = []
    @Published var detectedMisterDestinations: [String] = []
    @Published var detectedMisterSdRoots: [DetectedMisterSdRoot] = []
    @Published var directZipEstimate: DirectZipEstimate?
    @Published var directZipEstimating = false
    private var savedSelectionByMode: [CollectionMode: Set<String>] = [:]
    private var directZipEstimateWorkItem: DispatchWorkItem?
    private var directZipEstimateReqID: Int = 0
    @Published var misterCopyStatus: String?
    @Published var isCopyingToMister = false

    // Live MyMenu README.ANS / README2.ANS / Box Art Preview
    @Published var previewedGame: Game?
    @Published var previewedGameTitle: String?
    @Published var previewArtImage: NSImage?
    @Published var previewMetadataImage: NSImage?
    @Published var previewBoxArtImage: NSImage?
    @Published var previewBoxArtPath: String?
    @Published var previewLoading = false
    @Published var previewAiEnhancing = false
    @Published var previewError: String?
    @Published var previewFromXML = false
    @Published var previewIsAiEnhanced = false
    @Published var showAnsiPreviewSheet = false

    private final class CachedAnsiPreview {
        let title: String
        let fromXML: Bool
        let isAiEnhanced: Bool
        let artImage: NSImage?
        let metadataImage: NSImage?
        let boxArtPath: String?

        init(
            title: String,
            fromXML: Bool,
            isAiEnhanced: Bool,
            artImage: NSImage?,
            metadataImage: NSImage?,
            boxArtPath: String?
        ) {
            self.title = title
            self.fromXML = fromXML
            self.isAiEnhanced = isAiEnhanced
            self.artImage = artImage
            self.metadataImage = metadataImage
            self.boxArtPath = boxArtPath
        }
    }
    private let ansiPreviewCache: NSCache<NSString, CachedAnsiPreview> = {
        let c = NSCache<NSString, CachedAnsiPreview>()
        c.countLimit = 40
        return c
    }()
    private var previewRequestID: Int = 0
    private var isBatchFilterMutation = false

    private var process: Process?
    private var cancelledByUser = false
    private var detectedPackDir: String?
    private var detectedVhdPath: String?
    private var lastErrorLine: String?

    init() {
        let defaults = UserDefaults.standard
        let home = HostTools.home

        // One-time seamless migration of settings from legacy bundle ID (com.flynnsbit.MisterDOSPack)
        if !defaults.bool(forKey: "migratedFromMisterDOSPack"),
           defaults.string(forKey: "collection") == nil,
           defaults.object(forKey: "hasCompletedWizard") == nil,
           let legacy = UserDefaults(suiteName: "com.flynnsbit.MisterDOSPack") {
            let legacyKeys = [
                "converter", "collection", "dosassets", "output",
                "targetCore", "dosBase", "audioMode", "singleGameLaunchMode",
                "saveBufferPercent", "includeQemm", "generateReadmeAns", "readmePreviewStyle",
                "myMenuFullscreenAnsi", "myMenuOverlayDelay",
                "aiAnsiProvider", "aiAnsiApiKey", "aiGeminiFreeTierOnly",
                "aiAnsiLayout", "aiAnsiTitleStyle", "aiAnsiModel", "aiAnsiEndpoint",
                "autoGenerateAiAnsiOnBuild", "regenerateExistingAiAnsiOnBuild", "hasCompletedWizard",
            ]
            for key in legacyKeys {
                if let val = legacy.object(forKey: key) {
                    // Never carry over an old bundled MisterDOSPack.app converter path
                    if key == "converter", let path = val as? String,
                       path.contains("MisterDOSPack.app/") || path.contains("MiSTer DOS Pack.app/") {
                        continue
                    }
                    defaults.set(val, forKey: key)
                }
            }
            defaults.set(true, forKey: "migratedFromMisterDOSPack")
        }

        // Preserve existing AI ANSI art cache when upgrading from MisterDOSPack -> eXoDOS Toolkit
        let newCacheDir = "\(home)/Library/Application Support/eXoDOS Toolkit/ai_ansi_cache"
        let legacyCacheDir = "\(home)/Library/Application Support/MisterDOSPack/ai_ansi_cache"
        let fm = FileManager.default
        if !fm.fileExists(atPath: newCacheDir), fm.fileExists(atPath: legacyCacheDir) {
            try? fm.createDirectory(atPath: "\(home)/Library/Application Support/eXoDOS Toolkit", withIntermediateDirectories: true)
            try? fm.copyItem(atPath: legacyCacheDir, toPath: newCacheDir)
        }

        let storedConverter = defaults.string(forKey: "converter") ?? ""
        if !storedConverter.isEmpty,
           !storedConverter.contains("MisterDOSPack.app/"),
           !storedConverter.contains("MiSTer DOS Pack.app/"),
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

        let storedWin3x = defaults.string(forKey: "win3xCollection") ?? ""
        if !storedWin3x.isEmpty {
            win3xCollection = HostTools.normalizeWin3xCollectionRoot(storedWin3x)
        } else {
            let win3xAuto = ["/Volumes/_eXo/eXoWin3x", "/Volumes/exowin3x/eXoWin3x", "/Volumes/eXoWin3x", "\(home)/eXoWin3x"]
            win3xCollection = win3xAuto.first(where: { HostTools.win3xCollectionZipsDir($0) != nil }) ?? ""
        }
        collectionMode = CollectionMode(rawValue: defaults.string(forKey: "collectionMode") ?? "") ?? .exodos
        outputFormat = OutputFormat(rawValue: defaults.string(forKey: "outputFormat") ?? "") ?? .vhd
        let storedDzCache = defaults.integer(forKey: "directZipCacheGb")
        directZipCacheGb = [16, 32, 64, 128].contains(storedDzCache) ? storedDzCache : 32
        directZipConfigureIni = (defaults.object(forKey: "directZipConfigureIni") as? Bool) ?? true
        directZipSkipExisting = (defaults.object(forKey: "directZipSkipExisting") as? Bool) ?? true
        directZipPrune = defaults.bool(forKey: "directZipPrune")
        win3xStreamVhdMb = defaults.integer(forKey: "win3xStreamVhdMb")
        win3xResumeBuild = defaults.bool(forKey: "win3xResumeBuild")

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
        readmePreviewStyle = ReadmePreviewStyle(rawValue: defaults.string(forKey: "readmePreviewStyle") ?? "") ?? .art
        myMenuFullscreenAnsi = (defaults.object(forKey: "myMenuFullscreenAnsi") as? Bool) ?? false
        let storedDelay = defaults.object(forKey: "myMenuOverlayDelay") as? Double
        myMenuOverlayDelaySecs = (storedDelay != nil && storedDelay! >= 0.5) ? storedDelay! : 2.0
        let agyInstalled = FileManager.default.isExecutableFile(atPath: "\(home)/.local/bin/agy")
            || FileManager.default.isExecutableFile(atPath: "/opt/homebrew/bin/agy")
        let defaultProvider: AiAnsiProvider = agyInstalled ? .antigravityCLI : .off
        let resolvedAiProvider = AiAnsiProvider(rawValue: defaults.string(forKey: "aiAnsiProvider") ?? "") ?? defaultProvider
        aiAnsiProvider = resolvedAiProvider
        aiAnsiApiKey = defaults.string(forKey: "aiAnsiApiKey") ?? ""
        let storedFreeOnly = defaults.bool(forKey: "aiGeminiFreeTierOnly")
        aiGeminiFreeTierOnly = storedFreeOnly
        aiAnsiLayout = AiAnsiLayout(rawValue: defaults.string(forKey: "aiAnsiLayout") ?? "") ?? .full80
        aiAnsiTitleStyle = AiAnsiTitleStyle(rawValue: defaults.string(forKey: "aiAnsiTitleStyle") ?? "") ?? .thedraw
        let rawStoredAiModel = (defaults.string(forKey: "aiAnsiModel") ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let storedAiModel = rawStoredAiModel.split(maxSplits: 1, omittingEmptySubsequences: true, whereSeparator: \.isWhitespace).first.map(String.init) ?? ""
        if storedAiModel.isEmpty {
            aiAnsiModel = (resolvedAiProvider == .gemini && storedFreeOnly)
                ? "gemini-4-hydrogen"
                : resolvedAiProvider.defaultModel
        } else {
            aiAnsiModel = storedAiModel
        }
        aiAnsiEndpoint = defaults.string(forKey: "aiAnsiEndpoint") ?? "http://127.0.0.1:1337/v1"
        autoGenerateAiAnsiOnBuild = defaults.bool(forKey: "autoGenerateAiAnsiOnBuild")
        regenerateExistingAiAnsiOnBuild = defaults.bool(forKey: "regenerateExistingAiAnsiOnBuild")
        hasCompletedWizard = defaults.bool(forKey: "hasCompletedWizard")
        // Never persist packName across launches so old pack names don't silently overwrite new packs.
        packName = ""
        refreshAiAnsiCacheIndex()
    }

    func save() {
        let defaults = UserDefaults.standard
        defaults.set(collectionMode.rawValue, forKey: "collectionMode")
        defaults.set(outputFormat.rawValue, forKey: "outputFormat")
        defaults.set(directZipCacheGb, forKey: "directZipCacheGb")
        defaults.set(directZipConfigureIni, forKey: "directZipConfigureIni")
        defaults.set(directZipSkipExisting, forKey: "directZipSkipExisting")
        defaults.set(directZipPrune, forKey: "directZipPrune")
        defaults.set(converter, forKey: "converter")
        defaults.set(collection, forKey: "collection")
        defaults.set(win3xCollection, forKey: "win3xCollection")
        defaults.set(win3xStreamVhdMb, forKey: "win3xStreamVhdMb")
        defaults.set(win3xResumeBuild, forKey: "win3xResumeBuild")
        defaults.set(dosassets, forKey: "dosassets")
        defaults.set(output, forKey: "output")
        defaults.set(targetCore.rawValue, forKey: "targetCore")
        defaults.set(dosBase.rawValue, forKey: "dosBase")
        defaults.set(audioMode.rawValue, forKey: "audioMode")
        defaults.set(singleGameLaunchMode.rawValue, forKey: "singleGameLaunchMode")
        defaults.set(saveBufferPercent, forKey: "saveBufferPercent")
        defaults.set(includeQemm, forKey: "includeQemm")
        defaults.set(generateReadmeAns, forKey: "generateReadmeAns")
        defaults.set(readmePreviewStyle.rawValue, forKey: "readmePreviewStyle")
        defaults.set(myMenuFullscreenAnsi, forKey: "myMenuFullscreenAnsi")
        defaults.set(myMenuOverlayDelaySecs, forKey: "myMenuOverlayDelay")
        defaults.set(aiAnsiProvider.rawValue, forKey: "aiAnsiProvider")
        defaults.set(aiAnsiApiKey, forKey: "aiAnsiApiKey")
        defaults.set(aiAnsiModel, forKey: "aiAnsiModel")
        defaults.set(aiAnsiEndpoint, forKey: "aiAnsiEndpoint")
        defaults.set(aiGeminiFreeTierOnly, forKey: "aiGeminiFreeTierOnly")
        defaults.set(aiAnsiLayout.rawValue, forKey: "aiAnsiLayout")
        defaults.set(aiAnsiTitleStyle.rawValue, forKey: "aiAnsiTitleStyle")
        defaults.set(autoGenerateAiAnsiOnBuild, forKey: "autoGenerateAiAnsiOnBuild")
        defaults.set(regenerateExistingAiAnsiOnBuild, forKey: "regenerateExistingAiAnsiOnBuild")
        defaults.set(hasCompletedWizard, forKey: "hasCompletedWizard")
    }

    func restoreBestAiDefaults() {
        aiAnsiProvider = .antigravityCLI
        aiAnsiModel = "gemini-4-neon-high"
        aiAnsiLayout = .full80
        aiAnsiTitleStyle = .thedraw
        save()
        refreshAiModels(userTriggered: false)
    }

    func selectAiProvider(_ provider: AiAnsiProvider) {
        let changed = (aiAnsiProvider != provider)
        aiAnsiProvider = provider
        if changed {
            aiAvailableModels = []
            aiModelsStatus = nil
            aiModelsStatusIsError = false
            let presets = provider.presetModels.map(\.id)
            if aiAnsiModel.isEmpty || !presets.contains(aiAnsiModel) {
                aiAnsiModel = provider.defaultModel
            }
        }
        save()
        if provider != .off {
            refreshAiModels(userTriggered: false)
        }
    }

    var effectiveAiModelOptions: [AiModelOption] {
        let base = aiAvailableModels.isEmpty ? aiAnsiProvider.presetModels : aiAvailableModels
        if aiAnsiProvider == .gemini && aiGeminiFreeTierOnly {
            let key = aiAnsiApiKey.trimmingCharacters(in: .whitespacesAndNewlines)
            if let verified = aiVerifiedFreeModelsByKey[key], !verified.isEmpty {
                let filtered = base.filter { verified.contains($0.id) }
                if !filtered.isEmpty { return filtered }
            }
            let knownFree = base.filter(\.knownFreeTier)
            if !knownFree.isEmpty { return knownFree }
        }
        return base
    }

    func setGeminiFreeTierOnly(_ enabled: Bool) {
        aiGeminiFreeTierOnly = enabled
        save()
        if aiAnsiProvider == .gemini {
            refreshAiModels(userTriggered: true, forceFreeTierProbe: enabled)
        }
    }

    func refreshAiModels(userTriggered: Bool = false, forceFreeTierProbe: Bool = false) {
        let provider = aiAnsiProvider
        guard provider != .off else {
            aiAvailableModels = []
            aiModelsStatus = nil
            aiModelsStatusIsError = false
            return
        }

        if provider == .antigravityCLI {
            let candidates = [
                "\(HostTools.home)/.local/bin/agy",
                "/opt/homebrew/bin/agy",
                "/usr/local/bin/agy",
            ]
            guard let agyPath = candidates.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) else {
                aiAvailableModels = []
                aiModelsLoading = false
                aiModelsStatus = "Antigravity CLI (agy) not found. Install in Terminal: curl -fsSL https://antigravity.google/cli/install.sh | bash"
                aiModelsStatusIsError = true
                return
            }

            aiModelsLoading = true
            aiModelsStatus = "Checking Antigravity CLI subscription & models…"
            aiModelsStatusIsError = false

            DispatchQueue.global(qos: .userInitiated).async {
                let proc = Process()
                proc.executableURL = URL(fileURLWithPath: agyPath)
                proc.arguments = ["models"]
                var env = ProcessInfo.processInfo.environment
                env["PATH"] = "\(HostTools.home)/.local/bin:\(HostTools.pathEnvironment())"
                proc.environment = env
                let outPipe = Pipe()
                let errPipe = Pipe()
                proc.standardOutput = outPipe
                proc.standardError = errPipe
                do {
                    try proc.run()
                    let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
                    let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
                    proc.waitUntilExit()
                    let raw = (String(data: outData, encoding: .utf8) ?? "") + "\n" + (String(data: errData, encoding: .utf8) ?? "")
                    let clean = raw.replacingOccurrences(of: #"\u{1B}\[[0-9;]*[A-Za-z]"#, with: "", options: .regularExpression)
                    if clean.contains("Please sign in") || clean.contains("Authentication required") {
                        Task { @MainActor in
                            guard self.aiAnsiProvider == .antigravityCLI else { return }
                            self.aiModelsLoading = false
                            self.aiAvailableModels = []
                            self.aiModelsStatus = "Sign in to Antigravity CLI once in Terminal by running: agy login"
                            self.aiModelsStatusIsError = true
                        }
                        return
                    }

                    var parsed: [AiModelOption] = []
                    var seen = Set<String>()
                    for rawLine in clean.components(separatedBy: .newlines) {
                        let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !line.isEmpty, !line.contains("Fetching available models"), !line.hasPrefix("Error:") else { continue }
                        let parts = line.split(maxSplits: 1, omittingEmptySubsequences: true, whereSeparator: \.isWhitespace)
                        guard parts.count >= 1 else { continue }
                        let modelId = String(parts[0]).trimmingCharacters(in: .whitespacesAndNewlines)
                        guard modelId.contains("-"), seen.insert(modelId).inserted else { continue }
                        let display = parts.count > 1 ? String(parts[1]).trimmingCharacters(in: .whitespacesAndNewlines) : modelId
                        parsed.append(AiModelOption(
                            id: modelId,
                            label: "🎨 Nano Banana via \(display) (\(modelId))",
                            isImageModel: true,
                            knownFreeTier: true
                        ))
                    }

                    Task { @MainActor in
                        guard self.aiAnsiProvider == .antigravityCLI else { return }
                        self.aiModelsLoading = false
                        if parsed.isEmpty {
                            self.aiAvailableModels = AiAnsiProvider.antigravityCLI.presetModels
                            self.aiModelsStatus = "Connected · Antigravity CLI ready (Nano Banana via subscription)."
                            self.aiModelsStatusIsError = false
                        } else {
                            let preferred = ["gemini-4-neon-high", "gemini-4-hydrogen-low", "gemini-4-neon-low", "gemini-4-carbon-medium"]
                            parsed.sort { a, b in
                                let ia = preferred.firstIndex(of: a.id) ?? 99
                                let ib = preferred.firstIndex(of: b.id) ?? 99
                                return ia == ib ? a.id < b.id : ia < ib
                            }
                            self.aiAvailableModels = parsed
                            let validIDs = Set(parsed.map(\.id))
                            if self.aiAnsiModel.isEmpty || !validIDs.contains(self.aiAnsiModel) {
                                self.aiAnsiModel = preferred.first(where: { validIDs.contains($0) }) ?? parsed[0].id
                                self.save()
                            }
                            self.aiModelsStatus = "Connected · Antigravity subscription ready (\(parsed.count) models + Nano Banana)."
                            self.aiModelsStatusIsError = false
                        }
                    }
                } catch {
                    Task { @MainActor in
                        guard self.aiAnsiProvider == .antigravityCLI else { return }
                        self.aiModelsLoading = false
                        self.aiModelsStatus = "Could not launch agy CLI: \(error.localizedDescription)"
                        self.aiModelsStatusIsError = true
                    }
                }
            }
            return
        }

        if provider == .gemini {
            let key = aiAnsiApiKey.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !key.isEmpty else {
                aiAvailableModels = []
                aiModelsLoading = false
                aiModelsStatus = "Paste your Gemini API key above, then pick a model (or click Refresh to load your account's full model list)."
                aiModelsStatusIsError = userTriggered
                return
            }

            let freeOnly = aiGeminiFreeTierOnly
            aiModelsLoading = true
            aiModelsStatus = freeOnly
                ? "Checking which Gemini models work free with your key…"
                : "Loading models from Gemini API…"
            aiModelsStatusIsError = false

            var comps = URLComponents(string: "https://generativelanguage.googleapis.com/v1beta/models")
            comps?.queryItems = [
                URLQueryItem(name: "key", value: key),
                URLQueryItem(name: "pageSize", value: "100"),
            ]
            guard let url = comps?.url else {
                aiModelsLoading = false
                aiModelsStatus = "Invalid Gemini API URL."
                aiModelsStatusIsError = true
                return
            }

            var req = URLRequest(url: url)
            req.timeoutInterval = 12
            let cachedFree = forceFreeTierProbe ? nil : aiVerifiedFreeModelsByKey[key]
            Task {
                do {
                    let (data, response) = try await URLSession.shared.data(for: req)
                    let httpStatus = (response as? HTTPURLResponse)?.statusCode ?? 0
                    let obj = (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
                    if httpStatus != 200 {
                        let errMsg = (obj["error"] as? [String: Any])?["message"] as? String
                            ?? "HTTP \(httpStatus) from Gemini API."
                        await MainActor.run {
                            guard self.aiAnsiProvider == .gemini else { return }
                            self.aiModelsLoading = false
                            self.aiModelsStatus = errMsg
                            self.aiModelsStatusIsError = true
                        }
                        return
                    }

                    let rawModels = (obj["models"] as? [[String: Any]]) ?? []
                    let skipTokens = [
                        "embedding", "aqa", "imagen", "veo", "tts", "live", "robotics",
                        "computer-use", "audio", "bisociative", "transcribe", "customtools",
                        "gemini-2.5", "gemini-4-argon", "gemini-omni", "flash-latest",
                        "flash-lite-latest", "pro-latest", "nano-banana-2",
                    ]
                    let knownFreeIDs: Set<String> = [
                        "gemini-4-hydrogen", "gemini-3.5-flash", "gemini-3-flash-preview",
                        "gemini-3.5-flash-lite", "gemini-3.1-flash-lite", "gemini-3.1-flash-lite-preview",
                        "gemini-3.8-flash", "gemini-3.7-flash", "gemini-3.6-flash",
                    ]
                    var parsed: [AiModelOption] = []
                    var seen = Set<String>()
                    for item in rawModels {
                        let methods = (item["supportedGenerationMethods"] as? [String]) ?? []
                        guard methods.contains("generateContent") else { continue }
                        let fullName = (item["name"] as? String) ?? ""
                        let modelId = fullName.hasPrefix("models/") ? String(fullName.dropFirst("models/".count)) : fullName
                        let lower = modelId.lowercased()
                        guard !modelId.isEmpty, lower.contains("gemini") else { continue }
                        if skipTokens.contains(where: { lower.contains($0) }) { continue }
                        guard seen.insert(modelId).inserted else { continue }
                        let isImg = lower.contains("-image") || lower.contains("nano-banana")
                        let display = ((item["displayName"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                        let baseName = display.isEmpty || display.lowercased() == lower
                            ? modelId
                            : "\(display) (\(modelId))"
                        let label = isImg ? "🎨 \(baseName) · Box-Art to ANSI" : baseName
                        parsed.append(AiModelOption(
                            id: modelId,
                            label: label,
                            isImageModel: isImg,
                            knownFreeTier: knownFreeIDs.contains(lower)
                        ))
                    }

                    parsed.sort { lhs, rhs in
                        Self.geminiModelSortRank(lhs.id) < Self.geminiModelSortRank(rhs.id)
                    }

                    // If "Only show models free with my key" is enabled, live-probe each model with a 1-token check
                    // so only models that actually succeed on this key (no HTTP 429 limit:0 / 404) are shown!
                    var verifiedFreeSet: Set<String>? = cachedFree
                    if freeOnly && verifiedFreeSet == nil && !parsed.isEmpty {
                        let probeCandidates = Array(parsed.prefix(16))
                        let verified = await Self.probeGeminiFreeTierModels(apiKey: key, models: probeCandidates)
                        verifiedFreeSet = verified
                    }

                    await MainActor.run {
                        guard self.aiAnsiProvider == .gemini else { return }
                        self.aiModelsLoading = false
                        if let vset = verifiedFreeSet {
                            self.aiVerifiedFreeModelsByKey[key] = vset
                        }
                        if parsed.isEmpty {
                            self.aiAvailableModels = []
                            self.aiModelsStatus = "Connected, but no generateContent Gemini models were returned."
                            self.aiModelsStatusIsError = true
                        } else {
                            self.aiAvailableModels = parsed
                            let visible = self.effectiveAiModelOptions
                            let validIDs = Set(visible.map(\.id))
                            if self.aiAnsiModel.isEmpty || !validIDs.contains(self.aiAnsiModel) {
                                let preferredOrder = self.aiGeminiFreeTierOnly
                                    ? ["gemini-4-hydrogen", "gemini-3.5-flash", "gemini-3-flash-preview", "gemini-3.5-flash-lite"]
                                    : ["gemini-3-pro-image", "gemini-nano-banana-3", "gemini-3.1-flash-image", "gemini-4-hydrogen", "gemini-3.5-flash"]
                                self.aiAnsiModel = preferredOrder.first(where: { validIDs.contains($0) }) ?? (visible.first?.id ?? parsed[0].id)
                                self.save()
                            }
                            if self.aiGeminiFreeTierOnly {
                                self.aiModelsStatus = "Connected · \(visible.count) free-tier \(visible.count == 1 ? "model" : "models") verified on your key."
                            } else {
                                let imgCount = parsed.filter(\.isImageModel).count
                                self.aiModelsStatus = "Connected · \(parsed.count) Gemini models (\(imgCount) 🎨 Box-Art Image-to-ANSI)."
                            }
                            self.aiModelsStatusIsError = false
                        }
                    }
                } catch {
                    await MainActor.run {
                        guard self.aiAnsiProvider == .gemini else { return }
                        self.aiModelsLoading = false
                        self.aiModelsStatus = "Could not reach Gemini API: \(error.localizedDescription)"
                        self.aiModelsStatusIsError = true
                    }
                }
            }
            return
        }

        // Local OpenAI-compatible server (Osaurus / Ollama / LM Studio)
        let base = aiAnsiEndpoint.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let modelsURLString: String
        if base.hasSuffix("/chat/completions") {
            modelsURLString = String(base.dropLast("/chat/completions".count)) + "/models"
        } else if base.hasSuffix("/models") {
            modelsURLString = base
        } else {
            modelsURLString = "\(base)/models"
        }

        let localDiskModels = AiAnsiProvider.discoveredLocalMLXModels()
        guard let url = URL(string: modelsURLString) else {
            aiAvailableModels = localDiskModels
            aiModelsStatus = "Invalid endpoint URL."
            aiModelsStatusIsError = true
            return
        }

        aiModelsLoading = true
        aiModelsStatus = "Checking local server models…"
        aiModelsStatusIsError = false

        var req = URLRequest(url: url)
        req.timeoutInterval = 5
        let key = aiAnsiApiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !key.isEmpty {
            req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        }

        Task {
            do {
                let (data, response) = try await URLSession.shared.data(for: req)
                let httpStatus = (response as? HTTPURLResponse)?.statusCode ?? 0
                let obj = (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
                guard httpStatus == 200, let arr = obj["data"] as? [[String: Any]] else {
                    await MainActor.run {
                        guard self.aiAnsiProvider == .localOpenAI else { return }
                        self.aiModelsLoading = false
                        self.aiAvailableModels = localDiskModels
                        self.aiModelsStatus = localDiskModels.isEmpty
                            ? "Server returned HTTP \(httpStatus) at \(modelsURLString)."
                            : "Server not answering — showing \(localDiskModels.count) installed local models."
                        self.aiModelsStatusIsError = userTriggered
                    }
                    return
                }

                var serverModels: [AiModelOption] = []
                var seen = Set<String>()
                for item in arr {
                    if let id = item["id"] as? String, !id.isEmpty, seen.insert(id).inserted {
                        serverModels.append(AiModelOption(id: id, label: id))
                    }
                }
                for disk in localDiskModels where seen.insert(disk.id).inserted {
                    serverModels.append(disk)
                }

                await MainActor.run {
                    guard self.aiAnsiProvider == .localOpenAI else { return }
                    self.aiModelsLoading = false
                    self.aiAvailableModels = serverModels
                    if !serverModels.isEmpty && (self.aiAnsiModel.isEmpty || !seen.contains(self.aiAnsiModel)) {
                        self.aiAnsiModel = serverModels[0].id
                        self.save()
                    }
                    self.aiModelsStatus = serverModels.isEmpty
                        ? "Connected, but server reported no models."
                        : "Connected · \(serverModels.count) local \(serverModels.count == 1 ? "model" : "models") ready."
                    self.aiModelsStatusIsError = false
                }
            } catch {
                await MainActor.run {
                    guard self.aiAnsiProvider == .localOpenAI else { return }
                    self.aiModelsLoading = false
                    self.aiAvailableModels = localDiskModels
                    self.aiModelsStatus = localDiskModels.isEmpty
                        ? "Local server not answering at \(base)."
                        : "Server offline — showing \(localDiskModels.count) installed local models (start Osaurus/Ollama to use)."
                    self.aiModelsStatusIsError = userTriggered
                }
            }
        }
    }

    nonisolated private static func probeGeminiFreeTierModels(apiKey: String, models: [AiModelOption]) async -> Set<String> {
        await withTaskGroup(of: String?.self) { group in
            for opt in models {
                group.addTask {
                    var comps = URLComponents(string: "https://generativelanguage.googleapis.com/v1beta/models/\(opt.id):generateContent")
                    comps?.queryItems = [URLQueryItem(name: "key", value: apiKey)]
                    guard let url = comps?.url else { return nil }
                    var req = URLRequest(url: url)
                    req.httpMethod = "POST"
                    req.timeoutInterval = 8
                    req.setValue("application/json", forHTTPHeaderField: "Content-Type")
                    let genCfg: [String: Any]
                    if opt.isImageModel {
                        genCfg = ["responseModalities": ["IMAGE"]]
                    } else if opt.id.contains("3.8") || opt.id.contains("3.7") || opt.id.contains("3.6") {
                        genCfg = ["maxOutputTokens": 1, "thinkingConfig": ["thinkingBudget": 0]]
                    } else {
                        genCfg = ["maxOutputTokens": 1]
                    }
                    let body: [String: Any] = [
                        "contents": [["role": "user", "parts": [["text": "."]]]],
                        "generationConfig": genCfg,
                    ]
                    req.httpBody = try? JSONSerialization.data(withJSONObject: body)
                    do {
                        let (_, response) = try await URLSession.shared.data(for: req)
                        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
                        // 200 OK or 503 transient high demand means the key HAS quota for this model;
                        // 429 (free_tier limit:0) and 404 (retired) are excluded!
                        if code == 200 || code == 503 {
                            return opt.id
                        }
                        return nil
                    } catch {
                        // On socket timeout (e.g. slow thinking model), keep only if known free-tier
                        return opt.knownFreeTier ? opt.id : nil
                    }
                }
            }
            var allowed = Set<String>()
            for await hit in group {
                if let id = hit { allowed.insert(id) }
            }
            return allowed
        }
    }

    private static func geminiModelSortRank(_ id: String) -> (Int, String) {
        let low = id.lowercased()
        let exactOrder = [
            "gemini-3-pro-image",
            "gemini-nano-banana-3",
            "gemini-3.1-flash-image",
            "gemini-3-pro-image-preview",
            "gemini-3.1-flash-image-preview",
            "gemini-3.1-flash-lite-image",
            "gemini-4-hydrogen",
            "gemini-3.5-flash",
            "gemini-3-flash-preview",
            "gemini-3.5-flash-lite",
            "gemini-3.1-flash-lite",
            "gemini-3.1-flash-lite-preview",
            "gemini-4-neon",
            "gemini-4-carbon",
            "gemini-3.1-pro-preview",
            "gemini-3.8-flash",
            "gemini-3.7-flash",
            "gemini-3.6-flash",
        ]
        if let idx = exactOrder.firstIndex(of: low) {
            return (idx, low)
        }
        return (50, low)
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

    var isWin3xMode: Bool {
        collectionMode == .exowin3x
    }

    var isDirectZipMode: Bool {
        outputFormat == .directZip
    }

    var activeCollectionPath: String {
        isWin3xMode
            ? HostTools.normalizeWin3xCollectionRoot(win3xCollection)
            : HostTools.normalizeCollectionRoot(collection)
    }

    func switchOutputFormat(_ format: OutputFormat) {
        guard format != outputFormat, !running else { return }
        outputFormat = format
        buildOutcome = .idle
        misterCopyStatus = nil
        save()
        refreshEnvironment()
        scheduleDirectZipEstimate()
    }

    func scheduleDirectZipEstimate() {
        directZipEstimateWorkItem?.cancel()
        guard isDirectZipMode else {
            directZipEstimate = nil
            directZipEstimating = false
            return
        }
        guard !selection.isEmpty else {
            directZipEstimate = nil
            directZipEstimating = false
            return
        }
        let colRoot = activeCollectionPath
        guard !colRoot.isEmpty, let python = HostTools.findPython() else {
            directZipEstimate = nil
            directZipEstimating = false
            return
        }
        let scriptCheck = URL(fileURLWithPath: converter).appendingPathComponent("packcli/direct_zip.py").path
        guard FileManager.default.fileExists(atPath: scriptCheck) else {
            directZipEstimate = nil
            directZipEstimating = false
            return
        }

        directZipEstimateReqID += 1
        let reqID = directZipEstimateReqID
        directZipEstimating = true

        let colType = collectionMode.rawValue
        let outDir = output
        let pack = effectivePackName
        let cacheGb = directZipCacheGb
        let convDir = converter
        let titlesText = selectedGames.map(\.title).joined(separator: "\n") + "\n"

        let item = DispatchWorkItem { [weak self] in
            DispatchQueue.global(qos: .userInitiated).async {
                let proc = Process()
                proc.executableURL = URL(fileURLWithPath: python)
                proc.arguments = [
                    "-m", "packcli", "direct-zip-estimate",
                    "--collection", colRoot,
                    "--collection-type", colType,
                    "--output", outDir,
                    "--pack-name", pack,
                    "--cache-gb", "\(cacheGb)",
                ]
                proc.currentDirectoryURL = URL(fileURLWithPath: convDir)
                var env = ProcessInfo.processInfo.environment
                env["PATH"] = HostTools.pathEnvironment()
                env["PYTHONPATH"] = convDir
                proc.environment = env

                let inPipe = Pipe()
                let outPipe = Pipe()
                let errPipe = Pipe()
                proc.standardInput = inPipe
                proc.standardOutput = outPipe
                proc.standardError = errPipe

                do {
                    try proc.run()
                    if let data = titlesText.data(using: .utf8) {
                        inPipe.fileHandleForWriting.write(data)
                    }
                    try? inPipe.fileHandleForWriting.close()
                    let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
                    proc.waitUntilExit()

                    var parsed: DirectZipEstimate? = nil
                    if proc.terminationStatus == 0,
                       let obj = try? JSONSerialization.jsonObject(with: outData) as? [String: Any] {
                        func int64Val(_ k: String) -> Int64 {
                            if let n = obj[k] as? NSNumber { return n.int64Value }
                            return 0
                        }
                        let freeOpt: Int64? = (obj["dest_free_bytes"] as? NSNumber)?.int64Value
                        parsed = DirectZipEstimate(
                            requestedCount: (obj["requested_count"] as? Int) ?? 0,
                            matchedCount: (obj["matched_count"] as? Int) ?? 0,
                            missingCount: (obj["missing_count"] as? Int) ?? 0,
                            missingTitles: (obj["missing_titles"] as? [String]) ?? [],
                            confFoundCount: (obj["conf_found_count"] as? Int) ?? 0,
                            oversizedFat32Count: (obj["oversized_fat32_count"] as? Int) ?? 0,
                            totalZipBytes: int64Val("total_zip_bytes"),
                            alreadyPresentCount: (obj["already_present_count"] as? Int) ?? 0,
                            bytesToCopy: int64Val("bytes_to_copy"),
                            cacheGb: (obj["cache_gb"] as? Int) ?? cacheGb,
                            cacheBytes: int64Val("cache_bytes"),
                            recommendedTotalBytes: int64Val("recommended_total_bytes"),
                            destMode: (obj["dest_mode"] as? String) ?? "staging_folder",
                            destExportRoot: (obj["dest_export_root"] as? String) ?? "",
                            destGamesDir: (obj["dest_games_dir"] as? String) ?? "",
                            destSdRoot: (obj["dest_sd_root"] as? String) ?? "",
                            destFreeBytes: freeOpt,
                            fitsCopy: (obj["fits_copy"] as? Bool) ?? true,
                            fitsWithCache: (obj["fits_with_cache"] as? Bool) ?? true
                        )
                    }
                    Task { @MainActor in
                        guard let self, self.directZipEstimateReqID == reqID else { return }
                        self.directZipEstimate = parsed
                        self.directZipEstimating = false
                    }
                } catch {
                    Task { @MainActor in
                        guard let self, self.directZipEstimateReqID == reqID else { return }
                        self.directZipEstimating = false
                    }
                }
            }
        }
        directZipEstimateWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: item)
    }

    func switchCollectionMode(_ newMode: CollectionMode) {
        guard newMode != collectionMode, !running else { return }
        savedSelectionByMode[collectionMode] = selection
        collectionMode = newMode
        isBatchFilterMutation = true
        query = ""
        filterMode = .all
        selectedGenres.removeAll()
        selectedYears.removeAll()
        cdFilter = .all
        curatedListFilter = .all
        isBatchFilterMutation = false
        packName = ""
        previewedGame = nil
        previewedGameTitle = nil
        previewArtImage = nil
        previewMetadataImage = nil
        previewBoxArtImage = nil
        previewBoxArtPath = nil
        previewError = nil
        buildOutcome = .idle
        misterCopyStatus = nil
        selection = savedSelectionByMode[newMode] ?? []
        save()
        reloadCatalog()
        refreshEnvironment()
        scheduleDirectZipEstimate()
    }

    var csvPath: String {
        URL(fileURLWithPath: converter)
            .appendingPathComponent("data/\(collectionMode.csvFilename)")
            .path
    }

    func reloadCatalog() {
        let loaded = Catalog.load(
            csvPath: csvPath,
            metadataTsvName: collectionMode.metadataTsvFilename
        )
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

        var listCounts: [CuratedListFilter: Int] = [:]
        for list in CuratedListFilter.allCases {
            listCounts[list] = list == .all ? loaded.count : loaded.filter { list.matches($0) }.count
        }
        curatedListCounts = listCounts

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
        if isDirectZipMode {
            // Direct-ZIP copies untouched .zip + dosbox.conf directly — zero qemu/mtools/cabextract needed.
            missingTools = []
        } else if isWin3xMode {
            let bootStatus = HostTools.win3xBootBaseStatus(dosassets: dosassets, converter: converter)
            let needsQemu = bootStatus.detail.contains("Boot.img")
            let req = needsQemu ? HostTools.requiredTools(for: .msdos71) : ["mformat", "mcopy", "mmd", "mattrib"]
            missingTools = req.filter { HostTools.locate($0) == nil }
        } else {
            missingTools = HostTools.requiredTools(for: dosBase).filter { HostTools.locate($0) == nil }
        }
        refreshAutoDetections()
        scheduleDirectZipEstimate()
    }

    func refreshAutoDetections() {
        let fm = FileManager.default
        let home = HostTools.home

        // 1. Auto-detect mounted eXoDOS and eXoWin3x collections
        var exoCandidates: [String] = []
        var win3xCandidates: [String] = []
        let fixedExo = ["\(home)/eXoDOS", "\(home)/Games/eXoDOS"]
        for p in fixedExo {
            if fm.fileExists(atPath: "\(p)/eXo/eXoDOS") || fm.fileExists(atPath: "\(p)/Data/Platforms/MS-DOS.xml") {
                exoCandidates.append(p)
            }
        }
        let fixedWin3x = ["\(home)/eXoWin3x", "\(home)/Games/eXoWin3x"]
        for p in fixedWin3x {
            if HostTools.win3xCollectionZipsDir(p) != nil || fm.fileExists(atPath: "\(p)/Data/Platforms/Windows 3x.xml") {
                win3xCandidates.append(p)
            }
        }
        if let vols = try? fm.contentsOfDirectory(atPath: "/Volumes") {
            for vol in vols.sorted() where !vol.hasPrefix(".") {
                let base = "/Volumes/\(vol)"
                for sub in ["\(base)/eXoDOS", base] {
                    if fm.fileExists(atPath: "\(sub)/eXo/eXoDOS") || fm.fileExists(atPath: "\(sub)/Data/Platforms/MS-DOS.xml") {
                        if !exoCandidates.contains(sub) { exoCandidates.append(sub) }
                    }
                }
                for sub in ["\(base)/eXoWin3x", "\(base)/eXoWin3X", base] {
                    if HostTools.win3xCollectionZipsDir(sub) != nil || fm.fileExists(atPath: "\(sub)/Data/Platforms/Windows 3x.xml") {
                        if !win3xCandidates.contains(sub) { win3xCandidates.append(sub) }
                    }
                }
            }
        }
        detectedExoDOSPaths = exoCandidates
        detectedExoWin3xPaths = win3xCandidates
        if win3xCollection.isEmpty, let firstW3x = win3xCandidates.first {
            win3xCollection = firstW3x
        }

        // 2. Auto-detect Win95 OSR2 boot floppy images/folders in ~/Downloads & /Volumes
        var bootCandidates: [String] = []
        let scanDirs = ["\(home)/Downloads", "\(home)/Documents", "\(home)/Desktop"]
        for dir in scanDirs {
            guard let items = try? fm.contentsOfDirectory(atPath: dir) else { continue }
            for item in items.sorted() {
                let low = item.lowercased()
                if low.contains("95") || low.contains("osr2") || low == "boot.img" || low == "dos71.img" {
                    let full = "\(dir)/\(item)"
                    if HostTools.msdos71BootImage(dosassets: full) != nil || low.hasSuffix(".img") || low.hasSuffix(".ima") {
                        if !bootCandidates.contains(full) { bootCandidates.append(full) }
                    }
                }
            }
        }
        detectedWin95BootPaths = Array(bootCandidates.prefix(4))

        // 3. Auto-detect mounted MiSTer SD card or SMB share (/Volumes/MiSTer/games/AO486, Z486, etc.)
        var misterDests: [String] = []
        let rels = isWin3xMode
            ? ["games/Z486", "media/fat/games/Z486", "Z486", "games/AO486", "media/fat/games/AO486"]
            : ["games/AO486", "media/fat/games/AO486", "AO486", "games/Z486"]
        if let vols = try? fm.contentsOfDirectory(atPath: "/Volumes") {
            for vol in vols.sorted() where !vol.hasPrefix(".") {
                let base = "/Volumes/\(vol)"
                for rel in rels {
                    let full = "\(base)/\(rel)"
                    var isDir: ObjCBool = false
                    if fm.fileExists(atPath: full, isDirectory: &isDir), isDir.boolValue {
                        if !misterDests.contains(full) { misterDests.append(full) }
                    }
                }
            }
        }
        detectedMisterDestinations = misterDests
        detectedMisterSdRoots = HostTools.detectMisterSdRoots()
    }

    func applyWin3xStarterPack(_ preset: Win3xStarterPackPreset) {
        let picks: [Game]
        switch preset {
        case .win31Classics10:
            let targets: Set<String> = ["chch3x", "comixzon", "myst", "simc2k", "simtow", "civwin", "jezzball", "skifree", "3dup", "rodent", "castwind", "cstime"]
            let exact = games.filter { targets.contains($0.dosname.lowercased()) }
            picks = exact.count >= 5
                ? Array(exact.prefix(10))
                : Array(games.sorted { ($0.communityRank ?? Int.max) < ($1.communityRank ?? Int.max) }.prefix(10))
        case .cdShowcase:
            picks = Array(
                games
                    .filter(\.hasCD)
                    .sorted { ($0.communityRank ?? Int.max) < ($1.communityRank ?? Int.max) }
                    .prefix(10)
            )
        case .top25Win3x:
            picks = Array(
                games
                    .filter { ($0.communityRank ?? Int.max) <= 25 }
                    .sorted { ($0.communityRank ?? Int.max) < ($1.communityRank ?? Int.max) }
                    .prefix(25)
            )
        case .top100Verified:
            picks = games
                .filter(\.inTop300Pack)
                .sorted { ($0.communityRank ?? Int.max) < ($1.communityRank ?? Int.max) }
        }
        guard !picks.isEmpty else { return }
        selection = Set(picks.map(\.title))
        packName = preset.packName
        if generateReadmeAns, let first = picks.first {
            loadAnsiPreview(for: first, openSheet: false)
        }
    }

    func applyStarterPack(_ preset: StarterPackPreset) {
        let picks: [Game]
        switch preset {
        case .dosClassics10:
            let targets: Set<String> = ["doom", "mi1", "quake", "duke3d", "descent", "simcity2", "wc2", "dott", "prince", "wolf3d"]
            let exact = games.filter { targets.contains($0.dosname.lowercased()) }
            picks = exact.count >= 5 ? exact : Array(games.sorted { ($0.communityRank ?? Int.max) < ($1.communityRank ?? Int.max) }.prefix(10))
        case .lucasArts:
            let targets: Set<String> = ["mi1", "mi2", "dott", "fate", "samnmax", "fullthro", "dig", "loom", "indy3", "zak", "maniac"]
            picks = games.filter { targets.contains($0.dosname.lowercased()) }
        case .idShooters:
            let targets: Set<String> = ["doom", "doom2", "quake", "wolf3d", "spear", "heretic", "hexen", "keen1", "keen4"]
            picks = games.filter { targets.contains($0.dosname.lowercased()) }
        case .top25Community:
            picks = Array(games.filter { ($0.communityRank ?? Int.max) <= 25 }.sorted { ($0.communityRank ?? Int.max) < ($1.communityRank ?? Int.max) })
        }
        guard !picks.isEmpty else { return }
        selection = Set(picks.map(\.title))
        packName = preset.packName
        if generateReadmeAns, let first = picks.first {
            loadAnsiPreview(for: first, openSheet: false)
        }
    }

    func copyPackToMister(packDir: String, destinationFolder: String) {
        let fm = FileManager.default
        let srcURL = URL(fileURLWithPath: packDir)
        let dstRoot = URL(fileURLWithPath: destinationFolder)
        let isDirectZipOverlay = fm.fileExists(atPath: srcURL.appendingPathComponent("direct_zip_manifest.json").path)
            && fm.fileExists(atPath: srcURL.appendingPathComponent("games").path)
        let convDir = converter
        let pyBin = HostTools.findPython()
        let cacheGb = directZipCacheGb
        let applyIni = directZipConfigureIni

        isCopyingToMister = true
        misterCopyStatus = isDirectZipOverlay
            ? "Copying Direct-ZIP overlay to \(HostTools.displayPath(destinationFolder))…"
            : "Copying pack files to \(HostTools.displayPath(destinationFolder))…"

        DispatchQueue.global(qos: .userInitiated).async {
            let bgFm = FileManager.default
            do {
                try bgFm.createDirectory(at: dstRoot, withIntermediateDirectories: true)
                var copiedCount = 0

                if isDirectZipOverlay {
                    func mergeTree(from srcDir: URL, to dstDir: URL, fm localFm: FileManager) throws {
                        try localFm.createDirectory(at: dstDir, withIntermediateDirectories: true)
                        let children = try localFm.contentsOfDirectory(at: srcDir, includingPropertiesForKeys: nil)
                        for child in children where !child.lastPathComponent.hasPrefix(".") {
                            var isDir: ObjCBool = false
                            localFm.fileExists(atPath: child.path, isDirectory: &isDir)
                            let target = dstDir.appendingPathComponent(child.lastPathComponent)
                            if isDir.boolValue {
                                try mergeTree(from: child, to: target, fm: localFm)
                            } else {
                                if localFm.fileExists(atPath: target.path) {
                                    let sSize = (try? localFm.attributesOfItem(atPath: child.path)[.size] as? NSNumber)?.int64Value ?? -1
                                    let dSize = (try? localFm.attributesOfItem(atPath: target.path)[.size] as? NSNumber)?.int64Value ?? -2
                                    if sSize > 0 && sSize == dSize {
                                        continue
                                    }
                                    try localFm.removeItem(at: target)
                                }
                                try localFm.copyItem(at: child, to: target)
                                copiedCount += 1
                            }
                        }
                    }

                    // Support copying either to SD root (/Volumes/MISTER) or to games/Z486
                    let srcGames = srcURL.appendingPathComponent("games")
                    let dstNameLow = dstRoot.lastPathComponent.lowercased()
                    if dstNameLow == "z486" {
                        try mergeTree(from: srcGames.appendingPathComponent("Z486"), to: dstRoot, fm: bgFm)
                    } else if dstNameLow == "games" {
                        try mergeTree(from: srcGames, to: dstRoot, fm: bgFm)
                    } else {
                        try mergeTree(from: srcGames, to: dstRoot.appendingPathComponent("games"), fm: bgFm)
                    }

                    var iniNote = ""
                    if applyIni, HostTools.isMisterSdRoot(dstRoot.path), let python = pyBin {
                        let p = Process()
                        p.executableURL = URL(fileURLWithPath: python)
                        p.arguments = ["-m", "packcli", "direct-zip-apply-ini", "--sd-root", dstRoot.path, "--cache-gb", "\(cacheGb)"]
                        p.currentDirectoryURL = URL(fileURLWithPath: convDir)
                        var env = ProcessInfo.processInfo.environment
                        env["PYTHONPATH"] = convDir
                        p.environment = env
                        try? p.run()
                        p.waitUntilExit()
                        if p.terminationStatus == 0 {
                            iniNote = " + updated downloader.ini & MiSTer.ini"
                        }
                    }

                    Task { @MainActor in
                        self.isCopyingToMister = false
                        self.misterCopyStatus = "Copied \(copiedCount) file(s) to \(HostTools.displayPath(destinationFolder))\(iniNote)!"
                    }
                    return
                }

                let items = try bgFm.contentsOfDirectory(at: srcURL, includingPropertiesForKeys: nil)
                for item in items {
                    let name = item.lastPathComponent
                    if name.hasPrefix(".") { continue }
                    let ext = item.pathExtension.lowercased()
                    var isDir: ObjCBool = false
                    bgFm.fileExists(atPath: item.path, isDirectory: &isDir)
                    let shouldCopy = ext == "vhd" || ext == "img" || (isDir.boolValue && ["cd", "floppy", "bootdisk"].contains(name.lowercased()))
                    guard shouldCopy else { continue }
                    let target = dstRoot.appendingPathComponent(name)
                    if isDir.boolValue {
                        try bgFm.createDirectory(at: target, withIntermediateDirectories: true)
                        let subItems = try bgFm.contentsOfDirectory(at: item, includingPropertiesForKeys: nil)
                        for sub in subItems where !sub.lastPathComponent.hasPrefix(".") {
                            let subTarget = target.appendingPathComponent(sub.lastPathComponent)
                            if bgFm.fileExists(atPath: subTarget.path) { try bgFm.removeItem(at: subTarget) }
                            try bgFm.copyItem(at: sub, to: subTarget)
                            copiedCount += 1
                        }
                    } else {
                        if bgFm.fileExists(atPath: target.path) { try bgFm.removeItem(at: target) }
                        try bgFm.copyItem(at: item, to: target)
                        copiedCount += 1
                    }
                }
                Task { @MainActor in
                    self.isCopyingToMister = false
                    self.misterCopyStatus = "Copied \(copiedCount) pack \(copiedCount == 1 ? "file" : "files") to \(HostTools.displayPath(destinationFolder))!"
                }
            } catch {
                Task { @MainActor in
                    self.isCopyingToMister = false
                    self.misterCopyStatus = "Copy failed: \(error.localizedDescription)"
                }
            }
        }
    }

    var hasActiveFilters: Bool {
        !selectedGenres.isEmpty || !selectedYears.isEmpty || cdFilter != .all || curatedListFilter != .all
    }

    func clearFilters() {
        isBatchFilterMutation = true
        selectedGenres.removeAll()
        selectedYears.removeAll()
        cdFilter = .all
        curatedListFilter = .all
        isBatchFilterMutation = false
        recomputeFiltered()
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

    private func recomputeFiltered() {
        guard !isBatchFilterMutation else { return }
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let hasNeedle = !needle.isEmpty
        let hasGenres = !selectedGenres.isEmpty
        let hasYears = !selectedYears.isEmpty
        let checkSelected = (filterMode == .selected)
        let checkCurated = (curatedListFilter != .all)

        var matched: [Game] = []
        matched.reserveCapacity(min(games.count, 512))
        for game in games {
            if checkSelected && !selection.contains(game.title) {
                continue
            }
            if checkCurated && !curatedListFilter.matches(game) {
                continue
            }
            switch cdFilter {
            case .all:
                break
            case .cdOnly:
                if !game.hasCD { continue }
            case .noCD:
                if game.hasCD { continue }
            }
            if hasGenres {
                if !game.genres.contains(where: { selectedGenres.contains($0) }) {
                    continue
                }
            }
            if hasYears {
                guard let y = game.year, selectedYears.contains(y) else { continue }
            }
            if hasNeedle {
                let matchesTitle = game.searchTitleLower.contains(needle)
                let matchesDosname = !matchesTitle && game.searchDosnameLower.contains(needle)
                let matchesGenre = !matchesTitle && !matchesDosname && game.searchGenresLower.contains { $0.contains(needle) }
                if !(matchesTitle || matchesDosname || matchesGenre) {
                    continue
                }
            }
            matched.append(game)
        }
        if curatedListFilter.isRankedByCommunity {
            matched.sort { ($0.communityRank ?? Int.max) < ($1.communityRank ?? Int.max) }
        }
        filtered = matched
    }

    private func recomputeSelectionDerived() {
        if selection.isEmpty {
            selectedGames = []
            selectedCDCount = 0
            return
        }
        var picked: [Game] = []
        picked.reserveCapacity(selection.count)
        var cd = 0
        for game in games where selection.contains(game.title) {
            picked.append(game)
            if game.hasCD { cd += 1 }
        }
        selectedGames = picked
        selectedCDCount = cd
    }

    /// Lazily decodes `previewBoxArtImage` off-main-thread only when the user views the Box Art tab.
    func ensurePreviewBoxArtLoaded() {
        guard previewBoxArtImage == nil, let path = previewBoxArtPath, !path.isEmpty else { return }
        let expectedPath = path
        DispatchQueue.global(qos: .userInitiated).async {
            let img = NSImage(contentsOfFile: expectedPath)
            Task { @MainActor in
                guard self.previewBoxArtPath == expectedPath else { return }
                self.previewBoxArtImage = img
            }
        }
    }

    func toggleSelection(_ game: Game) {
        if selection.contains(game.title) {
            selection.remove(game.title)
        } else {
            selection.insert(game.title)
            if generateReadmeAns {
                loadAnsiPreview(for: game, openSheet: false)
            }
        }
    }

    func loadAnsiPreview(for game: Game, openSheet: Bool = false, aiEnhance: Bool = false, clearAiCache: Bool = false) {
        previewedGame = game
        if openSheet {
            showAnsiPreviewSheet = true
        }
        let cacheKeyStr = "\(collectionMode.rawValue)|\(game.title)|\(activeCollectionPath)"
        if !aiEnhance && !clearAiCache, let cached = ansiPreviewCache.object(forKey: cacheKeyStr as NSString) {
            previewedGameTitle = cached.title
            previewFromXML = cached.fromXML
            previewIsAiEnhanced = cached.isAiEnhanced
            previewArtImage = cached.artImage
            previewMetadataImage = cached.metadataImage
            previewBoxArtImage = nil
            previewBoxArtPath = cached.boxArtPath
            previewLoading = false
            previewAiEnhancing = false
            previewError = nil
            return
        }

        if aiEnhance {
            if aiAnsiProvider == .off {
                previewError = "Enable Gemini API or Local LLM under Settings (⌘,) → AI ANSI Artist first."
                return
            }
            if aiAnsiProvider == .gemini && aiAnsiApiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                previewError = "Add your Gemini API key in Settings (⌘,) → AI ANSI Artist."
                return
            }
        }

        guard let python = HostTools.findPython() else {
            previewedGameTitle = game.title
            previewError = "Python runtime not found to generate ANSI preview."
            previewLoading = false
            return
        }

        let scriptPath = URL(fileURLWithPath: converter)
            .appendingPathComponent("mistereadmeans.py")
            .path
        guard FileManager.default.fileExists(atPath: scriptPath) else {
            previewedGameTitle = game.title
            previewError = "mistereadmeans.py not found in \(converter)."
            previewLoading = false
            return
        }

        previewRequestID += 1
        let reqID = previewRequestID
        previewedGameTitle = game.title
        previewLoading = !aiEnhance
        previewAiEnhancing = aiEnhance
        previewError = nil

        let colRoot = activeCollectionPath
        let platformArg = collectionMode.platformArg
        let convDir = converter
        let titleArg = game.title
        let dosnameArg = game.dosname
        let yearArg = game.year ?? ""
        let genresArg = game.genres.joined(separator: "; ")
        let providerArg = aiAnsiProvider.rawValue
        let apiKeyArg = aiAnsiApiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanedModel = aiAnsiModel
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(maxSplits: 1, omittingEmptySubsequences: true, whereSeparator: \.isWhitespace)
            .first.map(String.init) ?? ""
        let modelArg = cleanedModel.isEmpty ? aiAnsiProvider.defaultModel : cleanedModel
        let endpointArg = aiAnsiEndpoint.trimmingCharacters(in: .whitespacesAndNewlines)
        let layoutArg = aiAnsiLayout.rawValue
        let titleStyleArg = aiAnsiTitleStyle.rawValue

        DispatchQueue.global(qos: .userInitiated).async {
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: python)
            var args = [
                scriptPath,
                "--title", titleArg,
                "--dosname", dosnameArg,
                "--collection", colRoot,
                "--platform", platformArg,
                "--year", yearArg,
                "--genres", genresArg,
            ]
            if clearAiCache {
                args.append("--clear-ai-cache")
            }
            if aiEnhance {
                args.append(contentsOf: [
                    "--ai-enhance",
                    "--ai-provider", providerArg,
                    "--ai-api-key", apiKeyArg,
                    "--ai-model", modelArg,
                    "--ai-endpoint", endpointArg,
                    "--ai-layout", layoutArg,
                    "--ai-title-style", titleStyleArg,
                ])
            }
            proc.arguments = args
            proc.currentDirectoryURL = URL(fileURLWithPath: convDir)
            var env = ProcessInfo.processInfo.environment
            env["PATH"] = "\(HostTools.home)/.local/bin:\(HostTools.pathEnvironment())"
            env["PYTHONPATH"] = convDir
            proc.environment = env

            let outPipe = Pipe()
            let errPipe = Pipe()
            proc.standardOutput = outPipe
            proc.standardError = errPipe

            do {
                try proc.run()
                let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
                let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
                proc.waitUntilExit()

                guard proc.terminationStatus == 0,
                      let obj = try? JSONSerialization.jsonObject(with: outData) as? [String: Any],
                      let artB64 = obj["art_b64"] as? String,
                      let metaB64 = obj["metadata_b64"] as? String,
                      let artData = Data(base64Encoded: artB64),
                      let metaData = Data(base64Encoded: metaB64)
                else {
                    let errStr = String(data: errData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "Preview generator failed."
                    let lastLine = errStr.split(separator: "\n").last.map(String.init) ?? errStr
                    Task { @MainActor in
                        guard self.previewRequestID == reqID else { return }
                        self.previewLoading = false
                        self.previewAiEnhancing = false
                        self.previewError = lastLine.isEmpty ? "Could not render ANSI preview." : lastLine
                    }
                    return
                }

                let resolvedTitle = (obj["title"] as? String) ?? titleArg
                let fromXML = (obj["from_xml"] as? Bool) ?? false
                let isAi = (obj["is_ai_enhanced"] as? Bool) ?? false
                let rawBoxPath = ((obj["box_art_path"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let boxPath: String? = rawBoxPath.isEmpty ? nil : rawBoxPath
                let artImg = AnsiRenderer.render(ansiData: artData, columns: 80, rows: 25)
                let metaImg = AnsiRenderer.render(ansiData: metaData, columns: 80, rows: 25)
                let gameSlug = game.aiCacheSlug

                Task { @MainActor in
                    let cached = CachedAnsiPreview(
                        title: resolvedTitle,
                        fromXML: fromXML,
                        isAiEnhanced: isAi,
                        artImage: artImg,
                        metadataImage: metaImg,
                        boxArtPath: boxPath
                    )
                    self.ansiPreviewCache.setObject(cached, forKey: cacheKeyStr as NSString)
                    if isAi {
                        self.aiAnsiCachedSlugs.insert(gameSlug)
                    } else if clearAiCache {
                        self.aiAnsiCachedSlugs.remove(gameSlug)
                    }
                    guard self.previewRequestID == reqID else { return }
                    self.previewedGameTitle = resolvedTitle
                    self.previewFromXML = fromXML
                    self.previewIsAiEnhanced = isAi
                    self.previewArtImage = artImg
                    self.previewMetadataImage = metaImg
                    self.previewBoxArtImage = nil
                    self.previewBoxArtPath = boxPath
                    self.previewLoading = false
                    self.previewAiEnhancing = false
                    self.previewError = nil
                }
            } catch {
                let msg = error.localizedDescription
                Task { @MainActor in
                    guard self.previewRequestID == reqID else { return }
                    self.previewLoading = false
                    self.previewAiEnhancing = false
                    self.previewError = msg
                }
            }
        }
    }

    func enhanceCurrentPreviewWithAI() {
        guard let g = previewedGame ?? selectedGames.first else { return }
        loadAnsiPreview(for: g, openSheet: false, aiEnhance: true, clearAiCache: false)
    }

    func resetCurrentPreviewFromAI() {
        guard let g = previewedGame else { return }
        loadAnsiPreview(for: g, openSheet: false, aiEnhance: false, clearAiCache: true)
    }

    /// True when an AI ANSI Artist provider & credentials are configured.
    var canAutoGenerateAiAnsi: Bool {
        guard aiAnsiProvider != .off else { return false }
        if aiAnsiProvider == .gemini {
            return !aiAnsiApiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        return true
    }

    var aiAnsiCacheDirectory: String {
        let envDir = (ProcessInfo.processInfo.environment["EXODOS_AI_ANSI_CACHE"]
            ?? ProcessInfo.processInfo.environment["MISTER_AI_ANSI_CACHE"] ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return envDir.isEmpty
            ? "\(HostTools.home)/Library/Application Support/eXoDOS Toolkit/ai_ansi_cache"
            : envDir
    }

    /// Scans the AI ANSI cache directory once into an in-memory Set so SwiftUI redraws do zero disk I/O.
    func refreshAiAnsiCacheIndex() {
        let dir = aiAnsiCacheDirectory
        var slugs = Set<String>()
        if let items = try? FileManager.default.contentsOfDirectory(atPath: dir) {
            slugs.reserveCapacity(items.count)
            for item in items where item.hasSuffix(".ans") {
                slugs.insert(String(item.dropLast(4)))
            }
        }
        aiAnsiCachedSlugs = slugs
    }

    /// Matches `ansi_studio._game_slug` + `default_ai_cache_dir()` on disk.
    func aiAnsiDiskCachePath(for game: Game) -> String {
        "\(aiAnsiCacheDirectory)/\(game.aiCacheSlug).ans"
    }

    func hasDiskCachedAiAnsi(for game: Game) -> Bool {
        aiAnsiCachedSlugs.contains(game.aiCacheSlug)
    }

    var selectedGamesNeedingAiAnsiCount: Int {
        if regenerateExistingAiAnsiOnBuild {
            return selectedGames.count
        }
        var count = 0
        for g in selectedGames where !aiAnsiCachedSlugs.contains(g.aiCacheSlug) {
            count += 1
        }
        return count
    }

    func removeFromSelection(_ title: String) {
        selection.remove(title)
    }

    var allShownSelected: Bool {
        let shown = filtered
        return !shown.isEmpty && shown.allSatisfy { selection.contains($0.title) }
    }

    func selectShown() {
        let shown = filtered
        for game in shown {
            selection.insert(game.title)
        }
        if generateReadmeAns, previewedGame == nil, let first = shown.first {
            loadAnsiPreview(for: first, openSheet: false)
        }
    }

    func deselectShown() {
        for game in filtered {
            selection.remove(game.title)
        }
        if selection.isEmpty && filterMode == .selected {
            filterMode = .all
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
        return isWin3xMode ? "eXoWin3x Pack" : "DOS Pack"
    }

    var sanitizedOutputName: String {
        safeFileName(effectivePackName)
    }

    var expectedPackPreviewPath: String {
        let outDisplay = HostTools.displayPath(output)
        let folder = sanitizedOutputName
        if isDirectZipMode {
            if let est = directZipEstimate, !est.destGamesDir.isEmpty {
                return HostTools.displayPath(est.destGamesDir)
            }
            let sub = isWin3xMode ? "eXoWin3x" : "eXoDOS"
            if HostTools.isMisterSdRoot(output) {
                return "\(outDisplay)/games/Z486/\(sub)/"
            }
            return "\(outDisplay)/direct_zip/\(folder)/games/Z486/\(sub)/"
        }
        let sub = isWin3xMode ? "exowin3x" : "ao486"
        return "\(outDisplay)/\(sub)/\(folder)/\(folder).vhd"
    }

    var preflight: [PreflightItem] {
        var items: [PreflightItem] = []

        if isWin3xMode {
            // 1. eXoWin3x collection
            let normW3x = HostTools.normalizeWin3xCollectionRoot(win3xCollection)
            let zipsPath = HostTools.win3xCollectionZipsDir(win3xCollection)
            let colOK = !normW3x.isEmpty && zipsPath != nil
            items.append(PreflightItem(
                id: "win3xCollection",
                title: "eXoWin3x folder",
                ok: colOK,
                detail: colOK
                    ? HostTools.displayPath(normW3x)
                    : "Choose your main eXoWin3x folder (containing eXo/eXoWin3x).",
                technicalDetail: zipsPath
            ))

            if !isDirectZipMode {
                // 2. MS-DOS 7.1 W3XSTART boot base
                let bootStatus = HostTools.win3xBootBaseStatus(dosassets: dosassets, converter: converter)
                items.append(PreflightItem(
                    id: "dos",
                    title: "MS-DOS 7.1 W3XSTART base",
                    ok: bootStatus.ok,
                    detail: bootStatus.detail,
                    technicalDetail: bootStatus.technical
                ))
            }
        } else {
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

            if !isDirectZipMode {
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
            }
        }

        // 3. Disk creation tools + Python runtime (Direct-ZIP only needs Python!)
        let toolsReady = isDirectZipMode ? !pythonPath.isEmpty : (missingTools.isEmpty && !pythonPath.isEmpty)
        if toolsReady {
            items.append(PreflightItem(
                id: "tools",
                title: isDirectZipMode ? "Python runtime" : "Disk creation tools",
                ok: true,
                detail: isDirectZipMode ? "Ready (no Boot.img or qemu/mtools needed)" : "Installed and ready",
                technicalDetail: isDirectZipMode
                    ? "Python: \(HostTools.displayPath(pythonPath))"
                    : "Python: \(HostTools.displayPath(pythonPath)) · qemu, mtools, cabextract"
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
        let w3xBuilder = URL(fileURLWithPath: converter).appendingPathComponent("scripts/win3x_pack_builder.py").path
        let dzExporter = URL(fileURLWithPath: converter).appendingPathComponent("packcli/direct_zip.py").path
        let converterOK = FileManager.default.fileExists(atPath: packcli)
            && (!isDirectZipMode || FileManager.default.fileExists(atPath: dzExporter))
            && (!isWin3xMode || isDirectZipMode || FileManager.default.fileExists(atPath: w3xBuilder))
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
        case .win3xCollection:
            win3xCollection = HostTools.normalizeWin3xCollectionRoot(first.path)
        case .dosassets:
            var isDir: ObjCBool = false
            if FileManager.default.fileExists(atPath: first.path, isDirectory: &isDir), !isDir.boolValue {
                if first.pathExtension.lowercased() == "zip" {
                    dosassets = first.path
                } else {
                    do {
                        if !isWin3xMode && dosBase == .msdos622 {
                            dosassets = try HostTools.stageMsdos622Disks(from: urls)
                        } else {
                            dosassets = try HostTools.stageBootDiskImage(from: first)
                        }
                    } catch {
                        transientError = "Could not copy boot disk image: \(error.localizedDescription)"
                    }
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
        if isWin3xMode || singleGameLaunchMode == .mymenu {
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
        let buildDosassets = isWin3xMode ? dosassets : effectiveDosassetsForBuild
        let effectiveQemm = !isWin3xMode && targetCore.supports386MemoryManagers && includeQemm
        let yaml = recipeYAML(
            name: name,
            collectionType: collectionMode.rawValue,
            outputFormat: outputFormat.rawValue,
            directZipCacheGb: directZipCacheGb,
            directZipConfigureIni: directZipConfigureIni,
            directZipSkipExisting: directZipSkipExisting,
            directZipPrune: directZipPrune,
            games: titles,
            launcher: launcher,
            target: isWin3xMode ? "mister" : targetCore.recipeTarget,
            audio: isWin3xMode ? "sb" : audioMode.rawValue,
            dosMode: isWin3xMode ? "msdos71" : dosBase.rawValue,
            includeQemm: effectiveQemm,
            generateReadmeAns: generateReadmeAns,
            readmePreviewStyle: readmePreviewStyle.rawValue,
            fullscreenAnsi: myMenuFullscreenAnsi,
            overlayDelay: myMenuOverlayDelaySecs,
            saveBufferPercent: saveBufferPercent,
            win3xStreamVhdMb: isWin3xMode ? win3xStreamVhdMb : 0,
            win3xResume: isWin3xMode ? win3xResumeBuild : false,
            collection: activeCollectionPath,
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
        if isDirectZipMode {
            let coreName = isWin3xMode ? "eXoWin3x" : "eXoDOS"
            append("Target: MiSTer FPGA — \(coreName) Direct-ZIP Core (z486 + MiSTer_exo)\n")
            append("Mode: Untouched .zip archives + \(isWin3xMode ? "!win3x" : "!dos")/dosbox.conf (cache: \(directZipCacheGb) GB)\n")
            append("Destination: \(expectedPackPreviewPath)\n\n")
        } else if isWin3xMode {
            append("Target: MiSTer FPGA — eXoWin3x / z486 (S3 Vision864 + SB16)\n")
            append("Mode: Windows 3.1 FAT32 VHD (MS-DOS 7.1 W3XSTART + MyMenu)\n")
            let streamNote = win3xStreamVhdMb > 0 ? "\(win3xStreamVhdMb) MB streaming VHD" : "Auto-sized FAT32 VHD"
            append("\(streamNote) · \(generateReadmeAns ? readmePreviewStyle.shortLabel : "No README") · external CD/floppy media\n\n")
        } else {
            append("Target: \(targetCore.title)\n")
            append(launcher == "none"
                ? "Mode: Direct boot into game (sound menu preserved)\n"
                : "Mode: MyMenu multi-game launcher\n")
            append("\(dosBase.shortLabel) · \(audioMode.shortLabel) · ~\(saveBufferPercent)% free space · \(generateReadmeAns ? readmePreviewStyle.shortLabel : "No README") · external CD/floppy media\n\n")
        }

        if !isDirectZipMode && generateReadmeAns && autoGenerateAiAnsiOnBuild {
            if canAutoGenerateAiAnsi {
                runBatchAiAnsiThenBuild(
                    games: selectedGames,
                    python: python,
                    recipeURL: recipeURL,
                    buildDosassets: buildDosassets
                )
                return
            } else {
                append("<WARNING> Auto-generate AI ANSI art is enabled, but no AI provider/key is configured in Settings (⌘,) — continuing with local TheDraw ANSI art.\n\n")
            }
        }

        launchPackBuildProcess(python: python, recipeURL: recipeURL, buildDosassets: buildDosassets)
    }

    private func runBatchAiAnsiThenBuild(
        games: [Game],
        python: String,
        recipeURL: URL,
        buildDosassets: String
    ) {
        let scriptPath = URL(fileURLWithPath: converter)
            .appendingPathComponent("mistereadmeans.py")
            .path
        guard FileManager.default.fileExists(atPath: scriptPath) else {
            append("<WARNING> mistereadmeans.py not found in \(converter) — skipping AI ANSI batch generation.\n\n")
            launchPackBuildProcess(python: python, recipeURL: recipeURL, buildDosassets: buildDosassets)
            return
        }

        let colRoot = activeCollectionPath
        let platformArg = collectionMode.platformArg
        let modeRaw = collectionMode.rawValue
        let convDir = converter
        let collectionKey = activeCollectionPath
        let providerArg = aiAnsiProvider.rawValue
        let providerTitle = aiAnsiProvider.shortTitle
        let apiKeyArg = aiAnsiApiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanedModel = aiAnsiModel
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(maxSplits: 1, omittingEmptySubsequences: true, whereSeparator: \.isWhitespace)
            .first.map(String.init) ?? ""
        let modelArg = cleanedModel.isEmpty ? aiAnsiProvider.defaultModel : cleanedModel
        let endpointArg = aiAnsiEndpoint.trimmingCharacters(in: .whitespacesAndNewlines)
        let layoutArg = aiAnsiLayout.rawValue
        let titleStyleArg = aiAnsiTitleStyle.rawValue
        let regenerateExisting = regenerateExistingAiAnsiOnBuild
        let workerCount = (providerArg == "agy") ? 3 : 4
        let gamesByTitle: [String: Game] = Dictionary(
            uniqueKeysWithValues: games.map { ($0.title, $0) }
        )

        let batchPayload: [[String: Any]] = games.map { game in
            [
                "title": game.title,
                "dosname": game.dosname,
                "year": game.year ?? "",
                "genres": game.genres.joined(separator: "; "),
                "regenerate": regenerateExisting,
            ]
        }
        let batchFileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("mister-ai-batch-\(UUID().uuidString.prefix(8)).json")
        do {
            let data = try JSONSerialization.data(withJSONObject: batchPayload)
            try data.write(to: batchFileURL, options: .atomic)
        } catch {
            append("<WARNING> Could not write AI batch manifest: \(error.localizedDescription) — skipping AI ANSI batch.\n\n")
            launchPackBuildProcess(python: python, recipeURL: recipeURL, buildDosassets: buildDosassets)
            return
        }

        append("=== AI ANSI Art Batch Generation (\(games.count) \(games.count == 1 ? "game" : "games") · \(providerTitle) · \(modelArg) · \(workerCount) parallel workers) ===\n")

        DispatchQueue.global(qos: .userInitiated).async {
            defer {
                try? FileManager.default.removeItem(at: batchFileURL)
            }
            var generatedCount = 0
            var reusedCount = 0
            var failedCount = 0
            var completedCount = 0
            let total = games.count

            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: python)
            proc.arguments = [
                "-u",
                scriptPath,
                "--batch-file", batchFileURL.path,
                "--workers", "\(workerCount)",
                "--collection", colRoot,
                "--platform", platformArg,
                "--ai-provider", providerArg,
                "--ai-api-key", apiKeyArg,
                "--ai-model", modelArg,
                "--ai-endpoint", endpointArg,
                "--ai-layout", layoutArg,
                "--ai-title-style", titleStyleArg,
            ]
            proc.currentDirectoryURL = URL(fileURLWithPath: convDir)
            var env = ProcessInfo.processInfo.environment
            env["PATH"] = "\(HostTools.home)/.local/bin:\(HostTools.pathEnvironment())"
            env["PYTHONPATH"] = convDir
            proc.environment = env

            let outPipe = Pipe()
            let errPipe = Pipe()
            proc.standardOutput = outPipe
            proc.standardError = errPipe

            DispatchQueue.main.sync {
                self.process = proc
            }

            func handleEventLine(_ line: String) {
                guard let lineData = line.data(using: .utf8),
                      let obj = try? JSONSerialization.jsonObject(with: lineData) as? [String: Any],
                      let event = obj["event"] as? String
                else { return }

                let title = (obj["title"] as? String) ?? ""
                let idx = (obj["index"] as? Int) ?? 0
                let slot = idx >= 0 ? "[\(idx + 1)/\(total)]" : ""

                switch event {
                case "reused":
                    reusedCount += 1
                    completedCount += 1
                    let slug = (obj["slug"] as? String) ?? gamesByTitle[title]?.aiCacheSlug ?? ""
                    Task { @MainActor in
                        if !slug.isEmpty { self.aiAnsiCachedSlugs.insert(slug) }
                        self.append("  \(slot) \(title) — reusing cached AI ANSI art\n")
                    }
                case "started":
                    let doneSoFar = completedCount
                    Task { @MainActor in
                        self.buildOutcome = .running(phase: "Generating AI ANSI art (\(doneSoFar)/\(total) done, \(workerCount) workers): \(title)…")
                        self.append("  \(slot) Generating AI ANSI art for \(title)…\n")
                    }
                case "model_switch":
                    let newModel = (obj["new_model"] as? String) ?? "gemini-4-neon-high"
                    Task { @MainActor in
                        self.append("    ↻ Third-party model quota reached — switching remaining AI batch to \(newModel)…\n")
                    }
                case "done":
                    generatedCount += 1
                    completedCount += 1
                    let resolvedTitle = (obj["resolved_title"] as? String) ?? title
                    let fromXML = (obj["from_xml"] as? Bool) ?? false
                    let modelUsed = ((obj["ai_model_used"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                    let rawBoxPath = ((obj["box_art_path"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                    let boxPath: String? = rawBoxPath.isEmpty ? nil : rawBoxPath
                    let slug = (obj["slug"] as? String) ?? gamesByTitle[title]?.aiCacheSlug ?? ""
                    let artData = (obj["art_b64"] as? String).flatMap { Data(base64Encoded: $0) }
                    let metaData = (obj["metadata_b64"] as? String).flatMap { Data(base64Encoded: $0) }
                    let artImg = artData.flatMap { AnsiRenderer.render(ansiData: $0, columns: 80, rows: 25) }
                    let metaImg = metaData.flatMap { AnsiRenderer.render(ansiData: $0, columns: 80, rows: 25) }
                    let artByteCount = (obj["art_bytes"] as? Int) ?? (artData?.count ?? 0)
                    let cacheKeyStr = "\(modeRaw)|\(title)|\(collectionKey)"
                    let gameObj = gamesByTitle[title]
                    let doneNow = completedCount

                    Task { @MainActor in
                        if !slug.isEmpty { self.aiAnsiCachedSlugs.insert(slug) }
                        let cached = CachedAnsiPreview(
                            title: resolvedTitle,
                            fromXML: fromXML,
                            isAiEnhanced: true,
                            artImage: artImg,
                            metadataImage: metaImg,
                            boxArtPath: boxPath
                        )
                        self.ansiPreviewCache.setObject(cached, forKey: cacheKeyStr as NSString)
                        if let g = gameObj {
                            self.previewedGame = g
                        }
                        self.previewedGameTitle = resolvedTitle
                        self.previewFromXML = fromXML
                        self.previewIsAiEnhanced = true
                        self.previewArtImage = artImg
                        self.previewMetadataImage = metaImg
                        self.previewBoxArtImage = nil
                        self.previewBoxArtPath = boxPath
                        self.previewLoading = false
                        self.previewAiEnhancing = false
                        self.previewError = nil
                        self.buildOutcome = .running(phase: "Generating AI ANSI art (\(doneNow)/\(total) done)…")

                        let suffix = modelUsed.isEmpty ? "" : " · \(modelUsed)"
                        self.append("    ✓ \(slot) Generated AI art for \(title) (\(artByteCount) bytes\(suffix)) — replaced in-app preview\n")
                    }
                case "quota_exhausted":
                    failedCount += 1
                    completedCount += 1
                    let errMsg = (obj["error"] as? String) ?? "AI quota limit reached"
                    let remaining = max(0, total - completedCount)
                    let savedSoFar = generatedCount + reusedCount
                    Task { @MainActor in
                        self.append("    <WARNING> \(slot) AI ANSI failed for \(title): \(errMsg)\n")
                        self.append("  ⚠ AI quota limit reached — stopping AI batch early so the pack build starts immediately (\(remaining) remaining games will use local 90s TheDraw art; all \(savedSoFar) generated artworks are cached for next time).\n")
                    }
                case "skipped":
                    failedCount += 1
                    completedCount += 1
                case "error":
                    failedCount += 1
                    completedCount += 1
                    let errMsg = (obj["error"] as? String) ?? "Unknown error"
                    Task { @MainActor in
                        self.append("    <WARNING> \(slot) AI ANSI failed for \(title): \(errMsg) — falling back to local TheDraw art\n")
                    }
                default:
                    break
                }
            }

            do {
                try proc.run()
                let reader = outPipe.fileHandleForReading
                var buffer = Data()
                let newline = UInt8(ascii: "\n")
                while true {
                    let chunk = reader.availableData
                    if chunk.isEmpty { break }
                    buffer.append(chunk)
                    while let nlIdx = buffer.firstIndex(of: newline) {
                        let lineData = buffer[buffer.startIndex..<nlIdx]
                        buffer.removeSubrange(buffer.startIndex...nlIdx)
                        if let lineStr = String(data: lineData, encoding: .utf8), !lineStr.isEmpty {
                            handleEventLine(lineStr)
                        }
                    }
                }
                if !buffer.isEmpty, let tail = String(data: buffer, encoding: .utf8), !tail.isEmpty {
                    handleEventLine(tail)
                }
                let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
                proc.waitUntilExit()

                DispatchQueue.main.sync {
                    if self.process === proc {
                        self.process = nil
                    }
                }

                let cancelledAfter = DispatchQueue.main.sync { self.cancelledByUser }
                if cancelledAfter {
                    Task { @MainActor in
                        self.append("\nCancelled during AI ANSI art generation.\n")
                        self.running = false
                        self.isInstallingTools = false
                        self.process = nil
                        self.buildOutcome = .cancelled
                    }
                    return
                }

                if proc.terminationStatus != 0,
                   let errTxt = String(data: errData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
                   !errTxt.isEmpty {
                    Task { @MainActor in
                        self.append("  <WARNING> AI batch worker exited \(proc.terminationStatus): \(errTxt)\n")
                    }
                }
            } catch {
                DispatchQueue.main.sync {
                    if self.process === proc {
                        self.process = nil
                    }
                }
                let errMsg = error.localizedDescription
                Task { @MainActor in
                    self.append("  <WARNING> Could not launch AI ANSI batch worker: \(errMsg)\n")
                }
            }

            let summary = "AI ANSI batch complete: \(generatedCount) generated, \(reusedCount) cached\(failedCount > 0 ? ", \(failedCount) fallback" : "").\n\n"
            Task { @MainActor in
                if self.cancelledByUser {
                    self.running = false
                    self.isInstallingTools = false
                    self.process = nil
                    self.buildOutcome = .cancelled
                    return
                }
                self.append(summary)
                self.buildOutcome = .running(phase: "Building pack with generated ANSI art…")
                self.launchPackBuildProcess(
                    python: python,
                    recipeURL: recipeURL,
                    buildDosassets: buildDosassets
                )
            }
        }
    }

    private func launchPackBuildProcess(python: String, recipeURL: URL, buildDosassets: String) {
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
        env["EXOWIN3X_COLLECTION"] = HostTools.normalizeWin3xCollectionRoot(win3xCollection)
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
                if line.contains("] Copying ") || line.contains("] Reusing ") {
                    buildOutcome = .running(phase: line)
                } else if line.contains("Updating MiSTer downloader.ini") {
                    buildOutcome = .running(phase: "Updating downloader.ini & MiSTer.ini…")
                } else if line.contains("Loading metadatas") {
                    buildOutcome = .running(phase: "Loading eXoDOS metadata…")
                } else if line.contains("Preparing MS-DOS 7.1 W3XSTART") {
                    buildOutcome = .running(phase: "Preparing MS-DOS 7.1 W3XSTART boot base…")
                } else if line.contains("] Staging ") || line.contains("] Reusing staged ") {
                    buildOutcome = .running(phase: line)
                } else if line.contains("[BATCH FLUSH]") {
                    buildOutcome = .running(phase: line)
                } else if line.contains("Generating MyMenu 80x25 ANSI") {
                    buildOutcome = .running(phase: "Generating MyMenu 80×25 ANSI art & metadata…")
                } else if line.contains("Initializing ") && line.contains("streaming FAT32 VHD") {
                    buildOutcome = .running(phase: "Initializing streaming FAT32 VHD…")
                } else if line.contains("Finalizing streaming FAT32 VHD") {
                    buildOutcome = .running(phase: "Finalizing FAT32 VHD footer & FSInfo…")
                } else if line.contains("Creating ") && line.contains("FAT32 VHD") {
                    buildOutcome = .running(phase: "Creating MS-DOS 7.1 + Windows 3.1 FAT32 VHD…")
                } else if line.contains("starting conversion") {
                    buildOutcome = .running(phase: "Converting game files and launch scripts…")
                } else if line.contains("Assembling MyMenu") {
                    buildOutcome = .running(phase: "Assembling MyMenu launcher…")
                } else if line.contains("Moving cd folder") {
                    buildOutcome = .running(phase: "Organizing external CD and floppy images…")
                } else if line.contains("dosforge create:") || line.contains("Building ao486 VHD") {
                    buildOutcome = .running(phase: "Building DOS VHD image on local SSD (this may take a few minutes)…")
                } else if line.contains("Copying finished pack to") {
                    buildOutcome = .running(phase: "Copying finished pack to destination folder…")
                }
            }
        }
    }

    private func handleTermination(status: Int32, isToolInstall: Bool) {
        append("\nFinished with exit \(status).\n")
        persistLogToDisk()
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
            let fallbackSub = isWin3xMode ? "exowin3x" : "ao486"
            let fallbackDir = URL(fileURLWithPath: output).appendingPathComponent(fallbackSub).path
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

    var lastBuildLogURL: URL {
        URL(fileURLWithPath: "\(HostTools.home)/Library/Logs/eXoDOS Toolkit/last-build.log")
    }

    func openLogFile() {
        let url = lastBuildLogURL
        let dir = url.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        if !log.isEmpty {
            try? log.write(to: url, atomically: true, encoding: .utf8)
        }
        if FileManager.default.fileExists(atPath: url.path) {
            NSWorkspace.shared.open(url)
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

    private func persistLogToDisk() {
        let url = lastBuildLogURL
        let text = log
        DispatchQueue.global(qos: .utility).async {
            let dir = url.deletingLastPathComponent()
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try? text.write(to: url, atomically: true, encoding: .utf8)
        }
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
        collectionType: String = "exodos",
        outputFormat: String = "vhd",
        directZipCacheGb: Int = 32,
        directZipConfigureIni: Bool = true,
        directZipSkipExisting: Bool = true,
        directZipPrune: Bool = false,
        games: [String],
        launcher: String,
        target: String,
        audio: String,
        dosMode: String,
        includeQemm: Bool,
        generateReadmeAns: Bool,
        readmePreviewStyle: String,
        fullscreenAnsi: Bool = false,
        overlayDelay: Double = 2.0,
        saveBufferPercent: Int,
        win3xStreamVhdMb: Int = 0,
        win3xResume: Bool = false,
        collection: String,
        output: String,
        dosassets: String
    ) -> String {
        var lines = [
            "# eXoDOS Toolkit recipe.",
            "name: \(yamlQuote(name))",
            "collection_type: \(collectionType)",
            "output_format: \(outputFormat)",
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
            "  output_format: \(outputFormat)",
            "  launcher: \(launcher)",
            "  target: \(target)",
            "  audio: \(audio)",
            "  prefer_gus: \(audio == "gus" ? "true" : "false")",
            "  dos: \(dosMode)",
            "  include_qemm: \(includeQemm ? "true" : "false")",
            "  generate_readme_ans: \(generateReadmeAns ? "true" : "false")",
            "  readme_preview_style: \(readmePreviewStyle)",
            "  fullscreen_ansi: \(fullscreenAnsi ? "true" : "false")",
            "  overlay_delay: \(String(format: "%g", max(0.5, overlayDelay)))",
            "  save_buffer_percent: \(saveBufferPercent)",
        ])
        if outputFormat == "direct_zip" {
            lines.append("  direct_zip_cache_gb: \(max(4, directZipCacheGb))")
            lines.append("  direct_zip_configure_ini: \(directZipConfigureIni ? "true" : "false")")
            lines.append("  direct_zip_skip_existing: \(directZipSkipExisting ? "true" : "false")")
            lines.append("  direct_zip_prune: \(directZipPrune ? "true" : "false")")
        }
        if collectionType == "exowin3x" {
            lines.append("  win3x_stream_vhd_mb: \(max(0, win3xStreamVhdMb))")
            lines.append("  win3x_resume: \(win3xResume ? "true" : "false")")
        }
        lines.append("")
        return lines.joined(separator: "\n")
    }

    private func yamlQuote(_ value: String) -> String {
        let escaped = value
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        return "\"\(escaped)\""
    }
}
