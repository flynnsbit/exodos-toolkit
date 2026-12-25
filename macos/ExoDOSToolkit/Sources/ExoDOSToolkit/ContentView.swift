import AppKit
import SwiftUI
import UniformTypeIdentifiers

enum PathField: String, Identifiable {
    case collection, win3xCollection, dosassets, output, converter
    var id: String { rawValue }
}

enum PreviewTab: String, CaseIterable, Identifiable {
    case readme = "README.ANS"
    case readme2 = "README2.ANS"
    case boxArt = "Box Art"
    var id: String { rawValue }
}

struct ContentView: View {
    @ObservedObject var model: PackModel
    @State private var confirmSetupSheet = false
    @State private var previewTab: PreviewTab = .readme
    @State private var showGenresPopover = false
    @State private var showYearsPopover = false
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        NavigationSplitView {
            sidebar
        } detail: {
            detail
        }
        .navigationSplitViewStyle(.balanced)
        .frame(minWidth: 960, minHeight: 640)
        .toolbar {
            ToolbarItem(placement: .automatic) {
                Button {
                    model.showWizard = true
                } label: {
                    Label("Setup Wizard", systemImage: "wand.and.stars")
                }
                .help("Run the guided setup and configuration wizard")
            }
            ToolbarItem(placement: .automatic) {
                Button {
                    openSettings()
                } label: {
                    Label("Settings", systemImage: "gearshape")
                }
                .help("Configure folders and advanced engine settings (⌘,)")
            }
        }
        .onAppear {
            model.reloadCatalog()
            model.refreshEnvironment()
            model.openWizardIfNeededOnLaunch()
        }
        .sheet(isPresented: $model.showWizard) {
            SetupWizardView(model: model)
        }
        .sheet(isPresented: $confirmSetupSheet) {
            ToolSetupSheet(model: model, isPresented: $confirmSetupSheet)
        }
        .sheet(isPresented: $model.showAnsiPreviewSheet) {
            AnsiPreviewSheet(model: model, initialTab: previewTab)
        }
    }

    // MARK: - Sidebar (Game Library)

    private var sidebar: some View {
        Group {
            if model.games.isEmpty {
                ContentUnavailableView {
                    Label("Game Catalog Not Found", systemImage: "books.vertical")
                } description: {
                    Text("The bundled eXoDOS game catalog could not be loaded.")
                } actions: {
                    Button("Reload Catalog") { model.reloadCatalog() }
                    Button("Open Settings…") { openSettings() }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if model.filtered.isEmpty {
                if model.filterMode == .selected && model.selection.isEmpty && !model.hasActiveFilters {
                    ContentUnavailableView {
                        Label("No Games Selected", systemImage: "checkmark.circle")
                    } description: {
                        Text("Switch to All to pick one or more DOS games for your pack.")
                    } actions: {
                        Button("Show All Games") { model.filterMode = .all }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if !model.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    ContentUnavailableView {
                        Label("No Results for \"\(model.query)\"", systemImage: "magnifyingglass")
                    } description: {
                        Text(model.hasActiveFilters
                             ? "Try adjusting your search or clearing the active filters."
                             : "Try a different game title, genre, or DOS name.")
                    } actions: {
                        Button("Clear Search") { model.query = "" }
                        if model.hasActiveFilters {
                            Button("Clear Filters") { model.clearFilters() }
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ContentUnavailableView {
                        Label("No Matching Games", systemImage: "line.3.horizontal.decrease.circle")
                    } description: {
                        Text("No games match the selected genre, year, and CD filters.")
                    } actions: {
                        Button("Reset Filters") { model.clearFilters() }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            } else {
                List(model.filtered) { game in
                    GameRow(
                        game: game,
                        isSelected: model.selection.contains(game.title),
                        isPreviewed: model.previewedGameTitle == game.title || model.previewedGameTitle == game.displayName,
                        showRankBadge: model.curatedListFilter.isRankedByCommunity,
                        onToggle: { model.toggleSelection(game) },
                        onPreview: { model.loadAnsiPreview(for: game, openSheet: false) }
                    )
                }
                .listStyle(.sidebar)
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            sidebarHeader
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            sidebarFooter
        }
        .navigationSplitViewColumnWidth(min: 290, ideal: 340, max: 440)
    }

    private var sidebarHeader: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Collection mode switcher (eXoDOS vs eXoWin3x)
            Picker("Collection", selection: Binding(
                get: { model.collectionMode },
                set: { model.switchCollectionMode($0) }
            )) {
                ForEach(CollectionMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .disabled(model.running)
            .help("Switch between eXoDOS (MS-DOS) and eXoWin3x (Windows 3.1 S3 Accelerated) pack building")

            // Inline search bar paired directly with the game list
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                    .font(.callout)
                TextField(
                    model.games.isEmpty ? "Search games…" : "Search \(model.games.count.formatted()) games…",
                    text: $model.query
                )
                .textFieldStyle(.plain)
                if !model.query.isEmpty {
                    Button {
                        model.query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Clear search")
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 7))
            .overlay(
                RoundedRectangle(cornerRadius: 7)
                    .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1)
            )

            Picker("Filter", selection: $model.filterMode) {
                Text("All (\(model.games.count.formatted()))").tag(GameFilterMode.all)
                Text("Selected (\(model.selection.count))").tag(GameFilterMode.selected)
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            // Top/Favorites, Genre, Year, and CD filter bar
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    Menu {
                        curatedListMenuButton(.all)
                        Divider()
                        if model.isWin3xMode {
                            curatedListMenuButton(.exodosFavorites, customTitle: "eXoWin3x Favorites")
                            curatedListMenuButton(.misterTop300, customTitle: "Top 100 Verified Pack")
                            curatedListMenuButton(.communityTop300, customTitle: "Top Rated Win3.1")
                        } else {
                            curatedListMenuButton(.exodosFavorites)
                            curatedListMenuButton(.communityTop300)
                            curatedListMenuButton(.communityTop500)
                            curatedListMenuButton(.misterTop300)
                            Divider()
                            curatedListMenuButton(.mt32)
                            curatedListMenuButton(.sc55)
                            curatedListMenuButton(.gus)
                            curatedListMenuButton(.glide3dfx)
                            curatedListMenuButton(.qualityFreeware)
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: model.curatedListFilter != .all ? "star.fill" : "star")
                                .font(.caption2)
                            Text(model.curatedListFilter.pillTitle)
                                .font(.caption.weight(model.curatedListFilter != .all ? .semibold : .regular))
                                .lineLimit(1)
                        }
                        .foregroundStyle(model.curatedListFilter != .all ? Color.accentColor : Color.primary)
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        model.curatedListFilter != .all ? Color.accentColor.opacity(0.18) : Color(nsColor: .controlBackgroundColor),
                        in: RoundedRectangle(cornerRadius: 6)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(
                                model.curatedListFilter != .all ? Color.accentColor.opacity(0.6) : Color(nsColor: .separatorColor),
                                lineWidth: 1
                            )
                    )
                    .help("Filter by eXoDOS Favorites, Community Top 300/500, Top 300 Packlist, or official hardware playlists")

                    Button {
                        showGenresPopover.toggle()
                    } label: {
                        filterPillLabel(
                            title: genreButtonTitle,
                            icon: "tag",
                            active: !model.selectedGenres.isEmpty
                        )
                    }
                    .buttonStyle(.plain)
                    .popover(isPresented: $showGenresPopover, arrowEdge: .bottom) {
                        GenreFilterPopover(model: model)
                    }
                    .help("Filter by one or more game genres")

                    Button {
                        showYearsPopover.toggle()
                    } label: {
                        filterPillLabel(
                            title: yearButtonTitle,
                            icon: "calendar",
                            active: !model.selectedYears.isEmpty
                        )
                    }
                    .buttonStyle(.plain)
                    .popover(isPresented: $showYearsPopover, arrowEdge: .bottom) {
                        YearFilterPopover(model: model)
                    }
                    .help("Filter by release year or decade")

                    Menu {
                        Button {
                            model.cdFilter = .all
                        } label: {
                            if model.cdFilter == .all {
                                Label("All Media (\(model.games.count.formatted()))", systemImage: "checkmark")
                            } else {
                                Text("All Media (\(model.games.count.formatted()))")
                            }
                        }
                        Button {
                            model.cdFilter = .cdOnly
                        } label: {
                            if model.cdFilter == .cdOnly {
                                Label("Games with CD (\(model.totalCDGames.formatted()))", systemImage: "checkmark")
                            } else {
                                Text("Games with CD (\(model.totalCDGames.formatted()))")
                            }
                        }
                        Button {
                            model.cdFilter = .noCD
                        } label: {
                            let nonCD = max(0, model.games.count - model.totalCDGames)
                            if model.cdFilter == .noCD {
                                Label("No CD / Floppy & HDD (\(nonCD.formatted()))", systemImage: "checkmark")
                            } else {
                                Text("No CD / Floppy & HDD (\(nonCD.formatted()))")
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "opticaldisc")
                                .font(.caption2)
                            Text(cdButtonTitle)
                                .font(.caption.weight(model.cdFilter != .all ? .semibold : .regular))
                                .lineLimit(1)
                        }
                        .foregroundStyle(model.cdFilter != .all ? Color.accentColor : Color.primary)
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        model.cdFilter != .all ? Color.accentColor.opacity(0.18) : Color(nsColor: .controlBackgroundColor),
                        in: RoundedRectangle(cornerRadius: 6)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(
                                model.cdFilter != .all ? Color.accentColor.opacity(0.6) : Color(nsColor: .separatorColor),
                                lineWidth: 1
                            )
                    )
                    .help("Filter by games that include CD-ROM images")
                }
            }

            if model.hasActiveFilters {
                activeFilterChipsRow
            }

            HStack(spacing: 10) {
                Text(sidebarCountLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
                if isFilteredView, !model.filtered.isEmpty {
                    if model.allShownSelected {
                        Button("Deselect All") {
                            model.deselectShown()
                        }
                        .buttonStyle(.link)
                        .font(.caption)
                    } else {
                        Button("Select All (\(model.filtered.count))") {
                            model.selectShown()
                        }
                        .buttonStyle(.link)
                        .font(.caption)
                    }
                }
                if model.hasActiveFilters {
                    Button("Reset") {
                        model.clearFilters()
                    }
                    .buttonStyle(.link)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(.bar)
        .overlay(alignment: .bottom) { Divider() }
    }

    private var isFilteredView: Bool {
        !model.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || model.hasActiveFilters
    }

    private var genreButtonTitle: String {
        if model.selectedGenres.isEmpty { return "Genres" }
        if model.selectedGenres.count == 1, let only = model.selectedGenres.first {
            return only.count > 12 ? String(only.prefix(11)) + "…" : only
        }
        return "\(model.selectedGenres.count) Genres"
    }

    private var yearButtonTitle: String {
        if model.selectedYears.isEmpty { return "Years" }
        if model.selectedYears.count == 1, let only = model.selectedYears.first {
            return only
        }
        return "\(model.selectedYears.count) Years"
    }

    private var cdButtonTitle: String {
        switch model.cdFilter {
        case .all: return "CD"
        case .cdOnly: return "CD Only"
        case .noCD: return "No CD"
        }
    }

    private func filterPillLabel(title: String, icon: String, active: Bool) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.caption2)
            Text(title)
                .font(.caption.weight(active ? .semibold : .regular))
                .lineLimit(1)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            active ? Color.accentColor.opacity(0.18) : Color(nsColor: .controlBackgroundColor),
            in: RoundedRectangle(cornerRadius: 6)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .strokeBorder(
                    active ? Color.accentColor.opacity(0.6) : Color(nsColor: .separatorColor),
                    lineWidth: 1
                )
        )
        .foregroundStyle(active ? Color.accentColor : Color.primary)
    }

    private func curatedListMenuButton(_ list: CuratedListFilter, customTitle: String? = nil) -> some View {
        let count = model.curatedListCounts[list] ?? 0
        let label = "\(customTitle ?? list.menuTitle) (\(count.formatted()))"
        return Button {
            model.curatedListFilter = list
        } label: {
            if model.curatedListFilter == list {
                Label(label, systemImage: "checkmark")
            } else {
                Text(label)
            }
        }
    }

    private var activeFilterChipsRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 5) {
                if model.curatedListFilter != .all {
                    removableFilterChip(model.curatedListFilter.menuTitle) {
                        model.curatedListFilter = .all
                    }
                }
                if model.cdFilter != .all {
                    removableFilterChip(model.cdFilter == .cdOnly ? "Has CD" : "No CD") {
                        model.cdFilter = .all
                    }
                }
                ForEach(model.selectedGenres.sorted(), id: \.self) { genre in
                    removableFilterChip(genre) {
                        model.toggleGenre(genre)
                    }
                }
                ForEach(model.selectedYears.sorted(), id: \.self) { year in
                    removableFilterChip(year) {
                        model.toggleYear(year)
                    }
                }
            }
        }
    }

    private func removableFilterChip(_ label: String, onRemove: @escaping () -> Void) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .font(.caption2.weight(.medium))
                .lineLimit(1)
            Button(action: onRemove) {
                Image(systemName: "xmark")
                    .font(.system(size: 8, weight: .bold))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(Color.accentColor.opacity(0.14), in: Capsule())
        .foregroundStyle(Color.accentColor)
    }

    private var sidebarCountLabel: String {
        if isFilteredView {
            return "\(model.filtered.count.formatted()) of \(model.games.count.formatted()) games"
        }
        if model.filterMode == .selected {
            return "\(model.selection.count) in pack"
        }
        return model.catalogNote
    }

    private var sidebarFooter: some View {
        HStack {
            Text(model.selection.count == 1 ? "1 game selected" : "\(model.selection.count) games selected")
                .font(.caption.weight(.medium))
                .foregroundStyle(model.selection.isEmpty ? .secondary : .primary)
            Spacer()
            Button("Clear") {
                model.clearSelection()
            }
            .buttonStyle(.borderless)
            .font(.caption)
            .disabled(model.selection.isEmpty)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.bar)
        .overlay(alignment: .top) { Divider() }
    }

    // MARK: - Detail (Pack Builder + Collapsible Log)

    private var detail: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let err = model.transientError {
                        InlineBanner(
                            icon: "exclamationmark.triangle.fill",
                            tint: .orange,
                            title: "Path Notice",
                            message: err
                        ) {
                            Button("Dismiss") { model.transientError = nil }
                                .buttonStyle(.borderless)
                        }
                    }

                    packOverviewCard
                    packOutputCard
                    if !model.isDirectZipMode && model.generateReadmeAns {
                        ansiPreviewCard
                    }
                    setupReadinessCard
                    buildActionSection
                    buildResultBanner
                }
                .padding(20)
                .frame(maxWidth: 820, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Divider()
            buildLogDrawer
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - 1. Your Pack Card

    private var packOverviewCard: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center) {
                    Text("Your Pack")
                        .font(.headline)
                    Spacer()
                    bootModeBadge
                }

                if model.selectedGames.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 10) {
                            Image(systemName: "gamecontroller")
                                .font(.title3)
                                .foregroundStyle(.secondary)
                            Text("Pick one or more games from the list on the left — or jump right in with a 1-click starter pack:")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                if model.isWin3xMode {
                                    ForEach(Win3xStarterPackPreset.allCases) { preset in
                                        Button {
                                            model.applyWin3xStarterPack(preset)
                                        } label: {
                                            Label(preset.rawValue, systemImage: preset.icon)
                                                .font(.caption.weight(.medium))
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.small)
                                    }
                                } else {
                                    ForEach(StarterPackPreset.allCases) { preset in
                                        Button {
                                            model.applyStarterPack(preset)
                                        } label: {
                                            Label(preset.rawValue, systemImage: preset.icon)
                                                .font(.caption.weight(.medium))
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.small)
                                    }
                                }
                            }
                        }
                    }
                    .padding(.vertical, 4)
                } else {
                    selectedGamesList

                    Divider()

                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: model.selection.count == 1 ? "play.circle.fill" : "list.bullet.rectangle.portrait.fill")
                            .foregroundStyle(Color.accentColor)
                            .padding(.top, 1)
                        Text(bootBehaviorSummary)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                HStack(spacing: 12) {
                    if model.isDirectZipMode {
                        specPill(
                            model.isWin3xMode ? "MiSTer eXoWin3x Direct-ZIP" : "MiSTer eXoDOS Direct-ZIP",
                            icon: "sdcard.fill"
                        )
                        specPill("Untouched .zip", icon: "doc.zipper")
                        specPill("No Boot.img Needed", icon: "checkmark.shield")
                        specPill("Cache: \(model.directZipCacheGb) GB", icon: "internaldrive")
                    } else if model.isWin3xMode {
                        specPill("MiSTer z486 / eXoWin3x", icon: "cpu.fill")
                        specPill("Win 3.1 + S3 Accel", icon: "display")
                        specPill("MS-DOS 7.1 FAT32", icon: "internaldrive")
                        if model.win3xStreamVhdMb > 0 {
                            specPill("\(model.win3xStreamVhdMb / 1024) GB Stream VHD", icon: "externaldrive.fill")
                        }
                    } else {
                        specPill(model.targetCore.shortLabel, icon: model.targetCore.icon)
                        specPill(model.dosBase.shortLabel, icon: "internaldrive")
                        specPill(model.audioMode.shortLabel, icon: "speaker.wave.2")
                        specPill("~\(model.saveBufferPercent)% Free Space", icon: "chart.pie")
                    }
                    if !model.isDirectZipMode && model.generateReadmeAns {
                        specPill(model.readmePreviewStyle.shortLabel, icon: model.readmePreviewStyle == .art ? "paintbrush.pointed" : "doc.text")
                        if model.autoGenerateAiAnsiOnBuild && model.canAutoGenerateAiAnsi {
                            specPill("Auto AI Art", icon: "sparkles")
                        }
                    }
                    if model.selectedCDCount > 0 {
                        specPill(
                            "\(model.selectedCDCount) CD \(model.selectedCDCount == 1 ? "Game" : "Games")",
                            icon: "opticaldisc"
                        )
                    }
                }
                .padding(.top, 2)

                if model.isDirectZipMode && !model.selectedGames.isEmpty {
                    directZipCapacitySummary
                }
            }
            .padding(6)
        }
    }

    @ViewBuilder
    private var directZipCapacitySummary: some View {
        VStack(alignment: .leading, spacing: 6) {
            Divider()
            if model.directZipEstimating && model.directZipEstimate == nil {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.mini)
                    Text("Calculating exact .zip archive sizes on disk…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } else if let est = model.directZipEstimate {
                HStack(spacing: 10) {
                    Image(systemName: !est.fitsCopy ? "exclamationmark.triangle.fill" : (est.fitsWithCache ? "sdcard.fill" : "exclamationmark.circle.fill"))
                        .foregroundStyle(!est.fitsCopy ? Color.red : (est.fitsWithCache ? Color.teal : Color.orange))
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text("Selected archives: \(HostTools.formatBytes(est.totalZipBytes))")
                                .font(.caption.weight(.semibold))
                            Text("· + \(est.cacheGb) GB MiSTer cache = \(HostTools.formatBytes(est.recommendedTotalBytes)) recommended SD space")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        HStack(spacing: 8) {
                            if est.alreadyPresentCount > 0 {
                                Text("\(est.alreadyPresentCount) already on destination (\(HostTools.formatBytes(est.bytesToCopy)) new to copy)")
                                    .font(.caption2)
                                    .foregroundStyle(.teal)
                            }
                            if let free = est.destFreeBytes {
                                let label = est.isDirectSdTarget ? "SD card free" : "Destination free"
                                Text("\(label): \(HostTools.formatBytes(free))")
                                    .font(.caption2)
                                    .foregroundStyle(!est.fitsCopy ? .red : (est.fitsWithCache ? .secondary : .orange))
                            }
                        }
                        if est.missingCount > 0 {
                            Text("\(est.missingCount) selected \(est.missingCount == 1 ? "game has" : "games have") no .zip in your collection folder (eXo Lite / not downloaded) and will be skipped.")
                                .font(.caption2)
                                .foregroundStyle(.orange)
                        }
                        if est.oversizedFat32Count > 0 {
                            Text("\(est.oversizedFat32Count) archive(s) exceed 4 GB (ZIP64) — format your MiSTer SD card as exFAT.")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                }
                .padding(8)
                .background(
                    (!est.fitsCopy ? Color.red : Color.teal).opacity(0.08),
                    in: RoundedRectangle(cornerRadius: 8)
                )
            }
        }
    }

    private var bootModeBadge: some View {
        let label: String
        let color: Color
        if model.selection.isEmpty {
            label = "No games picked"
            color = .secondary
        } else if model.isDirectZipMode {
            label = "Direct-ZIP SD · \(model.selection.count) \(model.selection.count == 1 ? "Game" : "Games")"
            color = .teal
        } else if model.isWin3xMode {
            label = "Win 3.1 MyMenu · \(model.selection.count) \(model.selection.count == 1 ? "Game" : "Games")"
            color = .purple
        } else if model.selection.count == 1 && model.singleGameLaunchMode == .direct {
            label = "Direct Boot · Sound Menu Kept"
            color = .accentColor
        } else {
            label = "MyMenu · \(model.selection.count) \(model.selection.count == 1 ? "Game" : "Games")"
            color = .indigo
        }
        return Text(label)
            .font(.caption.weight(.medium))
            .padding(.horizontal, 9)
            .padding(.vertical, 3)
            .background(color.opacity(0.14), in: Capsule())
            .foregroundStyle(color)
    }

    private var bootBehaviorSummary: String {
        if model.isDirectZipMode {
            let confSub = model.isWin3xMode ? "!win3x" : "!dos"
            let coreName = model.isWin3xMode ? "eXoWin3x" : "eXoDOS"
            return "Copies untouched \(coreName) .zip archives and their \(confSub)/<Game>/dosbox.conf configs straight to MiSTer SD layout — zero PC conversion, zero archive modification, ready for \(coreName) core + MiSTer_exo."
        }
        if model.isWin3xMode {
            return "Boots MS-DOS 7.1 (W3XSTART) into MyMenu with unified Windows 3.1 (S3 Vision864 + SB16 + Win32s/WinG/VFW/QT) and per-game _WININI isolation. External CD & floppy images are placed in cd/ and floppy/ beside the VHD."
        }
        if model.selection.count == 1 && model.singleGameLaunchMode == .direct, let game = model.selectedGames.first {
            return "Boots straight into \(game.displayName) and keeps its sound card menu. Any CD or floppy images are placed beside the VHD."
        }
        return "Boots into MyMenu with a README.ANS info page for each highlighted game. Any CD or floppy images are placed beside the VHD."
    }

    private var selectedGamesList: some View {
        let shown = Array(model.selectedGames.prefix(12))
        let overflow = max(0, model.selectedGames.count - shown.count)
        return VStack(alignment: .leading, spacing: 6) {
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 185, maximum: 280), spacing: 6)],
                alignment: .leading,
                spacing: 6
            ) {
                ForEach(shown) { game in
                    HStack(spacing: 6) {
                        Text(game.displayName)
                            .font(.callout)
                            .lineLimit(1)
                            .truncationMode(.tail)
                        Spacer(minLength: 2)
                        Button {
                            model.removeFromSelection(game.title)
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help("Remove \(game.displayName)")
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(Color(nsColor: .separatorColor).opacity(0.6), lineWidth: 1)
                    )
                }
            }
            if overflow > 0 {
                HStack {
                    Text("+\(overflow) more games selected")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Button("View all in sidebar") {
                        model.filterMode = .selected
                    }
                    .buttonStyle(.link)
                    .font(.caption)
                }
            }
        }
    }

    private func specPill(_ title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.caption)
            .foregroundStyle(.secondary)
    }

    // MARK: - 2. Pack Output Card

    private var packOutputCard: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 12) {
                Text("Pack Output")
                    .font(.headline)

                Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 12, verticalSpacing: 10) {
                    GridRow {
                        Text("Output format")
                            .foregroundStyle(.secondary)
                            .frame(width: 110, alignment: .trailing)
                        VStack(alignment: .leading, spacing: 4) {
                            Picker("Output format", selection: Binding(
                                get: { model.outputFormat },
                                set: { model.switchOutputFormat($0) }
                            )) {
                                ForEach(OutputFormat.allCases) { fmt in
                                    Text(fmt.title).tag(fmt)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.segmented)
                            .frame(maxWidth: 340, alignment: .leading)
                            .disabled(model.running)

                            Text(model.isDirectZipMode
                                 ? "Curates untouched .zip archives + dosbox.conf + downloader.ini / MiSTer.ini onto your MiSTer SD card (no Boot.img or PC conversion)."
                                 : "Builds a bootable FAT32/FAT16 .vhd disk image with MyMenu & external CD/floppy folders.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    if !model.isDirectZipMode || !(model.directZipEstimate?.isDirectSdTarget ?? HostTools.isMisterSdRoot(model.output)) {
                        GridRow {
                            Text("Pack name")
                                .foregroundStyle(.secondary)
                                .frame(width: 110, alignment: .trailing)
                            HStack(spacing: 6) {
                                TextField("", text: $model.packName, prompt: Text(model.effectivePackName))
                                    .textFieldStyle(.roundedBorder)
                                if !model.packName.isEmpty {
                                    Button {
                                        model.packName = ""
                                    } label: {
                                        Image(systemName: "xmark.circle.fill")
                                            .foregroundStyle(.secondary)
                                    }
                                    .buttonStyle(.plain)
                                    .help("Use automatic pack name")
                                }
                            }
                        }
                    }

                    if model.isDirectZipMode {
                        GridRow {
                            Text("Target core")
                                .foregroundStyle(.secondary)
                                .frame(width: 110, alignment: .trailing)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(model.isWin3xMode
                                     ? "MiSTer FPGA — eXoWin3x Direct-ZIP Core (z486 + MiSTer_exo)"
                                     : "MiSTer FPGA — eXoDOS Direct-ZIP Core (z486 + MiSTer_exo)")
                                    .font(.callout.weight(.medium))
                                Text("Loads unmodified .zip archives directly from F12 → IDE 0-0 with lazy Ctrl+F4 multi-CD swapping & persistent per-game saves.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }

                        GridRow {
                            Text("Cache budget")
                                .foregroundStyle(.secondary)
                                .frame(width: 110, alignment: .trailing)
                            VStack(alignment: .leading, spacing: 4) {
                                Picker("Cache budget", selection: Binding(
                                    get: { DirectZipCachePreset(rawValue: model.directZipCacheGb) ?? .gb32 },
                                    set: {
                                        model.directZipCacheGb = $0.rawValue
                                        model.save()
                                        model.scheduleDirectZipEstimate()
                                    }
                                )) {
                                    ForEach(DirectZipCachePreset.allCases) { preset in
                                        Text(preset.title).tag(preset)
                                    }
                                }
                                .labelsHidden()
                                .pickerStyle(.menu)
                                .frame(maxWidth: 260, alignment: .leading)
                                .disabled(model.running)

                                Text("LRU budget written to MiSTer.ini for /media/fat/cache/ extracted games & CDs.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }

                        GridRow {
                            Text("SD options")
                                .foregroundStyle(.secondary)
                                .frame(width: 110, alignment: .trailing)
                            VStack(alignment: .leading, spacing: 5) {
                                Toggle("Auto-configure downloader.ini & MiSTer.ini (backs up .bak first; writes snippets when staging)", isOn: $model.directZipConfigureIni)
                                    .toggleStyle(.checkbox)
                                    .disabled(model.running)
                                    .onChange(of: model.directZipConfigureIni) { _, _ in model.save() }

                                Toggle("Skip already-copied .zip files with matching size (fast incremental update)", isOn: $model.directZipSkipExisting)
                                    .toggleStyle(.checkbox)
                                    .disabled(model.running)
                                    .onChange(of: model.directZipSkipExisting) { _, _ in model.save() }

                                Toggle("Remove unselected .zip files in destination folder (mirror selection; preserves base ZIPs)", isOn: $model.directZipPrune)
                                    .toggleStyle(.checkbox)
                                    .disabled(model.running)
                                    .onChange(of: model.directZipPrune) { _, _ in model.save() }
                            }
                        }
                    } else if model.isWin3xMode {
                        GridRow {
                            Text("Target core")
                                .foregroundStyle(.secondary)
                                .frame(width: 110, alignment: .trailing)
                            VStack(alignment: .leading, spacing: 3) {
                                Text("MiSTer FPGA — eXoWin3x / z486 (S3 Vision864 + SB16)")
                                    .font(.callout.weight(.medium))
                                Text("FAT32 MS-DOS 7.1 (W3XSTART patched) with unified C:\\WINDOWS\\, 8.3 C:\\W3X\\<GAME>\\ isolation, and external cd/ mounting via IMGTRY.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }

                        GridRow {
                            Text("VHD sizing")
                                .foregroundStyle(.secondary)
                                .frame(width: 110, alignment: .trailing)
                            VStack(alignment: .leading, spacing: 5) {
                                Picker("VHD sizing", selection: Binding(
                                    get: { Win3xStreamVhdSize(rawValue: model.win3xStreamVhdMb) ?? .auto },
                                    set: {
                                        model.win3xStreamVhdMb = $0.rawValue
                                        model.save()
                                    }
                                )) {
                                    ForEach(Win3xStreamVhdSize.allCases) { sz in
                                        Text(sz.title).tag(sz)
                                    }
                                }
                                .labelsHidden()
                                .pickerStyle(.menu)
                                .frame(maxWidth: 320, alignment: .leading)
                                .disabled(model.running)

                                Toggle("Resume interrupted build (reuse staged games / streaming VHD progress)", isOn: $model.win3xResumeBuild)
                                    .toggleStyle(.checkbox)
                                    .disabled(model.running)
                                    .onChange(of: model.win3xResumeBuild) { _, _ in model.save() }
                            }
                        }
                    } else {
                        GridRow {
                            Text("Target core")
                                .foregroundStyle(.secondary)
                                .frame(width: 110, alignment: .trailing)
                            Picker("Target core", selection: Binding(
                                get: { model.targetCore },
                                set: { model.selectTargetCore($0) }
                            )) {
                                ForEach(TargetCore.allCases) { core in
                                    Text(core.title).tag(core)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                            .frame(maxWidth: 320, alignment: .leading)
                        }

                        GridRow {
                            Text("DOS base")
                                .foregroundStyle(.secondary)
                                .frame(width: 110, alignment: .trailing)
                            VStack(alignment: .leading, spacing: 4) {
                                Picker("DOS base", selection: $model.dosBase) {
                                    ForEach(DosBase.allCases) { base in
                                        Text(base.menuTitle).tag(base)
                                    }
                                }
                                .labelsHidden()
                                .pickerStyle(.menu)
                                .frame(maxWidth: 320, alignment: .leading)

                                Text(model.dosBase.note)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }

                    if !model.isDirectZipMode && model.generateReadmeAns {
                        GridRow {
                            Text("Default preview")
                                .foregroundStyle(.secondary)
                                .frame(width: 110, alignment: .trailing)
                            VStack(alignment: .leading, spacing: 4) {
                                Picker("Default preview", selection: $model.readmePreviewStyle) {
                                    ForEach(ReadmePreviewStyle.allCases) { style in
                                        Text(style.title).tag(style)
                                    }
                                }
                                .labelsHidden()
                                .pickerStyle(.segmented)
                                .frame(maxWidth: 260, alignment: .leading)

                                Text(model.readmePreviewStyle.summary)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)

                                Toggle("Fullscreen 80×25 ANSI Showcase (\(String(format: "%g", model.myMenuOverlayDelaySecs))s auto-hiding game list)", isOn: $model.myMenuFullscreenAnsi)
                                    .toggleStyle(.checkbox)
                                    .disabled(model.running)
                                    .padding(.top, 2)
                                if model.myMenuFullscreenAnsi {
                                    Text("Boots MyMenu directly into full 80×25 ANSI art. Type A–Z or press arrows to pop up the list; hides after \(String(format: "%g", model.myMenuOverlayDelaySecs))s. Enter or click launches the game (F4 toggles classic view).")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }

                        GridRow {
                            Text("AI ANSI art")
                                .foregroundStyle(.secondary)
                                .frame(width: 110, alignment: .trailing)
                            VStack(alignment: .leading, spacing: 5) {
                                Toggle("Auto-generate AI art for all selected games on build", isOn: $model.autoGenerateAiAnsiOnBuild)
                                    .toggleStyle(.checkbox)
                                    .disabled(model.running)

                                if model.autoGenerateAiAnsiOnBuild {
                                    Toggle("Regenerate games that already have AI art", isOn: $model.regenerateExistingAiAnsiOnBuild)
                                        .toggleStyle(.checkbox)
                                        .controlSize(.small)
                                        .foregroundStyle(.secondary)
                                        .disabled(model.running)
                                        .padding(.leading, 18)

                                    if !model.canAutoGenerateAiAnsi {
                                        Text("Configure an AI Artist provider in Settings (⌘,) to enable auto-generation.")
                                            .font(.caption)
                                            .foregroundStyle(.orange)
                                            .fixedSize(horizontal: false, vertical: true)
                                    } else if model.selection.isEmpty {
                                        Text("Uses \(model.aiAnsiProvider.shortTitle) (\(model.aiAnsiLayout.shortLabel)) and replaces each game's in-app preview.")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .fixedSize(horizontal: false, vertical: true)
                                    } else {
                                        let toGen = model.selectedGamesNeedingAiAnsiCount
                                        if toGen == 0 {
                                            Text("All \(model.selection.count) selected games already have AI art cached (will be embedded directly).")
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                                .fixedSize(horizontal: false, vertical: true)
                                        } else {
                                            Text("Will generate AI art for \(toGen) of \(model.selection.count) selected \(model.selection.count == 1 ? "game" : "games") via \(model.aiAnsiProvider.shortTitle) (\(model.aiAnsiLayout.shortLabel)) and replace in-app previews.")
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                                .fixedSize(horizontal: false, vertical: true)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    GridRow {
                        Text(model.isDirectZipMode ? "Export to" : "Save packs to")
                            .foregroundStyle(.secondary)
                            .frame(width: 110, alignment: .trailing)
                        VStack(alignment: .leading, spacing: 5) {
                            pathPickerField(
                                text: $model.output,
                                placeholder: model.isDirectZipMode ? "Choose MiSTer SD card or staging folder…" : "Choose output folder…",
                                field: .output,
                                showReveal: true
                            )
                            if model.isDirectZipMode && !model.detectedMisterSdRoots.isEmpty {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 6) {
                                        Text("Mounted MiSTer SD:")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                        ForEach(model.detectedMisterSdRoots) { sd in
                                            Button {
                                                model.output = sd.path
                                                model.save()
                                                model.scheduleDirectZipEstimate()
                                            } label: {
                                                Label(sd.displayLabel, systemImage: "sdcard.fill")
                                                    .font(.caption2.weight(.medium))
                                            }
                                            .buttonStyle(.bordered)
                                            .controlSize(.mini)
                                            .disabled(model.running)
                                        }
                                    }
                                }
                            }
                            Text(model.isDirectZipMode
                                 ? ((model.directZipEstimate?.isDirectSdTarget ?? HostTools.isMisterSdRoot(model.output))
                                    ? "Direct to MiSTer SD → \(model.expectedPackPreviewPath)"
                                    : "Staging SD overlay → \(model.expectedPackPreviewPath)")
                                 : "Creates \(model.expectedPackPreviewPath) (plus cd/ if needed)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                    }
                }
            }
            .padding(6)
        }
        .onChange(of: model.output) { _, _ in
            model.save()
            model.scheduleDirectZipEstimate()
        }
        .onChange(of: model.dosBase) { _, _ in
            model.save()
            model.refreshEnvironment()
        }
        .onChange(of: model.readmePreviewStyle) { _, _ in model.save() }
        .onChange(of: model.myMenuFullscreenAnsi) { _, _ in model.save() }
        .onChange(of: model.myMenuOverlayDelaySecs) { _, _ in model.save() }
        .onChange(of: model.autoGenerateAiAnsiOnBuild) { _, _ in model.save() }
        .onChange(of: model.regenerateExistingAiAnsiOnBuild) { _, _ in model.save() }
        .onChange(of: model.aiAnsiProvider) { _, _ in model.save() }
        .onChange(of: model.aiAnsiApiKey) { _, _ in model.save() }
        .onChange(of: model.aiAnsiModel) { _, _ in model.save() }
        .onChange(of: model.aiAnsiEndpoint) { _, _ in model.save() }
    }

    // MARK: - 2b. Live MyMenu ANSI Preview Card

    private var activeInlinePreviewStyle: ReadmePreviewStyle {
        if previewTab == .readme2 {
            return model.readmePreviewStyle == .art ? .metadata : .art
        }
        return model.readmePreviewStyle
    }

    private var activeInlinePreviewImage: NSImage? {
        switch previewTab {
        case .boxArt:
            return model.previewBoxArtImage
        case .readme, .readme2:
            return activeInlinePreviewStyle == .art ? model.previewArtImage : model.previewMetadataImage
        }
    }

    private var previewBoxArtCaption: String {
        guard let path = model.previewBoxArtPath else {
            return "Original Box Art"
        }
        let url = URL(fileURLWithPath: path)
        let folder = url.deletingLastPathComponent().lastPathComponent
        return "Original Box Art · \(folder)/\(url.lastPathComponent)"
    }

    private var ansiPreviewCard: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 8) {
                    Label("MyMenu ANSI Preview", systemImage: "tv")
                        .font(.headline)
                    if let title = model.previewedGameTitle {
                        Text("· \(title)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                    Spacer()
                    Picker("Screen", selection: $previewTab) {
                        Text("README.ANS").tag(PreviewTab.readme)
                        Text("README2.ANS").tag(PreviewTab.readme2)
                        Text("Box Art").tag(PreviewTab.boxArt)
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 280)
                    .help("Compare README.ANS, Tab fullscreen README2.ANS, and the original eXoDOS Box Art")
                    .onChange(of: previewTab) { _, tab in
                        if tab == .boxArt {
                            model.ensurePreviewBoxArtLoaded()
                        }
                    }
                    .onChange(of: model.previewBoxArtPath) { _, _ in
                        if previewTab == .boxArt {
                            model.ensurePreviewBoxArtLoaded()
                        }
                    }

                    Button {
                        if model.previewedGameTitle == nil,
                           let candidate = model.selectedGames.first ?? model.games.first(where: { $0.title.hasPrefix("DOOM (1993)") }) ?? model.games.first {
                            model.loadAnsiPreview(for: candidate, openSheet: true)
                        } else {
                            model.showAnsiPreviewSheet = true
                        }
                    } label: {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help("Open full-size preview")
                }

                if model.previewLoading || model.previewAiEnhancing {
                    HStack(spacing: 10) {
                        ProgressView()
                            .controlSize(.small)
                        Text(model.previewAiEnhancing
                             ? "AI Master ANSI Artist is crafting custom 90s art for \(model.previewedGameTitle ?? "game")…"
                             : "Rendering 90s TheDraw ANSI for \(model.previewedGameTitle ?? "game")…")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 180)
                    .background(Color.black.opacity(0.92), in: RoundedRectangle(cornerRadius: 8))
                } else if previewTab == .boxArt && model.previewedGameTitle != nil {
                    VStack(alignment: .leading, spacing: 6) {
                        if let boxImg = model.previewBoxArtImage {
                            Image(nsImage: boxImg)
                                .interpolation(.high)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(maxWidth: .infinity, maxHeight: 320)
                                .padding(10)
                                .background(Color.black, in: RoundedRectangle(cornerRadius: 8))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8)
                                        .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
                                )
                                .onTapGesture {
                                    model.showAnsiPreviewSheet = true
                                }
                        } else {
                            VStack(spacing: 6) {
                                Image(systemName: "photo.on.rectangle.angled")
                                    .font(.title2)
                                    .foregroundStyle(.secondary)
                                Text(model.isWin3xMode ? "No Box Art Found in eXoWin3x" : "No Box Art Found in eXoDOS")
                                    .font(.callout.weight(.medium))
                                Text(model.isWin3xMode
                                     ? "Mount your eXoWin3x drive with Images/Windows 3x/Box - Front/ to view original cover art for this title."
                                     : "Mount your eXoDOS drive with Images/MS-DOS/Box - Front/ to view original cover art for this title.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity, minHeight: 180)
                            .padding()
                            .background(Color.black.opacity(0.92), in: RoundedRectangle(cornerRadius: 8))
                        }

                        HStack(spacing: 8) {
                            Text(previewBoxArtCaption)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Spacer()
                            if let boxPath = model.previewBoxArtPath {
                                Button("Reveal in Finder") {
                                    NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: boxPath)])
                                }
                                .buttonStyle(.borderless)
                                .font(.caption)
                            }
                            Button {
                                model.enhanceCurrentPreviewWithAI()
                            } label: {
                                Label("AI Artist", systemImage: "sparkles")
                                    .font(.caption)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                            .disabled(model.previewAiEnhancing)
                            .help("Generate bespoke 90s ANSI art inspired by this box cover")
                        }
                    }
                } else if let img = activeInlinePreviewImage {
                    VStack(alignment: .leading, spacing: 6) {
                        Image(nsImage: img)
                            .interpolation(.none)
                            .resizable()
                            .aspectRatio(640.0 / 400.0, contentMode: .fit)
                            .padding(8)
                            .frame(maxWidth: .infinity)
                            .background(Color.black, in: RoundedRectangle(cornerRadius: 8))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
                            )
                            .onTapGesture {
                                model.showAnsiPreviewSheet = true
                            }

                        HStack(spacing: 8) {
                            Text(previewTab == .readme2
                                 ? "README2.ANS (Tab · \(activeInlinePreviewStyle.title))"
                                 : "README.ANS (Default · \(activeInlinePreviewStyle.title))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            if model.previewIsAiEnhanced {
                                Text("AI Artist")
                                    .font(.caption2.weight(.semibold))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.purple.opacity(0.18), in: Capsule())
                                    .foregroundStyle(.purple)
                            }
                            Spacer()
                            if model.previewIsAiEnhanced {
                                Button("Reset") {
                                    model.resetCurrentPreviewFromAI()
                                }
                                .buttonStyle(.borderless)
                                .font(.caption)
                            }
                            Button {
                                model.enhanceCurrentPreviewWithAI()
                            } label: {
                                Label("AI Artist", systemImage: "sparkles")
                                    .font(.caption)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                            .disabled(model.previewAiEnhancing)
                            .help("Generate bespoke 90s ANSI art for this game with Gemini or Local LLM (configure in Settings ⌘,)")
                        }
                        if let err = model.previewError {
                            Text(err)
                                .font(.caption2)
                                .foregroundStyle(.orange)
                        }
                    }
                } else if let err = model.previewError {
                    Text(err)
                        .font(.caption)
                        .foregroundStyle(.orange)
                } else {
                    HStack(spacing: 12) {
                        Image(systemName: "eye")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("See the exact CP437 VGA ANSI art that will ship in your VHD.")
                                .font(.callout)
                            Text("Click the eye icon on any game on the left, or pick a game to preview automatically.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Preview Sample") {
                            if let candidate = model.selectedGames.first
                                ?? model.games.first(where: { $0.title.contains("Monkey Island, The (1990)") })
                                ?? model.games.first(where: { $0.title.hasPrefix("DOOM (1993)") })
                                ?? model.games.first {
                                model.loadAnsiPreview(for: candidate, openSheet: false)
                            }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                    .padding(.vertical, 6)
                }
            }
            .padding(6)
        }
    }

    // MARK: - 3. Setup & Readiness Card

    private var setupReadinessCard: some View {
        let allOK = model.allPreflightOK
        let expanded = !allOK || model.showSetupDetails

        return GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: allOK ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(allOK ? Color.green : Color.orange)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(allOK
                             ? (model.isDirectZipMode ? "Ready to export Direct-ZIP SD" : "Ready to build")
                             : "One-time setup needed")
                            .font(.headline)
                        Text(allOK
                             ? (model.isDirectZipMode
                                ? "\(model.isWin3xMode ? "eXoWin3x" : "eXoDOS") folder and exporter are ready (no Boot.img or disk tools required)."
                                : (model.isWin3xMode
                                   ? "eXoWin3x folder, MS-DOS 7.1 W3XSTART base, and disk tools are ready."
                                   : "eXoDOS folder, \(model.dosBase.shortLabel), and disk tools are ready."))
                             : "Finish the highlighted items below before \(model.isDirectZipMode ? "exporting" : "building your pack").")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Setup Wizard…") {
                        model.showWizard = true
                    }
                    .controlSize(.small)
                    if allOK {
                        Button(model.showSetupDetails ? "Hide" : "Configure…") {
                            withAnimation(.easeInOut(duration: 0.15)) {
                                model.showSetupDetails.toggle()
                            }
                        }
                        .buttonStyle(.borderless)
                        .font(.callout)
                    }
                }

                if expanded {
                    Divider()

                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(model.preflight) { item in
                            if !item.ok || model.showSetupDetails || item.id != "converter" {
                                preflightRow(item)
                            }
                        }
                    }
                }
            }
            .padding(6)
        }
    }

    @ViewBuilder
    private func preflightRow(_ item: PreflightItem) -> some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: item.ok ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .foregroundStyle(item.ok ? Color.green : Color.orange)
                .font(.body)

            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.callout.weight(.medium))
                Text(item.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let tech = item.technicalDetail, !tech.isEmpty, model.showSetupDetails || !item.ok {
                    Text(tech)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }

            Spacer(minLength: 8)

            switch item.id {
            case "collection":
                Button(item.ok ? "Change…" : "Choose Folder…") {
                    choosePath(for: .collection)
                }
                .controlSize(.small)
            case "win3xCollection":
                Button(item.ok ? "Change…" : "Choose Folder…") {
                    choosePath(for: .win3xCollection)
                }
                .controlSize(.small)
            case "dos":
                if model.isWin3xMode || model.dosBase != .freedos || !item.ok {
                    Button(item.ok ? "Change…" : ((!model.isWin3xMode && model.dosBase == .msdos622) ? "Choose Disks…" : "Choose Boot Disk…")) {
                        choosePath(for: .dosassets)
                    }
                    .controlSize(.small)
                }
            case "tools":
                if !item.ok {
                    Button(model.isInstallingTools ? "Setting Up…" : "Set Up Tools…") {
                        confirmSetupSheet = true
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .disabled(model.running)
                }
            case "converter":
                if !item.ok {
                    Button("Open Settings…") {
                        openSettings()
                    }
                    .controlSize(.small)
                }
            default:
                EmptyView()
            }
        }
        .padding(.vertical, 2)
    }

    // MARK: - 4. Build Action & Result

    private var buildActionSection: some View {
        HStack(spacing: 12) {
            Button {
                model.build()
            } label: {
                Label(
                    buildButtonTitle,
                    systemImage: model.running ? "hourglass" : (model.isDirectZipMode ? "sdcard.fill" : "hammer.fill")
                )
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
            .disabled(!model.canBuild)

            if model.running {
                Button("Cancel", role: .destructive) {
                    model.stop()
                }
                .controlSize(.large)

                ProgressView()
                    .controlSize(.small)

                if case .running(let phase) = model.buildOutcome {
                    Text(phase)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            } else if model.selection.isEmpty && !model.allPreflightOK {
                Text("Pick games on the left and finish setup above to build.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else if model.selection.isEmpty {
                Text("Select at least one game on the left to build.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else if !model.allPreflightOK {
                Text("Complete the setup step above to enable building.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
    }

    private var buildButtonTitle: String {
        if model.running {
            if model.isInstallingTools { return "Setting Up Tools…" }
            return model.isDirectZipMode ? "Exporting Direct-ZIP SD…" : "Building Pack…"
        }
        if model.selection.isEmpty {
            return model.isDirectZipMode ? "Export Direct-ZIP SD" : "Build Pack"
        }
        let n = model.selection.count
        if model.isDirectZipMode {
            return n == 1 ? "Export Direct-ZIP SD (1 Game)" : "Export Direct-ZIP SD (\(n) Games)"
        }
        return n == 1 ? "Build Pack (1 Game)" : "Build Pack (\(n) Games)"
    }

    @ViewBuilder
    private var buildResultBanner: some View {
        switch model.buildOutcome {
        case .idle, .running:
            EmptyView()
        case .succeeded(let packDir, let vhdPath):
            let revealTarget = vhdPath ?? packDir
            let isDirectSd = model.isDirectZipMode && HostTools.isMisterSdRoot(packDir)
            let bannerTitle: String = {
                if model.isDirectZipMode {
                    return isDirectSd
                        ? "MiSTer Direct-ZIP SD card ready!"
                        : "MiSTer Direct-ZIP SD overlay ready!"
                }
                return model.isWin3xMode
                    ? "Pack ready for MiSTer eXoWin3x / z486!"
                    : "Pack ready for \(model.targetCore.shortLabel)!"
            }()
            let bannerMsg: String = {
                if model.isDirectZipMode {
                    let core = model.isWin3xMode ? "eXoWin3x" : "eXoDOS"
                    if isDirectSd {
                        return "Eject SD, run Scripts → downloader once on MiSTer to install cores & MiSTer_exo, then launch \(core) → F12 → IDE 0-0 and pick any .zip! (\(HostTools.displayPath(packDir)))"
                    }
                    return "Copy the exported games/ folder onto your MiSTer SD root (or click Copy to SD), apply the included downloader.ini & MiSTer.ini snippets, then run Scripts → downloader once on MiSTer. (\(HostTools.displayPath(packDir)))"
                }
                return model.isWin3xMode
                    ? "Copy the .vhd file and any cd/ or floppy/ folder to /media/fat/games/Z486/ on your MiSTer SD card. (\(HostTools.displayPath(packDir)))"
                    : "\(model.targetCore.installDestinationHint) (\(HostTools.displayPath(packDir)))"
            }()
            VStack(alignment: .leading, spacing: 8) {
                InlineBanner(
                    icon: "checkmark.seal.fill",
                    tint: .green,
                    title: bannerTitle,
                    message: bannerMsg
                ) {
                    HStack(spacing: 8) {
                        if !isDirectSd {
                            Button {
                                pickMisterCopyDestination(packDir: packDir)
                            } label: {
                                Label(model.isCopyingToMister ? "Copying…" : "Copy to SD / Device…", systemImage: "sdcard.fill")
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(model.isCopyingToMister)
                        }

                        Button("Reveal in Finder") {
                            HostTools.revealInFinder(revealTarget)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                }

                if !isDirectSd {
                    let quickDests: [String] = model.isDirectZipMode
                        ? model.detectedMisterSdRoots.map(\.path)
                        : model.detectedMisterDestinations
                    if !quickDests.isEmpty {
                        HStack(spacing: 8) {
                            Text("Detected MiSTer SD / share:")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            ForEach(quickDests, id: \.self) { dest in
                                Button {
                                    model.copyPackToMister(packDir: packDir, destinationFolder: dest)
                                } label: {
                                    Label("Copy to \(HostTools.displayPath(dest))", systemImage: "arrow.right.doc.on.clipboard")
                                        .font(.caption)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.mini)
                                .disabled(model.isCopyingToMister)
                            }
                        }
                    }
                }

                if let status = model.misterCopyStatus {
                    Text(status)
                        .font(.caption)
                        .foregroundStyle(status.hasPrefix("Copy failed") ? .orange : .green)
                }
            }
        case .failed(let summary):
            InlineBanner(
                icon: "xmark.octagon.fill",
                tint: .red,
                title: "Build did not finish",
                message: summary
            ) {
                HStack(spacing: 8) {
                    if !model.logExpanded {
                        Button("Show Log") {
                            model.logExpanded = true
                        }
                        .controlSize(.small)
                    }
                    Button("Copy Log") {
                        model.copyLogToClipboard()
                    }
                    .controlSize(.small)
                }
            }
        case .cancelled:
            InlineBanner(
                icon: "stop.circle.fill",
                tint: .orange,
                title: "Build cancelled",
                message: "You can start a new build whenever you're ready."
            ) {
                EmptyView()
            }
        }
    }

    // MARK: - 5. Collapsible Read-Only Build Log Drawer

    private var buildLogDrawer: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        model.logExpanded.toggle()
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: model.logExpanded ? "chevron.down" : "chevron.right")
                            .font(.caption.weight(.semibold))
                            .frame(width: 12)
                        Text("Build Log")
                            .font(.callout.weight(.medium))
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if model.running {
                    Circle()
                        .fill(Color.accentColor)
                        .frame(width: 7, height: 7)
                } else if case .failed = model.buildOutcome {
                    Circle()
                        .fill(Color.red)
                        .frame(width: 7, height: 7)
                } else if case .succeeded = model.buildOutcome {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 7, height: 7)
                }

                Spacer()

                if !model.log.isEmpty {
                    Button {
                        model.openLogFile()
                    } label: {
                        Label("Open Log", systemImage: "doc.text.magnifyingglass")
                    }
                    .buttonStyle(.borderless)
                    .font(.caption)
                    .help("Open full build log in TextEdit / Console")

                    Button {
                        model.copyLogToClipboard()
                    } label: {
                        Label("Copy", systemImage: "doc.on.doc")
                    }
                    .buttonStyle(.borderless)
                    .font(.caption)

                    Button {
                        model.clearLog()
                    } label: {
                        Label("Clear", systemImage: "trash")
                    }
                    .buttonStyle(.borderless)
                    .font(.caption)
                    .disabled(model.running)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(.bar)

            if model.logExpanded {
                Divider()
                ReadOnlyLogView(text: model.log)
                    .frame(height: 210)
            }
        }
    }

    // MARK: - Path Picker Helpers

    private func pathPickerField(
        text: Binding<String>,
        placeholder: String,
        field: PathField,
        showReveal: Bool
    ) -> some View {
        HStack(spacing: 6) {
            TextField("", text: text, prompt: Text(placeholder))
                .textFieldStyle(.roundedBorder)
                .labelsHidden()
                .onDrop(of: [.fileURL], isTargeted: nil) { providers in
                    handleFileDrop(providers: providers, field: field)
                }

            Button("Choose…") {
                choosePath(for: field)
            }

            if showReveal {
                Button {
                    HostTools.revealInFinder(text.wrappedValue)
                } label: {
                    Image(systemName: "arrow.up.forward.app")
                }
                .help("Reveal in Finder")
                .disabled(text.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }

    private func handleFileDrop(providers: [NSItemProvider], field: PathField) -> Bool {
        guard let provider = providers.first else { return false }
        provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
            guard let data = item as? Data,
                  let url = URL(dataRepresentation: data, relativeTo: nil)
            else { return }
            Task { @MainActor in
                model.applyPickedURL(url, for: field)
            }
        }
        return true
    }

    private func pickMisterCopyDestination(packDir: String) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.prompt = "Copy Pack Here"
        panel.message = "Select your target SD card, USB drive, or network share (e.g., MiSTer games/AO486, PicoMEM, PicoIDE, or ZuluIDE)."
        if let first = model.detectedMisterDestinations.first {
            panel.directoryURL = URL(fileURLWithPath: first)
        }
        if panel.runModal() == .OK, let url = panel.url {
            model.copyPackToMister(packDir: packDir, destinationFolder: url.path)
        }
    }

    private func choosePath(for field: PathField) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = (field == .output)

        switch field {
        case .collection:
            panel.canChooseDirectories = true
            panel.canChooseFiles = false
            panel.prompt = "Choose eXoDOS Folder"
            panel.message = "Select your main eXoDOS folder (containing eXo/eXoDOS)."
            if !model.collection.isEmpty {
                panel.directoryURL = URL(fileURLWithPath: model.collection)
            }
        case .win3xCollection:
            panel.canChooseDirectories = true
            panel.canChooseFiles = false
            panel.prompt = "Choose eXoWin3x Folder"
            panel.message = "Select your main eXoWin3x folder (containing eXo/eXoWin3x)."
            if !model.win3xCollection.isEmpty {
                panel.directoryURL = URL(fileURLWithPath: model.win3xCollection)
            }
        case .dosassets:
            panel.canChooseDirectories = true
            panel.canChooseFiles = (model.isWin3xMode || model.dosBase != .freedos)
            panel.allowsMultipleSelection = (!model.isWin3xMode && model.dosBase == .msdos622)
            panel.allowedContentTypes = [
                UTType(filenameExtension: "img") ?? .data,
                UTType(filenameExtension: "ima") ?? .data,
                UTType(filenameExtension: "zip") ?? .zip,
                .folder,
            ]
            if model.isWin3xMode {
                panel.prompt = "Choose Boot Media"
                panel.message = "Select your Windows 95 OSR2 Boot.img, exowin3x_base.zip, or dos71_base folder."
            } else {
                switch model.dosBase {
                case .msdos71:
                    panel.prompt = "Choose Boot Disk"
                    panel.message = "Select your Windows 95 OSR2 Boot.img file, or a folder containing it."
                case .msdos622:
                    panel.prompt = "Choose MS-DOS 6.22 Disks"
                    panel.message = "Select your MS-DOS 6.22 Disk1–Disk3 .img/.ima files (or a folder containing them)."
                case .freedos:
                    panel.prompt = "Choose FreeDOS Folder"
                    panel.message = "Select a dosassets folder containing freedos/KERNEL.SYS."
                }
            }
            if !model.dosassets.isEmpty {
                panel.directoryURL = URL(fileURLWithPath: model.dosassets)
            }
        case .output:
            panel.canChooseDirectories = true
            panel.canChooseFiles = false
            panel.prompt = "Choose Output Folder"
            panel.message = "Select where finished DOS packs will be saved."
            if !model.output.isEmpty {
                panel.directoryURL = URL(fileURLWithPath: model.output)
            }
        case .converter:
            panel.canChooseDirectories = true
            panel.canChooseFiles = false
            panel.prompt = "Choose Converter"
            panel.message = "Select an ExoDOSConverter folder containing packcli/__main__.py."
            if !model.converter.isEmpty {
                panel.directoryURL = URL(fileURLWithPath: model.converter)
            }
        }

        if panel.runModal() == .OK, !panel.urls.isEmpty {
            model.applyPickedURLs(panel.urls, for: field)
        }
    }
}

// MARK: - Supporting Views

private struct GameRow: View {
    let game: Game
    let isSelected: Bool
    let isPreviewed: Bool
    var showRankBadge: Bool = false
    let onToggle: () -> Void
    let onPreview: () -> Void
    @State private var isHovering = false

    var body: some View {
        HStack(spacing: 4) {
            Button(action: onToggle) {
                HStack(spacing: 8) {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                        .imageScale(.medium)

                    if showRankBadge, let rank = game.communityRank {
                        Text("#\(rank)")
                            .font(.caption2.monospacedDigit().weight(.semibold))
                            .foregroundStyle(.secondary)
                            .frame(minWidth: 26, alignment: .trailing)
                    }

                    Text(game.displayName)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .foregroundStyle(.primary)

                    Spacer(minLength: 4)

                    if game.hasCD {
                        Image(systemName: "opticaldisc")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    if let year = game.year {
                        Text(year)
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .layoutPriority(1)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isHovering || isPreviewed {
                Button(action: onPreview) {
                    Image(systemName: isPreviewed ? "eye.fill" : "eye")
                        .font(.caption)
                        .foregroundStyle(isPreviewed ? Color.accentColor : .secondary)
                }
                .buttonStyle(.plain)
                .help("Preview MyMenu ANSI art for \(game.displayName)")
            }
        }
        .padding(.vertical, 3)
        .padding(.horizontal, 4)
        .background(
            isSelected ? Color.accentColor.opacity(0.12) : Color.clear,
            in: RoundedRectangle(cornerRadius: 5)
        )
        .onHover { hovering in
            isHovering = hovering
        }
        .help(rowHelpText)
    }

    private var rowHelpText: String {
        var parts = [game.title]
        if !game.genres.isEmpty {
            parts.append(game.genres.joined(separator: ", "))
        }
        if game.hasCD {
            parts.append("CD-ROM")
        }
        if !game.dosname.isEmpty {
            parts.append("DOS: \(game.dosname)")
        }
        return parts.joined(separator: " · ")
    }
}

private struct GenreFilterPopover: View {
    @ObservedObject var model: PackModel
    @State private var search = ""

    private var filteredGenres: [FacetCount] {
        let needle = search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if needle.isEmpty { return model.availableGenres }
        return model.availableGenres.filter { $0.name.lowercased().contains(needle) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Genres")
                    .font(.headline)
                Spacer()
                if !model.selectedGenres.isEmpty {
                    Button("Clear") {
                        model.selectedGenres.removeAll()
                    }
                    .buttonStyle(.borderless)
                    .font(.caption)
                }
            }

            TextField("Filter genres…", text: $search)
                .textFieldStyle(.roundedBorder)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(filteredGenres) { genre in
                        let checked = model.selectedGenres.contains(genre.name)
                        Button {
                            model.toggleGenre(genre.name)
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: checked ? "checkmark.square.fill" : "square")
                                    .foregroundStyle(checked ? Color.accentColor : .secondary)
                                Text(genre.name)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                                Spacer(minLength: 4)
                                Text(genre.count.formatted())
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 4)
                            .padding(.horizontal, 6)
                            .background(
                                checked ? Color.accentColor.opacity(0.10) : Color.clear,
                                in: RoundedRectangle(cornerRadius: 5)
                            )
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(12)
        .frame(width: 280, height: 360)
    }
}

private struct YearFilterPopover: View {
    @ObservedObject var model: PackModel

    private let presets: [(label: String, start: Int, end: Int)] = [
        ("1980s", 1980, 1989),
        ("90–94", 1990, 1994),
        ("95–99", 1995, 1999),
        ("2000+", 2000, 2099),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Release Years")
                    .font(.headline)
                Spacer()
                if !model.selectedYears.isEmpty {
                    Button("Clear") {
                        model.selectedYears.removeAll()
                    }
                    .buttonStyle(.borderless)
                    .font(.caption)
                }
            }

            HStack(spacing: 5) {
                ForEach(presets, id: \.label) { preset in
                    let active = model.isYearRangeFullySelected(preset.start, preset.end)
                    Button(preset.label) {
                        model.toggleYearRange(preset.start, preset.end)
                    }
                    .buttonStyle(.plain)
                    .font(.caption.weight(active ? .semibold : .regular))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(
                        active ? Color.accentColor.opacity(0.18) : Color(nsColor: .controlBackgroundColor),
                        in: RoundedRectangle(cornerRadius: 5)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 5)
                            .strokeBorder(
                                active ? Color.accentColor.opacity(0.6) : Color(nsColor: .separatorColor),
                                lineWidth: 1
                            )
                    )
                    .foregroundStyle(active ? Color.accentColor : Color.primary)
                }
            }

            Divider()

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(model.availableYears) { item in
                        let checked = model.selectedYears.contains(item.name)
                        Button {
                            model.toggleYear(item.name)
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: checked ? "checkmark.square.fill" : "square")
                                    .foregroundStyle(checked ? Color.accentColor : .secondary)
                                Text(item.name)
                                    .font(.body.monospacedDigit())
                                Spacer(minLength: 4)
                                Text("\(item.count.formatted()) games")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 4)
                            .padding(.horizontal, 6)
                            .background(
                                checked ? Color.accentColor.opacity(0.10) : Color.clear,
                                in: RoundedRectangle(cornerRadius: 5)
                            )
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(12)
        .frame(width: 260, height: 360)
    }
}

private struct ReadOnlyLogView: NSViewRepresentable {
    let text: String

    final class Coordinator {
        var lastRenderedLength = 0
        var lastPrefixSample = ""
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = true
        scrollView.backgroundColor = .textBackgroundColor

        let textView = NSTextView()
        textView.isEditable = false
        textView.isSelectable = true
        textView.isRichText = false
        textView.usesFindBar = true
        textView.isIncrementalSearchingEnabled = true
        textView.drawsBackground = true
        textView.backgroundColor = .textBackgroundColor
        textView.textColor = .labelColor
        textView.font = NSFont.monospacedSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .regular)
        textView.textContainerInset = NSSize(width: 8, height: 8)
        textView.isHorizontallyResizable = true
        textView.isVerticallyResizable = true
        textView.autoresizingMask = [.width]
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.textContainer?.widthTracksTextView = false
        textView.textContainer?.containerSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)

        scrollView.documentView = textView
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? NSTextView else { return }
        let coord = context.coordinator

        let displayText = text.isEmpty
            ? "Build details will appear here when you build a pack."
            : text
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .regular),
            .foregroundColor: text.isEmpty ? NSColor.secondaryLabelColor : NSColor.labelColor,
        ]

        // Preserve scroll position if user scrolled up to read earlier lines.
        let clipView = scrollView.contentView
        let docHeight = textView.bounds.height
        let visibleBottom = clipView.bounds.origin.y + clipView.bounds.height
        let wasNearBottom = (docHeight - visibleBottom) <= 48 || coord.lastRenderedLength == 0

        let prefixSample = String(displayText.prefix(64))
        let isPureAppend = !text.isEmpty
            && coord.lastRenderedLength > 0
            && displayText.count > coord.lastRenderedLength
            && prefixSample == coord.lastPrefixSample

        if isPureAppend {
            let startIdx = displayText.index(displayText.startIndex, offsetBy: coord.lastRenderedLength)
            let delta = String(displayText[startIdx...])
            textView.textStorage?.append(NSAttributedString(string: delta, attributes: attrs))
            coord.lastRenderedLength = displayText.count
        } else if displayText.count != coord.lastRenderedLength || prefixSample != coord.lastPrefixSample {
            textView.textStorage?.setAttributedString(NSAttributedString(string: displayText, attributes: attrs))
            coord.lastRenderedLength = text.isEmpty ? 0 : displayText.count
            coord.lastPrefixSample = text.isEmpty ? "" : prefixSample
        }

        if wasNearBottom && !text.isEmpty {
            textView.scrollToEndOfDocument(nil)
        }
    }
}

private struct InlineBanner<Actions: View>: View {
    let icon: String
    let tint: Color
    let title: String
    let message: String
    @ViewBuilder let actions: () -> Actions

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(tint)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.callout.weight(.semibold))
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)
            actions()
        }
        .padding(12)
        .background(tint.opacity(0.10), in: RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(tint.opacity(0.30), lineWidth: 1)
        )
    }
}

private struct ToolSetupSheet: View {
    @ObservedObject var model: PackModel
    @Binding var isPresented: Bool
    @State private var showDetails = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "wrench.and.screwdriver.fill")
                    .font(.title2)
                    .foregroundStyle(Color.accentColor)
                Text("One-Time Disk Tool Setup")
                    .font(.title3.weight(.semibold))
            }

            Text("To build bootable MS-DOS 7.1 hard disk images for MiSTer FPGA and retro PCs (PicoGUS, PicoMEM, PicoIDE, ZuluIDE), eXoDOS Toolkit needs to download free open-source disk tools (about 250 MB).")
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)

            Text("macOS will ask for your administrator password once to create /opt/homebrew if it does not already exist.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            DisclosureGroup("What gets installed?", isExpanded: $showDetails) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("• Python 3.12 runtime in ~/.exodos-toolkit")
                    Text("• Homebrew (if needed) in /opt/homebrew")
                    Text("• qemu, mtools, and cabextract for building DOS 7.1 VHD images")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.top, 4)
            }

            Divider()

            HStack {
                Spacer()
                Button("Not Now") {
                    isPresented = false
                }
                .keyboardShortcut(.cancelAction)

                Button("Install Tools") {
                    isPresented = false
                    model.installTools()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 440)
    }
}

// MARK: - Native macOS Settings Window (⌘,)

struct SettingsView: View {
    @ObservedObject var model: PackModel

    var body: some View {
        Form {
            targetDefaultsSection
            AiArtistSettingsSection(model: model)
            locationsSection
            advancedSection
        }
        .formStyle(.grouped)
        .frame(width: 610, height: 680)
        .onAppear {
            if model.aiAnsiProvider != .off {
                model.refreshAiModels(userTriggered: false)
            }
        }
        .onDisappear { model.save() }
    }

    private var targetDefaultsSection: some View {
        Section("Target & Pack Defaults") {
            Picker("Target core", selection: Binding(
                get: { model.targetCore },
                set: { model.selectTargetCore($0) }
            )) {
                ForEach(TargetCore.allCases) { core in
                    Text(core.title).tag(core)
                }
            }
            Picker("DOS base", selection: $model.dosBase) {
                ForEach(DosBase.allCases) { base in
                    Text(base.menuTitle).tag(base)
                }
            }
            .onChange(of: model.dosBase) { _, _ in
                model.save()
                model.refreshEnvironment()
            }
            Picker("Default audio", selection: $model.audioMode) {
                ForEach(AudioMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .onChange(of: model.audioMode) { _, _ in model.save() }
            Picker("Single-game boot", selection: $model.singleGameLaunchMode) {
                ForEach(SingleGameLaunchMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .onChange(of: model.singleGameLaunchMode) { _, _ in model.save() }
            Stepper("Free space buffer: \(model.saveBufferPercent)%", value: $model.saveBufferPercent, in: 5...30, step: 5)
                .onChange(of: model.saveBufferPercent) { _, _ in model.save() }
            Toggle("Include QEMM386 memory profile", isOn: $model.includeQemm)
                .disabled(!model.targetCore.supports386MemoryManagers)
                .onChange(of: model.includeQemm) { _, _ in model.save() }
            Toggle("Generate MyMenu README.ANS info pages", isOn: $model.generateReadmeAns)
                .onChange(of: model.generateReadmeAns) { _, _ in model.save() }
            if model.generateReadmeAns {
                Picker("Default preview", selection: $model.readmePreviewStyle) {
                    ForEach(ReadmePreviewStyle.allCases) { style in
                        Text(style.title).tag(style)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: model.readmePreviewStyle) { _, _ in model.save() }
        .onChange(of: model.myMenuFullscreenAnsi) { _, _ in model.save() }
        .onChange(of: model.myMenuOverlayDelaySecs) { _, _ in model.save() }

                Toggle("Auto-generate AI ANSI art for all selected games on build", isOn: $model.autoGenerateAiAnsiOnBuild)
                    .onChange(of: model.autoGenerateAiAnsiOnBuild) { _, _ in model.save() }
                if model.autoGenerateAiAnsiOnBuild {
                    Toggle("Regenerate games that already have AI art", isOn: $model.regenerateExistingAiAnsiOnBuild)
                        .onChange(of: model.regenerateExistingAiAnsiOnBuild) { _, _ in model.save() }
                }
            }
        }
    }

    private var locationsSection: some View {
        Section("Locations") {
            settingsPathRow("eXoDOS folder", text: $model.collection, field: .collection)
                .onChange(of: model.collection) { _, _ in model.save() }
            settingsPathRow("eXoWin3x folder", text: $model.win3xCollection, field: .win3xCollection)
                .onChange(of: model.win3xCollection) { _, _ in
                    model.save()
                    model.refreshEnvironment()
                }
            settingsPathRow("DOS boot media", text: $model.dosassets, field: .dosassets)
                .onChange(of: model.dosassets) { _, _ in model.save() }
            settingsPathRow("Save packs to", text: $model.output, field: .output)
                .onChange(of: model.output) { _, _ in model.save() }
        }
    }

    private var advancedSection: some View {
        Section("Advanced (Developer)") {
            settingsPathRow("ExoDOSConverter", text: $model.converter, field: .converter)
                .onChange(of: model.converter) { _, _ in
                    model.save()
                    model.reloadCatalog()
                }
            HStack {
                Button("Reload Game Catalog") {
                    model.reloadCatalog()
                }
                Button("Refresh Tool Checks") {
                    model.refreshEnvironment()
                }
                Spacer()
                Button("Re-run Tool Setup") {
                    model.installTools()
                }
                .disabled(model.running)
            }
        }
    }

    private func settingsPathRow(_ title: String, text: Binding<String>, field: PathField) -> some View {
        LabeledContent(title) {
            HStack(spacing: 6) {
                TextField("", text: text)
                    .textFieldStyle(.roundedBorder)
                    .labelsHidden()
                Button("Choose…") {
                    let panel = NSOpenPanel()
                    panel.allowsMultipleSelection = false
                    panel.canChooseDirectories = true
                    panel.canChooseFiles = (field == .dosassets)
                    if field == .dosassets {
                        panel.allowedContentTypes = [
                            UTType(filenameExtension: "img") ?? .data,
                            UTType(filenameExtension: "ima") ?? .data,
                            UTType(filenameExtension: "zip") ?? .zip,
                            .folder,
                        ]
                    }
                    if panel.runModal() == .OK, let url = panel.url {
                        model.applyPickedURL(url, for: field)
                    }
                }
            }
        }
    }
}

private struct AiArtistSettingsSection: View {
    @ObservedObject var model: PackModel
    @State private var isCustomModel = false

    private static let customTag = "__custom_model__"

    private var modelPickerSelection: Binding<String> {
        Binding(
            get: {
                if isCustomModel { return Self.customTag }
                let options = model.effectiveAiModelOptions
                let current = model.aiAnsiModel.trimmingCharacters(in: .whitespacesAndNewlines)
                if current.isEmpty {
                    return options.first?.id ?? Self.customTag
                }
                if options.contains(where: { $0.id == current }) {
                    return current
                }
                return Self.customTag
            },
            set: { newValue in
                if newValue == Self.customTag {
                    isCustomModel = true
                } else {
                    isCustomModel = false
                    model.aiAnsiModel = newValue
                    model.save()
                }
            }
        )
    }

    var body: some View {
        Section("AI ANSI Artist (Optional)") {
            Picker("Provider", selection: Binding(
                get: { model.aiAnsiProvider },
                set: {
                    isCustomModel = false
                    model.selectAiProvider($0)
                }
            )) {
                ForEach(AiAnsiProvider.allCases) { p in
                    Text(p.title).tag(p)
                }
            }

            if model.aiAnsiProvider == .antigravityCLI {
                Text("Uses your signed-in Antigravity CLI (~/.local/bin/agy) and subscription + Nano Banana to re-illustrate each game's real eXoDOS box art into DOS VGA ANSI — no API key or Cloud Billing required.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else if model.aiAnsiProvider == .gemini {
                LabeledContent("Gemini API Key") {
                    HStack(spacing: 6) {
                        SecureField("Paste AIza… key from Google AI Studio", text: $model.aiAnsiApiKey)
                            .textFieldStyle(.roundedBorder)
                            .labelsHidden()
                            .onChange(of: model.aiAnsiApiKey) { _, newValue in
                                model.save()
                                let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
                                if trimmed.count >= 25 {
                                    model.refreshAiModels(userTriggered: false)
                                }
                            }
                        Button {
                            if let url = URL(string: "https://aistudio.google.com/apikey") {
                                NSWorkspace.shared.open(url)
                            }
                        } label: {
                            Label("Get Key", systemImage: "arrow.up.right.square")
                        }
                        .controlSize(.small)
                        .help("Open Google AI Studio to create or copy your Gemini API key")
                    }
                }
                Toggle("Only show models free with my key", isOn: Binding(
                    get: { model.aiGeminiFreeTierOnly },
                    set: {
                        isCustomModel = false
                        model.setGeminiFreeTierOnly($0)
                    }
                ))
                .toggleStyle(.checkbox)
                .help("Live-tests your API key and hides paid-only Gemini models that return free-tier quota errors.")
            } else if model.aiAnsiProvider == .localOpenAI {
                LabeledContent("Server Endpoint") {
                    VStack(alignment: .leading, spacing: 6) {
                        TextField("http://127.0.0.1:1337/v1", text: $model.aiAnsiEndpoint)
                            .textFieldStyle(.roundedBorder)
                            .labelsHidden()
                            .onChange(of: model.aiAnsiEndpoint) { _, _ in model.save() }
                        HStack(spacing: 6) {
                            endpointPresetButton("Osaurus (:1337)", url: "http://127.0.0.1:1337/v1")
                            endpointPresetButton("Ollama (:11434)", url: "http://127.0.0.1:11434/v1")
                            endpointPresetButton("LM Studio (:1234)", url: "http://127.0.0.1:1234/v1")
                        }
                    }
                }
                SecureField("API Key (optional for local)", text: $model.aiAnsiApiKey)
                    .textFieldStyle(.roundedBorder)
                    .onChange(of: model.aiAnsiApiKey) { _, _ in model.save() }
            }

            if model.aiAnsiProvider != .off {
                LabeledContent("Model") {
                    HStack(spacing: 6) {
                        Picker("Model", selection: modelPickerSelection) {
                            ForEach(model.effectiveAiModelOptions) { option in
                                Text(option.label).tag(option.id)
                            }
                            Divider()
                            Text("Custom Model ID…").tag(Self.customTag)
                        }
                        .labelsHidden()

                        Button {
                            model.refreshAiModels(userTriggered: true, forceFreeTierProbe: model.aiGeminiFreeTierOnly)
                        } label: {
                            if model.aiModelsLoading {
                                ProgressView()
                                    .controlSize(.small)
                                    .frame(width: 14, height: 14)
                            } else {
                                Image(systemName: "arrow.clockwise")
                            }
                        }
                        .controlSize(.small)
                        .disabled(model.aiModelsLoading)
                        .help("Fetch available models from \(model.aiAnsiProvider.title)")
                    }
                }

                if modelPickerSelection.wrappedValue == Self.customTag {
                    TextField("Custom Model ID", text: $model.aiAnsiModel)
                        .textFieldStyle(.roundedBorder)
                        .onChange(of: model.aiAnsiModel) { _, _ in model.save() }
                }

                Picker("AI Art Layout", selection: $model.aiAnsiLayout) {
                    ForEach(AiAnsiLayout.allCases) { layout in
                        Text(layout.title).tag(layout)
                    }
                }
                .onChange(of: model.aiAnsiLayout) { _, _ in model.save() }

                Picker("AI Title Style", selection: $model.aiAnsiTitleStyle) {
                    ForEach(AiAnsiTitleStyle.allCases) { style in
                        Text(style.title).tag(style)
                    }
                }
                .onChange(of: model.aiAnsiTitleStyle) { _, _ in model.save() }

                HStack {
                    Button("Use Best Quality Defaults (80×25 · TheDraw · Neon High)") {
                        model.restoreBestAiDefaults()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    Spacer()
                }

                if let status = model.aiModelsStatus, !status.isEmpty {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Image(systemName: model.aiModelsStatusIsError
                            ? "exclamationmark.triangle.fill"
                            : (status.hasPrefix("Connected") ? "checkmark.circle.fill" : "info.circle"))
                            .foregroundStyle(model.aiModelsStatusIsError
                                ? .orange
                                : (status.hasPrefix("Connected") ? .green : .secondary))
                        Text(status)
                            .font(.caption)
                            .foregroundStyle(model.aiModelsStatusIsError ? .orange : .secondary)
                    }
                }

                Text("Automatically sends the game's eXoDOS box art as visual inspiration. Models marked 🎨 generate bespoke retro VGA illustrations mastered into DOS-safe CP437 ANSI + 90s TheDraw fonts (requires AI Studio billing). All AI screens cache locally for VHD builds.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func endpointPresetButton(_ title: String, url: String) -> some View {
        Button(title) {
            model.aiAnsiEndpoint = url
            model.save()
            model.refreshAiModels(userTriggered: true)
        }
        .buttonStyle(.bordered)
        .controlSize(.mini)
    }
}
