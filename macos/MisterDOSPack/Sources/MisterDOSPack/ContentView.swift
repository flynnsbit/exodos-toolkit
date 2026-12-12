import AppKit
import SwiftUI
import UniformTypeIdentifiers

enum PathField: String, Identifiable {
    case collection, dosassets, output, converter
    var id: String { rawValue }
}

struct ContentView: View {
    @ObservedObject var model: PackModel
    @State private var confirmSetupSheet = false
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
                        onToggle: { model.toggleSelection(game) }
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

            // Genre, Year, and CD filter bar
            HStack(spacing: 6) {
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

                Spacer(minLength: 0)
            }

            if model.hasActiveFilters {
                activeFilterChipsRow
            }

            HStack {
                Text(sidebarCountLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if isFilteredView,
                   !model.filtered.isEmpty,
                   model.filtered.count <= 50 {
                    Button("Select \(model.filtered.count) matches") {
                        model.selectShown()
                    }
                    .buttonStyle(.link)
                    .font(.caption)
                } else if model.hasActiveFilters {
                    Button("Reset filters") {
                        model.clearFilters()
                    }
                    .buttonStyle(.link)
                    .font(.caption)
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

    private var activeFilterChipsRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 5) {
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
                    HStack(spacing: 10) {
                        Image(systemName: "gamecontroller")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                        Text("Pick one or more games from the list on the left. One game boots straight into that game with its sound menu; multiple games boot into MyMenu.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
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
                    specPill(model.targetCore.shortLabel, icon: model.targetCore.icon)
                    specPill(model.dosBase.shortLabel, icon: "internaldrive")
                    specPill(model.audioMode.shortLabel, icon: "speaker.wave.2")
                    specPill("~\(model.saveBufferPercent)% Free Space", icon: "chart.pie")
                    if model.selectedCDCount > 0 {
                        specPill(
                            "\(model.selectedCDCount) CD \(model.selectedCDCount == 1 ? "Game" : "Games")",
                            icon: "opticaldisc"
                        )
                    }
                }
                .padding(.top, 2)
            }
            .padding(6)
        }
    }

    private var bootModeBadge: some View {
        let label: String
        let color: Color
        if model.selection.isEmpty {
            label = "No games picked"
            color = .secondary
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

                    GridRow {
                        Text("Save packs to")
                            .foregroundStyle(.secondary)
                            .frame(width: 110, alignment: .trailing)
                        VStack(alignment: .leading, spacing: 5) {
                            pathPickerField(
                                text: $model.output,
                                placeholder: "Choose output folder…",
                                field: .output,
                                showReveal: true
                            )
                            Text("Creates \(model.expectedPackPreviewPath) (plus cd/ if needed)")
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
        .onChange(of: model.output) { _, _ in model.save() }
        .onChange(of: model.dosBase) { _, _ in
            model.save()
            model.refreshEnvironment()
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
                        Text(allOK ? "Ready to build" : "One-time setup needed")
                            .font(.headline)
                        Text(allOK
                             ? "eXoDOS folder, \(model.dosBase.shortLabel), and disk tools are ready."
                             : "Finish the highlighted items below before building your pack.")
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
            case "dos":
                if model.dosBase != .freedos || !item.ok {
                    Button(item.ok ? "Change…" : (model.dosBase == .msdos622 ? "Choose Disks…" : "Choose Boot Disk…")) {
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
                Label(buildButtonTitle, systemImage: model.running ? "hourglass" : "hammer.fill")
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
            return model.isInstallingTools ? "Setting Up Tools…" : "Building Pack…"
        }
        if model.selection.isEmpty {
            return "Build Pack"
        }
        let n = model.selection.count
        return n == 1 ? "Build Pack (1 Game)" : "Build Pack (\(n) Games)"
    }

    @ViewBuilder
    private var buildResultBanner: some View {
        switch model.buildOutcome {
        case .idle, .running:
            EmptyView()
        case .succeeded(let packDir, let vhdPath):
            let revealTarget = vhdPath ?? packDir
            InlineBanner(
                icon: "checkmark.seal.fill",
                tint: .green,
                title: "Pack ready for \(model.targetCore.shortLabel)!",
                message: "\(model.targetCore.installDestinationHint) (\(HostTools.displayPath(packDir)))"
            ) {
                Button("Reveal in Finder") {
                    HostTools.revealInFinder(revealTarget)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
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
        case .dosassets:
            panel.canChooseDirectories = true
            panel.canChooseFiles = (model.dosBase != .freedos)
            panel.allowsMultipleSelection = (model.dosBase == .msdos622)
            panel.allowedContentTypes = [
                UTType(filenameExtension: "img") ?? .data,
                UTType(filenameExtension: "ima") ?? .data,
                .folder,
            ]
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
            if !model.dosassets.isEmpty {
                panel.directoryURL = URL(fileURLWithPath: model.dosassets)
            }
        case .output:
            panel.canChooseDirectories = true
            panel.canChooseFiles = false
            panel.prompt = "Choose Output Folder"
            panel.message = "Select where finished MiSTer DOS packs will be saved."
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
    let onToggle: () -> Void

    var body: some View {
        Button(action: onToggle) {
            HStack(spacing: 8) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                    .imageScale(.medium)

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
            .padding(.vertical, 3)
            .padding(.horizontal, 4)
            .background(
                isSelected ? Color.accentColor.opacity(0.12) : Color.clear,
                in: RoundedRectangle(cornerRadius: 5)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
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

private struct ReadOnlyLogView: View {
    let text: String

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView([.vertical, .horizontal]) {
                Group {
                    if text.isEmpty {
                        Text("Build details will appear here when you build a pack.")
                            .foregroundStyle(.secondary)
                            .font(.callout)
                            .frame(maxWidth: .infinity, minHeight: 160, alignment: .center)
                    } else {
                        Text(text)
                            .font(.system(.caption, design: .monospaced))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(10)
                    }
                }
                Color.clear
                    .frame(height: 1)
                    .id("log-bottom")
            }
            .background(Color(nsColor: .textBackgroundColor))
            .onChange(of: text.count) { _, _ in
                proxy.scrollTo("log-bottom", anchor: .bottom)
            }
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

            Text("To build bootable MS-DOS 7.1 hard disk images for MiSTer, MiSTer DOS Pack needs to download free open-source disk tools (about 250 MB).")
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)

            Text("macOS will ask for your administrator password once to create /opt/homebrew if it does not already exist.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            DisclosureGroup("What gets installed?", isExpanded: $showDetails) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("• Python 3.12 runtime in ~/.mister-dos-pack")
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
                Picker("Default audio", selection: $model.audioMode) {
                    ForEach(AudioMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                Picker("Single-game boot", selection: $model.singleGameLaunchMode) {
                    ForEach(SingleGameLaunchMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                Stepper("Free space buffer: \(model.saveBufferPercent)%", value: $model.saveBufferPercent, in: 5...30, step: 5)
                Toggle("Include QEMM386 memory profile", isOn: $model.includeQemm)
                    .disabled(!model.targetCore.supports386MemoryManagers)
                Toggle("Generate MyMenu README.ANS info pages", isOn: $model.generateReadmeAns)
            }

            Section("Locations") {
                settingsPathRow("eXoDOS folder", text: $model.collection, field: .collection)
                settingsPathRow("DOS boot media", text: $model.dosassets, field: .dosassets)
                settingsPathRow("Save packs to", text: $model.output, field: .output)
            }

            Section("Advanced (Developer)") {
                settingsPathRow("ExoDOSConverter", text: $model.converter, field: .converter)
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
        .formStyle(.grouped)
        .frame(width: 580, height: 500)
        .onChange(of: model.collection) { _, _ in model.save() }
        .onChange(of: model.dosassets) { _, _ in model.save() }
        .onChange(of: model.output) { _, _ in model.save() }
        .onChange(of: model.dosBase) { _, _ in
            model.save()
            model.refreshEnvironment()
        }
        .onChange(of: model.audioMode) { _, _ in model.save() }
        .onChange(of: model.singleGameLaunchMode) { _, _ in model.save() }
        .onChange(of: model.saveBufferPercent) { _, _ in model.save() }
        .onChange(of: model.includeQemm) { _, _ in model.save() }
        .onChange(of: model.generateReadmeAns) { _, _ in model.save() }
        .onChange(of: model.converter) { _, _ in
            model.save()
            model.reloadCatalog()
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
