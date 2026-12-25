import AppKit
import SwiftUI
import UniformTypeIdentifiers

enum WizardStep: Int, CaseIterable, Identifiable {
    case prerequisites = 0
    case targetCore = 1
    case dosBase = 2
    case folders = 3
    case customSettings = 4

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .prerequisites: return "Prerequisites"
        case .targetCore: return "Target Core"
        case .dosBase: return "DOS & Boot Media"
        case .folders: return "Folders"
        case .customSettings: return "Custom Settings"
        }
    }

    var icon: String {
        switch self {
        case .prerequisites: return "wrench.and.screwdriver"
        case .targetCore: return "cpu"
        case .dosBase: return "internaldrive"
        case .folders: return "folder"
        case .customSettings: return "slider.horizontal.3"
        }
    }
}

struct SetupWizardView: View {
    @ObservedObject var model: PackModel
    @State private var step: WizardStep = .prerequisites

    var body: some View {
        HStack(spacing: 0) {
            stepSidebar
            Divider()
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        stepContent
                    }
                    .padding(24)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                Divider()
                wizardFooter
            }
        }
        .frame(width: 720, height: 560)
        .onAppear {
            model.refreshEnvironment()
            // Skip Prerequisites automatically when the self-contained runtime is already bundled & ready
            if !model.needsToolSetup && step == .prerequisites {
                step = .targetCore
            }
        }
    }

    // MARK: - Left Step Rail

    private var stepSidebar: some View {
        VStack(alignment: .leading, spacing: 6) {
            VStack(alignment: .leading, spacing: 3) {
                Label("Setup Wizard", systemImage: "wand.and.stars")
                    .font(.headline)
                Text("Configure eXoDOS Toolkit")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12)
            .padding(.top, 18)
            .padding(.bottom, 10)

            ForEach(WizardStep.allCases) { item in
                let isCurrent = (item == step)
                let complete = isStepComplete(item)
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        step = item
                    }
                } label: {
                    HStack(spacing: 10) {
                        ZStack {
                            Circle()
                                .fill(isCurrent ? Color.accentColor : (complete ? Color.green.opacity(0.18) : Color.secondary.opacity(0.15)))
                                .frame(width: 24, height: 24)
                            if complete && !isCurrent {
                                Image(systemName: "checkmark")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(.green)
                            } else {
                                Text("\(item.rawValue + 1)")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(isCurrent ? .white : .secondary)
                            }
                        }
                        Text(item.title)
                            .font(.callout.weight(isCurrent ? .semibold : .regular))
                            .foregroundStyle(isCurrent ? .primary : .secondary)
                        Spacer()
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(
                        isCurrent ? Color.accentColor.opacity(0.12) : Color.clear,
                        in: RoundedRectangle(cornerRadius: 7)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 8)
            }

            Spacer()

            VStack(alignment: .leading, spacing: 4) {
                Text("Current profile")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text("\(model.targetCore.shortLabel) · \(model.dosBase.shortLabel)")
                    .font(.caption)
                    .foregroundStyle(.primary)
                Text("\(model.audioMode.shortLabel) · \(model.saveBufferPercent)% free")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
            .padding(12)
        }
        .frame(width: 210)
        .background(.bar)
    }

    private func isStepComplete(_ item: WizardStep) -> Bool {
        switch item {
        case .prerequisites:
            return !model.needsToolSetup
        case .targetCore:
            return true
        case .dosBase:
            return model.preflight.first(where: { $0.id == "dos" })?.ok ?? false
        case .folders:
            let colOK = model.preflight.first(where: { $0.id == "collection" || $0.id == "win3xCollection" })?.ok ?? false
            return colOK && !model.output.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .customSettings:
            return model.allPreflightOK
        }
    }

    // MARK: - Step Content

    @ViewBuilder
    private var stepContent: some View {
        switch step {
        case .prerequisites:
            prerequisitesStep
        case .targetCore:
            targetCoreStep
        case .dosBase:
            dosBaseStep
        case .folders:
            foldersStep
        case .customSettings:
            customSettingsStep
        }
    }

    // Step 1: Prerequisites
    private var prerequisitesStep: some View {
        let bundled = HostTools.bundledRuntimeBin != nil && HostTools.bundledRuntimePython != nil
        let toolsOK = !model.needsToolSetup

        return VStack(alignment: .leading, spacing: 14) {
            stepHeader(
                title: "Step 1: Disk-Imaging Prerequisites",
                subtitle: "eXoDOS Toolkit uses Python, mtools, cabextract, and QEMU to build bootable DOS VHD images for MiSTer FPGA and retro PCs."
            )

            GroupBox {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        Image(systemName: toolsOK ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                            .font(.title2)
                            .foregroundStyle(toolsOK ? .green : .orange)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(toolsOK
                                 ? (bundled ? "All tools are built in and ready!" : "All required tools are installed.")
                                 : "One-time tool installation needed")
                                .font(.headline)
                            Text(toolsOK
                                 ? (bundled
                                    ? "This self-contained app includes Python 3.12, mtools, cabextract, and QEMU — no Homebrew or password needed."
                                    : "Your Mac already has Python and disk tools available.")
                                 : "Download free open-source disk tools (~250 MB). macOS will ask for your administrator password once to create /opt/homebrew.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer()
                    }

                    Divider()

                    toolCheckRow(
                        name: "Python 3.10+ Runtime",
                        ok: !model.pythonPath.isEmpty,
                        detail: model.pythonPath.isEmpty ? "Not found" : HostTools.displayPath(model.pythonPath)
                    )
                    toolCheckRow(
                        name: "FAT Disk Tools (mtools)",
                        ok: HostTools.locate("mcopy") != nil && HostTools.locate("mformat") != nil,
                        detail: HostTools.locate("mcopy").map(HostTools.displayPath) ?? "Not found"
                    )
                    toolCheckRow(
                        name: "QEMU Disk & Boot Helper",
                        ok: HostTools.locate("qemu-img") != nil && HostTools.locate("qemu-system-i386") != nil,
                        detail: HostTools.locate("qemu-system-i386").map(HostTools.displayPath) ?? "Needed for MS-DOS 7.1"
                    )
                    toolCheckRow(
                        name: "Cabinet Extractor (cabextract)",
                        ok: HostTools.locate("cabextract") != nil,
                        detail: HostTools.locate("cabextract").map(HostTools.displayPath) ?? "Needed for MS-DOS 7.1"
                    )
                }
                .padding(6)
            }

            HStack(spacing: 10) {
                if !toolsOK {
                    Button {
                        model.installTools()
                    } label: {
                        Label(model.isInstallingTools ? "Installing Tools…" : "Install Missing Tools…", systemImage: "arrow.down.circle.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(model.running)
                }

                if model.isInstallingTools {
                    ProgressView().controlSize(.small)
                    Button("Cancel", role: .destructive) {
                        model.stop()
                    }
                } else {
                    Button("Re-check") {
                        model.refreshEnvironment()
                    }
                }
                Spacer()
            }

            if model.isInstallingTools || (!toolsOK && !model.log.isEmpty) {
                ScrollView {
                    Text(model.log)
                        .font(.system(.caption2, design: .monospaced))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(8)
                        .textSelection(.enabled)
                }
                .frame(height: 110)
                .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color(nsColor: .separatorColor)))
            }
        }
    }

    private func toolCheckRow(name: String, ok: Bool, detail: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: ok ? "checkmark.circle.fill" : "circle.dashed")
                .foregroundStyle(ok ? .green : .orange)
            Text(name)
                .font(.callout)
            Spacer()
            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }

    // Step 2: Target Hardware / MiSTer Core
    private var targetCoreStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            stepHeader(
                title: "Step 2: Choose Target Hardware or FPGA Core",
                subtitle: "Tailors CD/floppy mounting utilities, audio init scripts, memory managers, and install guidance."
            )

            VStack(spacing: 8) {
                ForEach(TargetCore.allCases) { core in
                    let selected = (model.targetCore == core)
                    Button {
                        model.selectTargetCore(core)
                    } label: {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                                .font(.title3)
                                .foregroundStyle(selected ? Color.accentColor : .secondary)
                                .padding(.top, 1)

                            Image(systemName: core.icon)
                                .font(.title3)
                                .foregroundStyle(selected ? Color.accentColor : .secondary)
                                .frame(width: 24)
                                .padding(.top, 1)

                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text(core.title)
                                        .font(.callout.weight(.semibold))
                                        .foregroundStyle(.primary)
                                    if let badge = core.badgeText {
                                        Text(badge)
                                            .font(.caption2.weight(.semibold))
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(Color.accentColor.opacity(0.16), in: Capsule())
                                            .foregroundStyle(Color.accentColor)
                                    }
                                }
                                Text(core.subtitle)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(10)
                        .background(
                            selected ? Color.accentColor.opacity(0.10) : Color(nsColor: .controlBackgroundColor),
                            in: RoundedRectangle(cornerRadius: 8)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .strokeBorder(
                                    selected ? Color.accentColor : Color(nsColor: .separatorColor),
                                    lineWidth: selected ? 1.5 : 1
                                )
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // Step 3: DOS Operating System & Boot Media
    private var dosBaseStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            stepHeader(
                title: "Step 3: Select DOS Base & Boot Media",
                subtitle: "Choose which DOS operating system boots inside your VHD. FreeDOS is built in; Microsoft DOS uses your own disk images."
            )

            if model.targetCore == .misterPCXT && model.dosBase == .msdos71 {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Text("MS-DOS 7.1 (Win95 OSR2) requires a 386+ CPU and will not boot on the 8088 PCXT core. Choose FreeDOS or MS-DOS 6.22 instead.")
                        .font(.caption)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(10)
                .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 7))
            }

            VStack(spacing: 8) {
                ForEach(DosBase.allCases) { base in
                    let selected = (model.dosBase == base)
                    Button {
                        model.dosBase = base
                        model.save()
                        model.refreshEnvironment()
                    } label: {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                                .font(.title3)
                                .foregroundStyle(selected ? Color.accentColor : .secondary)
                                .padding(.top, 1)

                            VStack(alignment: .leading, spacing: 3) {
                                Text(base.menuTitle)
                                    .font(.callout.weight(.semibold))
                                    .foregroundStyle(.primary)
                                Text(base.note)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(10)
                        .background(
                            selected ? Color.accentColor.opacity(0.10) : Color(nsColor: .controlBackgroundColor),
                            in: RoundedRectangle(cornerRadius: 8)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .strokeBorder(
                                    selected ? Color.accentColor : Color(nsColor: .separatorColor),
                                    lineWidth: selected ? 1.5 : 1
                                )
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }

            // Boot media status & picker for the selected DOS base
            if let dosItem = model.preflight.first(where: { $0.id == "dos" }) {
                GroupBox {
                    HStack(spacing: 10) {
                        Image(systemName: dosItem.ok ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                            .foregroundStyle(dosItem.ok ? .green : .orange)
                            .font(.title3)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(dosItem.title)
                                .font(.callout.weight(.semibold))
                            Text(dosItem.detail)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                            if let tech = dosItem.technicalDetail {
                                Text(tech)
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                        }
                        Spacer()
                        if model.dosBase != .freedos || !dosItem.ok {
                            Button(model.dosBase == .msdos622 ? "Choose Disks…" : "Choose Boot Disk…") {
                                pickBootMedia()
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                        }
                    }
                    .padding(6)
                }
            }

            if model.dosBase == .msdos71 && !model.detectedWin95BootPaths.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Detected boot disks on your Mac:")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    ForEach(model.detectedWin95BootPaths, id: \.self) { found in
                        Button {
                            model.applyPickedURL(URL(fileURLWithPath: found), for: .dosassets)
                        } label: {
                            Label("Use \(HostTools.displayPath(found))", systemImage: "opticaldisc.fill")
                                .font(.caption)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
            }
        }
    }

    // Step 4: Folders
    private var foldersStep: some View {
        let colOK = !HostTools.normalizeCollectionRoot(model.collection).isEmpty
            && FileManager.default.fileExists(atPath: URL(fileURLWithPath: HostTools.normalizeCollectionRoot(model.collection)).appendingPathComponent("eXo/eXoDOS").path)
        let w3xOK = HostTools.win3xCollectionZipsDir(model.win3xCollection) != nil
        return VStack(alignment: .leading, spacing: 14) {
            stepHeader(
                title: "Step 4: Locate Your Collection & Output Folders",
                subtitle: "Point to your eXoDOS v6 and/or eXoWin3x folders and pick where finished VHD packs should be saved."
            )

            GroupBox {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        Image(systemName: colOK ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                            .foregroundStyle(colOK ? .green : .orange)
                        Text("eXoDOS Collection Folder")
                            .font(.callout.weight(.semibold))
                        Spacer()
                    }
                    HStack(spacing: 6) {
                        TextField("", text: $model.collection, prompt: Text("Choose root folder containing eXo/eXoDOS…"))
                            .textFieldStyle(.roundedBorder)
                            .labelsHidden()
                        Button("Choose Folder…") {
                            pickFolder(for: .collection)
                        }
                    }
                    Text(colOK
                         ? "Found eXo/eXoDOS inside \(HostTools.displayPath(model.collection))."
                         : "Select the top-level eXoDOS folder (the one that contains the eXo/ subfolder).")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    if !model.detectedExoDOSPaths.isEmpty {
                        HStack(spacing: 6) {
                            Text("Detected:")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            ForEach(model.detectedExoDOSPaths, id: \.self) { path in
                                Button {
                                    model.applyPickedURL(URL(fileURLWithPath: path), for: .collection)
                                } label: {
                                    Label(HostTools.displayPath(path), systemImage: "externaldrive.fill")
                                        .font(.caption)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.mini)
                                .disabled(HostTools.normalizeCollectionRoot(model.collection) == path)
                            }
                        }
                    }
                }
                .padding(6)
            }

            GroupBox {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        Image(systemName: w3xOK ? "checkmark.circle.fill" : "folder")
                            .foregroundStyle(w3xOK ? .green : .secondary)
                        Text("eXoWin3x Collection Folder (Optional)")
                            .font(.callout.weight(.semibold))
                        Spacer()
                    }
                    HStack(spacing: 6) {
                        TextField("", text: $model.win3xCollection, prompt: Text("Choose root folder containing eXo/eXoWin3x…"))
                            .textFieldStyle(.roundedBorder)
                            .labelsHidden()
                        Button("Choose Folder…") {
                            pickFolder(for: .win3xCollection)
                        }
                    }
                    Text(w3xOK
                         ? "Found eXo/eXoWin3x inside \(HostTools.displayPath(model.win3xCollection))."
                         : "Optional: point to your eXoWin3x folder to build Windows 3.1 S3 Accelerated MiSTer VHD packs.")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    if !model.detectedExoWin3xPaths.isEmpty {
                        HStack(spacing: 6) {
                            Text("Detected:")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            ForEach(model.detectedExoWin3xPaths, id: \.self) { path in
                                Button {
                                    model.applyPickedURL(URL(fileURLWithPath: path), for: .win3xCollection)
                                } label: {
                                    Label(HostTools.displayPath(path), systemImage: "externaldrive.fill")
                                        .font(.caption)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.mini)
                                .disabled(HostTools.normalizeWin3xCollectionRoot(model.win3xCollection) == path)
                            }
                        }
                    }
                }
                .padding(6)
            }

            GroupBox {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        Image(systemName: "folder.fill.badge.plus")
                            .foregroundStyle(Color.accentColor)
                        Text("Save Packs To")
                            .font(.callout.weight(.semibold))
                        Spacer()
                    }
                    HStack(spacing: 6) {
                        TextField("", text: $model.output, prompt: Text("~/MisterPacks"))
                            .textFieldStyle(.roundedBorder)
                            .labelsHidden()
                        Button("Choose Folder…") {
                            pickFolder(for: .output)
                        }
                        Button {
                            HostTools.revealInFinder(model.output)
                        } label: {
                            Image(systemName: "arrow.up.forward.app")
                        }
                        .help("Reveal in Finder")
                    }
                    Text("Finished packs are written to \(HostTools.displayPath(model.output))/ao486/<PackName>/ along with any external cd/ and floppy/ folders.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(6)
            }
        }
        .onChange(of: model.collection) { _, _ in model.save() }
        .onChange(of: model.win3xCollection) { _, _ in
            model.save()
            model.refreshEnvironment()
        }
        .onChange(of: model.output) { _, _ in model.save() }
    }

    // Step 5: Custom Pack Settings & Review
    private var customSettingsStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            stepHeader(
                title: "Step 5: Custom Pack Settings",
                subtitle: "Fine-tune audio, launcher behavior, save headroom, and memory drivers. You can change these anytime in Settings (⌘,)."
            )

            GroupBox {
                VStack(alignment: .leading, spacing: 12) {
                    Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 12, verticalSpacing: 10) {
                        GridRow {
                            Text("Default audio")
                                .foregroundStyle(.secondary)
                                .frame(width: 125, alignment: .trailing)
                            Picker("Default audio", selection: $model.audioMode) {
                                ForEach(AudioMode.allCases) { mode in
                                    Text(mode.title).tag(mode)
                                }
                            }
                            .labelsHidden()
                        }

                        GridRow {
                            Text("Single-game boot")
                                .foregroundStyle(.secondary)
                                .frame(width: 125, alignment: .trailing)
                            Picker("Single-game boot", selection: $model.singleGameLaunchMode) {
                                ForEach(SingleGameLaunchMode.allCases) { mode in
                                    Text(mode.title).tag(mode)
                                }
                            }
                            .labelsHidden()
                        }

                        GridRow {
                            Text("Free space buffer")
                                .foregroundStyle(.secondary)
                                .frame(width: 125, alignment: .trailing)
                            HStack(spacing: 10) {
                                Slider(
                                    value: Binding(
                                        get: { Double(model.saveBufferPercent) },
                                        set: { model.saveBufferPercent = Int($0.rounded()) }
                                    ),
                                    in: 5...30,
                                    step: 5
                                )
                                Text("\(model.saveBufferPercent)%")
                                    .font(.callout.monospacedDigit().weight(.medium))
                                    .frame(width: 38, alignment: .trailing)
                            }
                        }
                    }

                    Divider()

                    Toggle("Include QEMM386 memory manager option in CONFIG.SYS", isOn: $model.includeQemm)
                        .disabled(!model.targetCore.supports386MemoryManagers)
                    if !model.targetCore.supports386MemoryManagers {
                        Text("QEMM386 is disabled automatically for the 8088 PCXT core.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    Toggle("Generate MyMenu README.ANS game info cards", isOn: $model.generateReadmeAns)

                    if model.generateReadmeAns {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("Default preview view")
                                    .font(.callout.weight(.medium))
                                Spacer()
                                Picker("Default preview view", selection: $model.readmePreviewStyle) {
                                    ForEach(ReadmePreviewStyle.allCases) { style in
                                        Text(style.title).tag(style)
                                    }
                                }
                                .labelsHidden()
                                .pickerStyle(.segmented)
                                .frame(width: 240)
                            }
                            Text(model.readmePreviewStyle.summary)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.leading, 20)
                    }
                }
                .padding(6)
            }

            // Final readiness summary
            GroupBox {
                HStack(spacing: 10) {
                    Image(systemName: model.allPreflightOK ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                        .font(.title2)
                        .foregroundStyle(model.allPreflightOK ? .green : .orange)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.allPreflightOK ? "Everything is ready!" : "Almost ready — one or more items still need attention")
                            .font(.callout.weight(.semibold))
                        Text("\(model.targetCore.title) · \(model.dosBase.shortLabel) · \(model.audioMode.shortLabel) · \(model.saveBufferPercent)% save headroom")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(6)
            }
        }
        .onChange(of: model.audioMode) { _, _ in model.save() }
        .onChange(of: model.singleGameLaunchMode) { _, _ in model.save() }
        .onChange(of: model.saveBufferPercent) { _, _ in model.save() }
        .onChange(of: model.includeQemm) { _, _ in model.save() }
        .onChange(of: model.generateReadmeAns) { _, _ in model.save() }
        .onChange(of: model.readmePreviewStyle) { _, _ in model.save() }
    }

    // MARK: - Footer & Helpers

    private var wizardFooter: some View {
        HStack {
            Button("Close") {
                model.showWizard = false
            }
            .keyboardShortcut(.cancelAction)

            Spacer()

            if step.rawValue > 0 {
                Button("Back") {
                    if let prev = WizardStep(rawValue: step.rawValue - 1) {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            step = prev
                        }
                    }
                }
            }

            if let next = WizardStep(rawValue: step.rawValue + 1) {
                Button("Continue") {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        step = next
                    }
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            } else {
                Button("Finish Setup") {
                    model.completeWizard()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.bar)
    }

    private func stepHeader(title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.title3.weight(.semibold))
            Text(subtitle)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func pickFolder(for field: PathField) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = (field == .output)
        switch field {
        case .collection:
            panel.prompt = "Choose eXoDOS Folder"
        case .win3xCollection:
            panel.prompt = "Choose eXoWin3x Folder"
        default:
            panel.prompt = "Choose Output Folder"
        }
        let current: String
        switch field {
        case .collection: current = model.collection
        case .win3xCollection: current = model.win3xCollection
        default: current = model.output
        }
        if !current.isEmpty {
            panel.directoryURL = URL(fileURLWithPath: current)
        }
        if panel.runModal() == .OK, let url = panel.url {
            model.applyPickedURL(url, for: field)
        }
    }

    private func pickBootMedia() {
        let panel = NSOpenPanel()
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
            panel.message = "Select your MS-DOS 6.22 Disk1–Disk3 .img/.ima files (or folder containing them)."
        case .freedos:
            panel.prompt = "Choose FreeDOS Folder"
            panel.message = "Select a folder containing freedos/KERNEL.SYS."
        }
        if !model.dosassets.isEmpty {
            panel.directoryURL = URL(fileURLWithPath: model.dosassets)
        }
        if panel.runModal() == .OK, !panel.urls.isEmpty {
            model.applyPickedURLs(panel.urls, for: .dosassets)
        }
    }
}
