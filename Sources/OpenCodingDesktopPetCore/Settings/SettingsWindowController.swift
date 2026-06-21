import AppKit
import SwiftUI

public struct SettingsWindowModel {
    public var preferences: OverlayPreferences
    public var pets: [PetRegistryEntry]
    public var currentPetPackage: PetPackage
    public var activityText: String
    public var workflowText: String
    public var promptPreviewText: String
    public var diagnosticText: String
    public var reloadStatusText: String
    public var assetPromptDraft: PetAssetPromptDraft
    public var assetPromptStudio: PetAssetPromptStudio
    public var selectedPromptPreviewText: String
    public var atlasPromptPreviewText: String
    public var videoPromptPreviewText: String
    public var assetPromptControlRows: [AssetPromptControlRow]
    public var assetPromptFieldRows: [AssetPromptFieldRow]
    public var assetPromptStateRows: [PetAssetStatePromptRow]
    public var animationManifestRows: [AnimationManifestSettingsRow]

    public init(
        preferences: OverlayPreferences,
        pets: [PetRegistryEntry],
        currentPetPackage: PetPackage = .placeholder,
        activityText: String = "",
        workflowText: String = "",
        promptPreviewText: String = "",
        diagnosticText: String,
        reloadStatusText: String = ""
    ) {
        let studio = Self.promptStudio(
            preferences: preferences,
            selectedPetID: preferences.selectedPetID,
            selectedPackage: currentPetPackage
        )
        let manifestRows = AnimationManifestSettingsBuilder().rows(for: currentPetPackage)

        self.preferences = preferences
        self.pets = pets
        self.currentPetPackage = currentPetPackage
        self.activityText = activityText
        self.workflowText = workflowText
        self.promptPreviewText = promptPreviewText
        self.diagnosticText = diagnosticText
        self.reloadStatusText = reloadStatusText
        self.assetPromptStudio = studio
        self.assetPromptDraft = studio.draft
        self.assetPromptControlRows = AssetPromptFieldPresentation.controlRows(language: preferences.language)
        self.assetPromptFieldRows = AssetPromptFieldPresentation.rows(
            draft: studio.draft,
            language: preferences.language
        )
        self.assetPromptStateRows = studio.statePromptRows()
        let firstPromptState = studio.statePromptRows().first?.stateName
        self.selectedPromptPreviewText = studio.composedPromptText(
            for: firstPromptState,
            kind: studio.draft.selectedKind
        )
        self.atlasPromptPreviewText = studio.composedPromptText(
            for: firstPromptState,
            kind: .atlasImageSequence
        )
        self.videoPromptPreviewText = studio.composedPromptText(
            for: firstPromptState,
            kind: .loopingVideo
        )
        self.animationManifestRows = manifestRows
    }

    public var selectedPetEntry: PetRegistryEntry? {
        guard let selectedPetID = preferences.selectedPetID else { return nil }
        return pets.first { $0.id == selectedPetID }
    }

    public var automaticPetEntry: PetRegistryEntry? {
        pets.first { $0.validationStatus != .broken }
    }

    public var selectedPetName: String {
        if let selectedPetEntry {
            return selectedPetEntry.displayName
        }
        if let automaticPetEntry {
            return "\(Localizer.text(.noPetSelection, language: preferences.language))：\(automaticPetEntry.displayName)"
        }
        return Localizer.text(.noPetSelection, language: preferences.language)
    }

    public var petHealthSummary: String {
        let effectiveEntry = selectedPetEntry ?? automaticPetEntry
        guard let effectiveEntry else {
            return Localizer.text(.automaticPetDescription, language: preferences.language)
        }
        if let diagnostic = effectiveEntry.diagnostic {
            return diagnostic.message
        }
        return effectiveEntry.description.isEmpty ? effectiveEntry.id : effectiveEntry.description
    }

    public var diagnosticsSummary: SettingsDiagnosticsSummary {
        SettingsDiagnosticsSummary(diagnosticText: diagnosticText, workflowText: workflowText)
    }

    public var activityHeadline: String {
        let firstLine = activityLines.first
        guard let firstLine else {
            return Localizer.text(.noActivity, language: preferences.language)
        }

        return localizedActivityState(firstLine) ?? firstLine
    }

    public var activityDetail: String {
        if isIdleActivity {
            return Localizer.text(.noActiveTask, language: preferences.language)
        }

        guard let cardLine = activityLines.first(where: { $0.hasPrefix("- [") }) else {
            return activityText.isEmpty
                ? Localizer.text(.noActiveTask, language: preferences.language)
                : ""
        }

        let withoutSeverity = cardLine
            .replacingOccurrences(
                of: #"^- \[[^\]]+\]\s*"#,
                with: "",
                options: .regularExpression
            )
        let withoutStateSuffix = withoutSeverity
            .replacingOccurrences(
                of: #"\s*/\s*(idle|running|waiting|failed|review|waving|jumping|draggingLeft|draggingRight)$"#,
                with: "",
                options: [.regularExpression, .caseInsensitive]
            )
            .trimmingCharacters(in: .whitespacesAndNewlines)

        return withoutStateSuffix.isEmpty ? activityHeadline : withoutStateSuffix
    }

    public var recentActivityText: String {
        if activityText.isEmpty || isIdleActivity {
            return Localizer.text(.recentActivityEmpty, language: preferences.language)
        }
        return activityText
    }

    private var activityLines: [String] {
        activityText
            .split(separator: "\n", omittingEmptySubsequences: true)
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private var isIdleActivity: Bool {
        let idleText = Localizer.text(.idle, language: preferences.language).lowercased()
        return activityLines.count == 1
            && ["idle", "空闲", idleText].contains(activityLines[0].lowercased())
    }

    private func localizedActivityState(_ value: String) -> String? {
        switch value.lowercased() {
        case "idle":
            return Localizer.text(.idle, language: preferences.language)
        case "running":
            return Localizer.text(.running, language: preferences.language)
        case "waiting":
            return Localizer.text(.waiting, language: preferences.language)
        case "failed":
            return Localizer.text(.failed, language: preferences.language)
        case "review":
            return Localizer.text(.review, language: preferences.language)
        default:
            return nil
        }
    }

    private static func promptStudio(
        preferences: OverlayPreferences,
        selectedPetID: String?,
        selectedPackage: PetPackage
    ) -> PetAssetPromptStudio {
        var draft = preferences.assetPromptPreferences.promptDraft
        draft.backgroundColor = preferences.assetPromptPreferences.normalizedBackgroundColor
        let petId = selectedPetID ?? selectedPackage.id
        draft.packagePath = selectedPackage.rootURL?.path ?? draft.packagePath
        let recipe = PetAssetRecipe.codingAgentDefault(
            petId: petId,
            backgroundColor: draft.backgroundColor
        )

        return PetAssetPromptStudio(
            recipe: recipe,
            draft: draft
        )
    }
}

public struct SettingsDiagnosticsSummary: Equatable, Sendable {
    public var codexHome: String
    public var packageName: String
    public var snapshotCount: String
    public var resolvedState: String
    public var databasePath: String
    public var rolloutPath: String
    public var repositoryPath: String
    public var promptTemplatePath: String

    public init(diagnosticText: String, workflowText: String) {
        self.codexHome = Self.value(after: "Codex Home:", in: diagnosticText)
        self.packageName = Self.value(after: "Package:", in: diagnosticText)
        self.snapshotCount = Self.value(after: "Snapshot Count:", in: diagnosticText)
        self.resolvedState = Self.value(after: "Resolved State:", in: diagnosticText)
        self.databasePath = Self.value(after: "database:", in: diagnosticText)
        self.rolloutPath = Self.value(after: "rollout:", in: diagnosticText)
        self.repositoryPath = Self.value(after: "Repository:", in: workflowText)
        self.promptTemplatePath = Self.value(after: "Prompt template:", in: workflowText)
    }

    private static func value(after prefix: String, in text: String) -> String {
        text
            .split(separator: "\n", omittingEmptySubsequences: false)
            .first { $0.trimmingCharacters(in: .whitespaces).hasPrefix(prefix) }
            .map {
                String($0)
                    .trimmingCharacters(in: .whitespaces)
                    .dropFirst(prefix.count)
                    .trimmingCharacters(in: .whitespaces)
            }
            .flatMap { $0.isEmpty ? nil : $0 } ?? "n/a"
    }
}

@MainActor
public final class SettingsWindowController {
    private let window: NSWindow
    private let store = SettingsWindowViewStore()
    private var model = SettingsWindowModel(preferences: .default, pets: [], diagnosticText: "")
    private let onPreferencesChanged: (OverlayPreferences) -> Void
    private let onReloadCodexState: () -> Void
    private let onReloadPetPackage: () -> Void
    private let onResetWindowLayout: () -> Void
    private let onCopyCurrentStatus: () -> Void
    private let onCopyAssetRecipeJSON: () -> Void
    private let onCopyAtlasPrompt: (String?) -> Void
    private let onCopyVideoPrompt: (String?) -> Void
    private let onCopySelectedPrompt: (String?) -> Void
    private let onCopyPromptTemplate: () -> Void
    private let onCopyPromptPack: () -> Void
    private let onOpenPromptTemplates: () -> Void
    private let saveAnimationManifest: (AnimationManifestSettingsRow) -> Void
    private let onImportPetPackage: () -> Void

    public var isVisible: Bool {
        window.isVisible
    }

    public init(
        onPreferencesChanged: @escaping (OverlayPreferences) -> Void = { _ in },
        onReloadCodexState: @escaping () -> Void = {},
        onReloadPetPackage: @escaping () -> Void = {},
        onResetWindowLayout: @escaping () -> Void = {},
        onCopyCurrentStatus: @escaping () -> Void = {},
        onCopyAssetRecipeJSON: @escaping () -> Void = {},
        onCopyAtlasPrompt: @escaping (String?) -> Void = { _ in },
        onCopyVideoPrompt: @escaping (String?) -> Void = { _ in },
        onCopySelectedPrompt: @escaping (String?) -> Void = { _ in },
        onCopyPromptTemplate: @escaping () -> Void = {},
        onCopyPromptPack: @escaping () -> Void = {},
        onOpenPromptTemplates: @escaping () -> Void = {},
        saveAnimationManifest: @escaping (AnimationManifestSettingsRow) -> Void = { _ in },
        onImportPetPackage: @escaping () -> Void = {}
    ) {
        self.onPreferencesChanged = onPreferencesChanged
        self.onReloadCodexState = onReloadCodexState
        self.onReloadPetPackage = onReloadPetPackage
        self.onResetWindowLayout = onResetWindowLayout
        self.onCopyCurrentStatus = onCopyCurrentStatus
        self.onCopyAssetRecipeJSON = onCopyAssetRecipeJSON
        self.onCopyAtlasPrompt = onCopyAtlasPrompt
        self.onCopyVideoPrompt = onCopyVideoPrompt
        self.onCopySelectedPrompt = onCopySelectedPrompt
        self.onCopyPromptTemplate = onCopyPromptTemplate
        self.onCopyPromptPack = onCopyPromptPack
        self.onOpenPromptTemplates = onOpenPromptTemplates
        self.saveAnimationManifest = saveAnimationManifest
        self.onImportPetPackage = onImportPetPackage
        self.window = NSWindow(
            contentRect: NSRect(x: 240, y: 240, width: 920, height: 680),
            styleMask: [.titled, .closable, .resizable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        configureContent()
        window.center()
    }

    public func update(model: SettingsWindowModel) {
        self.model = model
        store.apply(model: model)
        window.title = Localizer.text(.settingsTitle, language: model.preferences.language)
    }

    public func update(text: String) {
        model.diagnosticText = text
        store.apply(model: model)
    }

    public func show() {
        store.apply(model: model)
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
    }

    private func configureContent() {
        let intents = SettingsWindowIntents(
            updatePreferences: { [weak self] preferences in
                self?.apply(preferences: preferences)
            },
            reloadCodexState: { [weak self] in
                self?.onReloadCodexState()
            },
            reloadPetPackage: { [weak self] in
                self?.onReloadPetPackage()
            },
            resetWindowLayout: { [weak self] in
                self?.onResetWindowLayout()
            },
            copyCurrentStatus: { [weak self] in
                self?.onCopyCurrentStatus()
            },
            copyAssetRecipeJSON: { [weak self] in
                self?.onCopyAssetRecipeJSON()
            },
            copyAtlasPrompt: { [weak self] stateName in
                self?.onCopyAtlasPrompt(stateName)
            },
            copyVideoPrompt: { [weak self] stateName in
                self?.onCopyVideoPrompt(stateName)
            },
            copySelectedPrompt: { [weak self] stateName in
                self?.onCopySelectedPrompt(stateName)
            },
            copyPromptTemplate: { [weak self] in
                self?.onCopyPromptTemplate()
            },
            copyPromptPack: { [weak self] in
                self?.onCopyPromptPack()
            },
            openPromptTemplates: { [weak self] in
                self?.onOpenPromptTemplates()
            },
            saveAnimationManifest: { [weak self] row in
                self?.saveAnimationManifest(row)
            },
            importPetPackage: { [weak self] in
                self?.onImportPetPackage()
            },
            copyDiagnostics: { [weak self] in
                self?.copyDiagnostics()
            },
            chooseCodexHome: { [weak self] in
                self?.chooseCodexHome()
            }
        )
        window.contentView = NSHostingView(rootView: SettingsRootView(store: store, intents: intents))
        store.apply(model: model)
    }

    private func apply(preferences: OverlayPreferences) {
        model.preferences = preferences
        store.apply(model: model)
        window.title = Localizer.text(.settingsTitle, language: preferences.language)
        onPreferencesChanged(preferences)
    }

    private func copyDiagnostics() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(model.diagnosticText, forType: .string)
        model.reloadStatusText = Localizer.text(.copyDiagnostics, language: model.preferences.language)
        store.apply(model: model)
    }

    private func chooseCodexHome() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = Localizer.text(.chooseFolder, language: model.preferences.language)
        if panel.runModal() == .OK, let url = panel.url {
            var preferences = model.preferences
            preferences.codexHomePath = url.path
            apply(preferences: preferences)
        }
    }
}

@MainActor
private final class SettingsWindowViewStore: ObservableObject {
    @Published var model = SettingsWindowModel(preferences: .default, pets: [], diagnosticText: "")
    @Published var selectedPage: SettingsPage = .overview
    @Published var pollIntervalText = "1.0"
    @Published var pollIntervalError: String?
    @Published var codexHomeText = ""
    @Published var isCodexHomeDirty = false
    @Published var selectedPromptState = ""
    @Published var selectedAnimationState = ""

    func apply(model: SettingsWindowModel) {
        self.model = model
        self.pollIntervalText = Self.intervalText(model.preferences.pollIntervalSeconds)
        self.pollIntervalError = nil
        if !isCodexHomeDirty {
            self.codexHomeText = model.preferences.codexHomePath ?? ""
        }
        if model.assetPromptStateRows.isEmpty {
            selectedPromptState = ""
        } else if !model.assetPromptStateRows.contains(where: { $0.stateName == selectedPromptState }) {
            selectedPromptState = model.assetPromptStateRows.first?.stateName ?? ""
        }
        if model.animationManifestRows.isEmpty {
            selectedAnimationState = ""
            return
        }
        let firstState = model.animationManifestRows.first!.state
        if model.animationManifestRows.contains(where: { $0.state.rawValue == selectedAnimationState }) {
            return
        }
        selectedAnimationState = firstState.rawValue
    }

    private static func intervalText(_ value: Double) -> String {
        value.rounded() == value ? String(Int(value)) : String(value)
    }
}

private struct SettingsWindowIntents {
    var updatePreferences: (OverlayPreferences) -> Void
    var reloadCodexState: () -> Void
    var reloadPetPackage: () -> Void
    var resetWindowLayout: () -> Void
    var copyCurrentStatus: () -> Void
    var copyAssetRecipeJSON: () -> Void
    var copyAtlasPrompt: (String?) -> Void
    var copyVideoPrompt: (String?) -> Void
    var copySelectedPrompt: (String?) -> Void
    var copyPromptTemplate: () -> Void
    var copyPromptPack: () -> Void
    var openPromptTemplates: () -> Void
    var saveAnimationManifest: (AnimationManifestSettingsRow) -> Void
    var importPetPackage: () -> Void
    var copyDiagnostics: () -> Void
    var chooseCodexHome: () -> Void
}

private enum SettingsPage: String, CaseIterable, Identifiable {
    case overview
    case appearance
    case codex
    case pets
    case assetStudio
    case diagnostics

    var id: String { rawValue }

    func title(language: AppLanguage) -> String {
        switch self {
        case .overview:
            return Localizer.text(.settingsOverview, language: language)
        case .appearance:
            return Localizer.text(.settingsAppearance, language: language)
        case .codex:
            return Localizer.text(.settingsCodexConnection, language: language)
        case .pets:
            return Localizer.text(.settingsPetsAndAssets, language: language)
        case .assetStudio:
            return Localizer.text(.assetPromptStudio, language: language)
        case .diagnostics:
            return Localizer.text(.settingsDiagnostics, language: language)
        }
    }

    var symbolName: String {
        switch self {
        case .overview:
            return "gauge.medium"
        case .appearance:
            return "macwindow"
        case .codex:
            return "point.3.connected.trianglepath.dotted"
        case .assetStudio:
            return "wand.and.stars"
        case .pets:
            return "sparkles.rectangle.stack"
        case .diagnostics:
            return "stethoscope"
        }
    }
}

private struct SettingsRootView: View {
    @ObservedObject var store: SettingsWindowViewStore
    let intents: SettingsWindowIntents

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider()
            content
        }
        .frame(minWidth: 840, minHeight: 600)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(Localizer.text(.settingsTitle, language: language))
                .font(.system(size: 17, weight: .semibold))
                .padding(.horizontal, 14)
                .padding(.top, 16)
                .padding(.bottom, 6)

            ForEach(SettingsPage.allCases) { page in
                SidebarButton(
                    title: page.title(language: language),
                    symbolName: page.symbolName,
                    isSelected: store.selectedPage == page
                ) {
                    store.selectedPage = page
                }
            }

            Spacer()

            if !store.model.reloadStatusText.isEmpty {
                Label(store.model.reloadStatusText, systemImage: "checkmark.circle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
                    .padding(12)
            }
        }
        .frame(width: 210)
        .background(Color(nsColor: .controlBackgroundColor))
    }

    @ViewBuilder
    private var content: some View {
        switch store.selectedPage {
        case .overview:
            OverviewSettingsPage(store: store, intents: intents)
        case .appearance:
            AppearanceSettingsPage(store: store, intents: intents)
        case .codex:
            CodexConnectionSettingsPage(store: store, intents: intents)
        case .pets:
            PetsAndAssetsSettingsPage(store: store, intents: intents)
        case .assetStudio:
            AssetPromptStudioSettingsPage(store: store, intents: intents)
        case .diagnostics:
            DiagnosticsSettingsPage(store: store, intents: intents)
        }
    }

    private var language: AppLanguage {
        store.model.preferences.language
    }
}

private struct SidebarButton: View {
    let title: String
    let symbolName: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: symbolName)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(isSelected ? Color.accentColor.opacity(0.16) : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .foregroundStyle(isSelected ? Color.accentColor : Color.primary)
        .padding(.horizontal, 8)
    }
}

private struct OverviewSettingsPage: View {
    @ObservedObject var store: SettingsWindowViewStore
    let intents: SettingsWindowIntents

    var body: some View {
        SettingsPageScroll(
            title: Localizer.text(.settingsOverview, language: language),
            subtitle: Localizer.text(.settingsOverviewSubtitle, language: language)
        ) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 240), spacing: 12)], spacing: 12) {
                StatusCard(
                    title: Localizer.text(.currentActivity, language: language),
                    value: store.model.activityHeadline,
                    detail: store.model.activityDetail,
                    symbolName: "waveform.path.ecg",
                    tint: .accentColor
                )
                StatusCard(
                    title: Localizer.text(.connection, language: language),
                    value: connectionTitle,
                    detail: store.model.diagnosticsSummary.codexHome,
                    symbolName: connectionHealthy ? "checkmark.seal.fill" : "exclamationmark.triangle.fill",
                    tint: connectionHealthy ? .green : .orange
                )
                StatusCard(
                    title: Localizer.text(.currentPet, language: language),
                    value: store.model.selectedPetName,
                    detail: store.model.petHealthSummary,
                    symbolName: "pawprint.circle.fill",
                    tint: .indigo
                )
            }

            SettingsGroup(title: Localizer.text(.commonActions, language: language), symbolName: "bolt.fill") {
                ActionGrid {
                    SettingsActionButton(
                        title: Localizer.text(.reloadCodexState, language: language),
                        symbolName: "arrow.clockwise",
                        action: intents.reloadCodexState
                    )
                    SettingsActionButton(
                        title: Localizer.text(.reloadPetPackage, language: language),
                        symbolName: "shippingbox.and.arrow.backward",
                        action: intents.reloadPetPackage
                    )
                    SettingsActionButton(
                        title: Localizer.text(.resetWindowLayout, language: language),
                        symbolName: "rectangle.on.rectangle.angled",
                        action: intents.resetWindowLayout
                    )
                    SettingsActionButton(
                        title: Localizer.text(.copyCurrentStatus, language: language),
                        symbolName: "text.badge.checkmark",
                        action: intents.copyCurrentStatus
                    )
                    SettingsActionButton(
                        title: Localizer.text(.copyDiagnostics, language: language),
                        symbolName: "doc.on.doc",
                        action: intents.copyDiagnostics
                    )
                }
            }

            SettingsGroup(title: Localizer.text(.recentActivity, language: language), symbolName: "list.bullet.rectangle") {
                ReadableTextBlock(
                    text: store.model.recentActivityText,
                    language: language
                )
            }
        }
    }

    private var language: AppLanguage {
        store.model.preferences.language
    }

    private var connectionHealthy: Bool {
        store.model.diagnosticsSummary.databasePath != "n/a" || store.model.diagnosticsSummary.rolloutPath != "n/a"
    }

    private var connectionTitle: String {
        Localizer.text(connectionHealthy ? .connectionHealthy : .connectionNeedsAttention, language: language)
    }

}

private struct AppearanceSettingsPage: View {
    @ObservedObject var store: SettingsWindowViewStore
    let intents: SettingsWindowIntents

    var body: some View {
        SettingsPageScroll(
            title: Localizer.text(.settingsAppearance, language: language),
            subtitle: Localizer.text(.appearanceSubtitle, language: language)
        ) {
            ToggleCard(
                title: Localizer.text(.alwaysOnTop, language: language),
                detail: Localizer.text(.alwaysOnTopDetail, language: language),
                symbolName: "pin.fill",
                isOn: binding(\.alwaysOnTop)
            )
            ToggleCard(
                title: Localizer.text(.clickThrough, language: language),
                detail: Localizer.text(.clickThroughWarning, language: language),
                symbolName: "cursorarrow.motionlines",
                isOn: binding(\.isClickThrough),
                tint: .orange
            )
            ToggleCard(
                title: Localizer.text(.lockAspectRatio, language: language),
                detail: Localizer.text(.lockAspectRatioDetail, language: language),
                symbolName: "aspectratio",
                isOn: binding(\.lockAspectRatio)
            )
            ToggleCard(
                title: Localizer.text(.showStatusBubble, language: language),
                detail: Localizer.text(.showStatusBubbleDetail, language: language),
                symbolName: "text.bubble.fill",
                isOn: binding(\.showStatusBubble)
            )
            SettingsGroup(title: Localizer.text(.statusBubblePlacement, language: language), symbolName: "bubble.left.and.bubble.right.fill") {
                Picker(Localizer.text(.statusBubblePlacement, language: language), selection: statusBubblePlacementBinding) {
                    Text(Localizer.text(.statusBubbleTop, language: language)).tag(StatusBubblePlacement.top)
                    Text(Localizer.text(.statusBubbleLeft, language: language)).tag(StatusBubblePlacement.left)
                    Text(Localizer.text(.statusBubbleBottom, language: language)).tag(StatusBubblePlacement.bottom)
                }
                .pickerStyle(.segmented)
            }
            SettingsGroup(title: Localizer.text(.petHorizontalAlignment, language: language), symbolName: "align.horizontal.left.fill") {
                Picker(Localizer.text(.petHorizontalAlignment, language: language), selection: petHorizontalAlignmentBinding) {
                    Text(Localizer.text(.petAlignLeft, language: language)).tag(PetHorizontalAlignment.left)
                    Text(Localizer.text(.petAlignRight, language: language)).tag(PetHorizontalAlignment.right)
                }
                .pickerStyle(.segmented)
            }
            SliderCard(
                title: Localizer.text(.liveStatusPanelSize, language: language),
                detail: Localizer.text(.liveStatusPanelSizeDetail, language: language),
                symbolName: "rectangle.compress.vertical",
                value: taskPanelScaleBinding,
                range: OverlayPreferences.minimumTaskPanelScale...OverlayPreferences.maximumTaskPanelScale,
                step: 0.02,
                formattedValue: "\(Int((store.model.preferences.taskPanelScale * 100).rounded()))%"
            )
            SliderCard(
                title: Localizer.text(.animationContentScale, language: language),
                detail: Localizer.text(.animationContentScaleDetail, language: language),
                symbolName: "arrow.up.left.and.arrow.down.right.circle",
                value: animationContentScaleBinding,
                range: OverlayPreferences.minimumAnimationContentScale...OverlayPreferences.maximumAnimationContentScale,
                step: 0.02,
                formattedValue: "\(Int((store.model.preferences.animationContentScale * 100).rounded()))%"
            )
            ToggleCard(
                title: Localizer.text(.showResizeHandle, language: language),
                detail: Localizer.text(.showResizeHandleDetail, language: language),
                symbolName: "arrow.up.left.and.arrow.down.right",
                isOn: binding(\.showResizeHandle)
            )
        }
    }

    private var language: AppLanguage {
        store.model.preferences.language
    }

    private func binding(_ keyPath: WritableKeyPath<OverlayPreferences, Bool>) -> Binding<Bool> {
        Binding(
            get: { store.model.preferences[keyPath: keyPath] },
            set: { newValue in
                var preferences = store.model.preferences
                preferences[keyPath: keyPath] = newValue
                intents.updatePreferences(preferences)
            }
        )
    }

    private var statusBubblePlacementBinding: Binding<StatusBubblePlacement> {
        Binding(
            get: { store.model.preferences.statusBubblePlacement },
            set: { value in
                var preferences = store.model.preferences
                preferences.statusBubblePlacement = value
                intents.updatePreferences(preferences)
            }
        )
    }

    private var petHorizontalAlignmentBinding: Binding<PetHorizontalAlignment> {
        Binding(
            get: { store.model.preferences.petHorizontalAlignment },
            set: { value in
                var preferences = store.model.preferences
                preferences.petHorizontalAlignment = value
                intents.updatePreferences(preferences)
            }
        )
    }

    private var taskPanelScaleBinding: Binding<Double> {
        Binding(
            get: { store.model.preferences.taskPanelScale },
            set: { value in
                var preferences = store.model.preferences
                preferences.taskPanelScale = OverlayPreferences.clampedTaskPanelScale(value)
                intents.updatePreferences(preferences)
            }
        )
    }

    private var animationContentScaleBinding: Binding<Double> {
        Binding(
            get: { store.model.preferences.animationContentScale },
            set: { value in
                var preferences = store.model.preferences
                preferences.animationContentScale = OverlayPreferences.clampedAnimationContentScale(value)
                intents.updatePreferences(preferences)
            }
        )
    }
}

private struct CodexConnectionSettingsPage: View {
    @ObservedObject var store: SettingsWindowViewStore
    let intents: SettingsWindowIntents

    var body: some View {
        SettingsPageScroll(
            title: Localizer.text(.settingsCodexConnection, language: language),
            subtitle: Localizer.text(.codexConnectionSubtitle, language: language)
        ) {
            SettingsGroup(title: Localizer.text(.general, language: language), symbolName: "slider.horizontal.3") {
                Picker(Localizer.text(.language, language: language), selection: languageBinding) {
                    Text("中文").tag(AppLanguage.zhHans)
                    Text("English").tag(AppLanguage.en)
                }
                .pickerStyle(.segmented)

                ToggleCard(
                    title: Localizer.text(.enableShellIntegration, language: language),
                    detail: Localizer.text(.enableShellIntegrationDetail, language: language),
                    symbolName: "terminal.fill",
                    isOn: shellIntegrationBinding
                )
            }

            SettingsGroup(title: Localizer.text(.codexHome, language: language), symbolName: "folder.fill") {
                HStack(spacing: 10) {
                    TextField(
                        Localizer.text(.pathNotSet, language: language),
                        text: codexHomeBinding
                    )
                    .textFieldStyle(.roundedBorder)
                    Button(Localizer.text(.apply, language: language), action: commitCodexHome)
                    Button {
                        store.isCodexHomeDirty = false
                        intents.chooseCodexHome()
                    } label: {
                        Label(Localizer.text(.chooseFolder, language: language), systemImage: "folder.badge.gearshape")
                    }
                }
                PathStatusRow(path: store.model.preferences.codexHomePath, fallback: store.model.diagnosticsSummary.codexHome)
            }

            SettingsGroup(title: Localizer.text(.pollInterval, language: language), symbolName: "timer") {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    TextField(Localizer.text(.pollInterval, language: language), text: $store.pollIntervalText)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 120)
                        .onSubmit(commitPollInterval)
                    Text(Localizer.text(.seconds, language: language))
                        .foregroundStyle(.secondary)
                    Button(Localizer.text(.apply, language: language), action: commitPollInterval)
                }
                if let error = store.pollIntervalError {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
        }
    }

    private var language: AppLanguage {
        store.model.preferences.language
    }

    private var languageBinding: Binding<AppLanguage> {
        Binding(
            get: { store.model.preferences.language },
            set: { value in
                var preferences = store.model.preferences
                preferences.language = value
                intents.updatePreferences(preferences)
            }
        )
    }

    private var shellIntegrationBinding: Binding<Bool> {
        Binding(
            get: { store.model.preferences.enableShellIntegration },
            set: { value in
                var preferences = store.model.preferences
                preferences.enableShellIntegration = value
                intents.updatePreferences(preferences)
            }
        )
    }

    private var codexHomeBinding: Binding<String> {
        Binding(
            get: { store.codexHomeText },
            set: { value in
                store.codexHomeText = value
                store.isCodexHomeDirty = true
            }
        )
    }

    private func commitCodexHome() {
        var preferences = store.model.preferences
        let value = store.codexHomeText.trimmingCharacters(in: .whitespacesAndNewlines)
        preferences.codexHomePath = value.isEmpty ? nil : value
        store.isCodexHomeDirty = false
        intents.updatePreferences(preferences)
    }

    private func commitPollInterval() {
        guard let interval = Double(store.pollIntervalText), interval > 0 else {
            store.pollIntervalError = Localizer.text(.invalidPollInterval, language: language)
            store.pollIntervalText = store.model.preferences.pollIntervalSeconds.rounded() == store.model.preferences.pollIntervalSeconds
                ? String(Int(store.model.preferences.pollIntervalSeconds))
                : String(store.model.preferences.pollIntervalSeconds)
            return
        }
        store.pollIntervalError = nil
        var preferences = store.model.preferences
        preferences.pollIntervalSeconds = interval
        intents.updatePreferences(preferences)
    }
}

private struct PromptFieldHeader: View {
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.primary)
            Text(detail)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct PromptTextField: View {
    let row: AssetPromptFieldRow
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            PromptFieldHeader(title: row.title, detail: row.detail)
            TextField(row.mockValue, text: $text)
                .textFieldStyle(.roundedBorder)
                .accessibilityLabel(row.title)
                .help(row.detail)
        }
    }
}

private struct PromptTextEditor: View {
    let row: AssetPromptFieldRow
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            PromptFieldHeader(title: row.title, detail: row.detail)
            TextEditor(text: $text)
                .frame(minHeight: 100)
                .padding(8)
                .background(Color(nsColor: .textBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .accessibilityLabel(row.title)
                .help(row.detail)
        }
    }
}

private struct AssetPromptStudioSettingsPage: View {
    @ObservedObject var store: SettingsWindowViewStore
    let intents: SettingsWindowIntents

    var body: some View {
        SettingsPageScroll(
            title: Localizer.text(.assetPromptStudio, language: language),
            subtitle: Localizer.text(.assetPromptStudioSubtitle, language: language)
        ) {
            SettingsGroup(title: Localizer.text(.promptTarget, language: language), symbolName: "wand.and.stars") {
                let target = controlRow(.promptTarget)
                PromptFieldHeader(title: target.title, detail: target.detail)
                Picker(target.title, selection: selectedKindBinding) {
                    Text(Localizer.text(.atlasImageSequence, language: language)).tag(PetAssetPromptKind.atlasImageSequence)
                    Text(Localizer.text(.loopingVideo, language: language)).tag(PetAssetPromptKind.loopingVideo)
                }
                .pickerStyle(.segmented)
                .help(target.detail)

                let promptLanguage = controlRow(.promptLanguage)
                PromptFieldHeader(title: promptLanguage.title, detail: promptLanguage.detail)
                Picker(promptLanguage.title, selection: selectedLanguageBinding) {
                    Text("中文").tag(PetAssetPromptLanguage.zhHans)
                    Text("English").tag(PetAssetPromptLanguage.en)
                }
                .pickerStyle(.segmented)
                .help(promptLanguage.detail)

                let promptState = controlRow(.promptState)
                PromptFieldHeader(title: promptState.title, detail: promptState.detail)
                Picker(promptState.title, selection: selectedPromptStateBinding) {
                    ForEach(store.model.assetPromptStateRows) { row in
                        Text(row.stateName).tag(row.stateName)
                    }
                }
                .pickerStyle(.menu)
                .help(promptState.detail)

                if let row = selectedPromptStateRow {
                    Text("\(row.motion) / \(row.durationSeconds)s / loop: \(row.loop ? "yes" : "no")")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Button {
                    applyChineseMockPromptFields()
                } label: {
                    Label(
                        Localizer.text(.fillChineseMockPrompt, language: language),
                        systemImage: "text.badge.checkmark"
                    )
                }
                .buttonStyle(.bordered)

                PromptTextField(
                    row: fieldRow(.characterDescription),
                    text: characterDescriptionBinding
                )

                PromptTextField(
                    row: fieldRow(.styleGuide),
                    text: styleGuideBinding
                )

                PromptTextField(
                    row: fieldRow(.backgroundColor),
                    text: backgroundColorBinding
                )
                .textCase(.uppercase)

                PromptTextField(
                    row: fieldRow(.outputCanvas),
                    text: outputCanvasBinding
                )

                PromptTextEditor(
                    row: fieldRow(.negativePrompt),
                    text: negativePromptBinding
                )
            }

            SettingsGroup(
                title: Localizer.text(.animationStatePromptGuides, language: language),
                symbolName: "list.bullet.rectangle"
            ) {
                ForEach(fieldGuideRows, id: \.name) { state in
                    VStack(alignment: .leading, spacing: 6) {
                        Text("State: \(state.name)")
                            .font(.caption.weight(.semibold))
                        Text("Motion: \(state.motion)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text("Duration: \(state.durationSeconds) seconds / Loop: \(state.loop ? "yes" : "no")")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text("Background: #\(store.model.assetPromptDraft.backgroundColor)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .padding(10)
                    .background(Color(nsColor: .textBackgroundColor))
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
            }

            SettingsGroup(title: Localizer.text(.selectedPromptPreview, language: language), symbolName: "text.alignleft") {
                ReadableTextBlock(text: selectedPromptText, language: language)
            }

            SettingsGroup(title: Localizer.text(.copySelectedPrompt, language: language), symbolName: "square.and.arrow.up") {
                ActionGrid {
                    SettingsActionButton(
                        title: Localizer.text(.copySelectedPrompt, language: language),
                        symbolName: "doc.on.doc",
                        action: { intents.copySelectedPrompt(selectedPromptStateName) }
                    )
                    SettingsActionButton(
                        title: Localizer.text(.copyAtlasPrompt, language: language),
                        symbolName: "photo.on.rectangle",
                        action: { intents.copyAtlasPrompt(selectedPromptStateName) }
                    )
                    SettingsActionButton(
                        title: Localizer.text(.copyVideoPrompt, language: language),
                        symbolName: "film",
                        action: { intents.copyVideoPrompt(selectedPromptStateName) }
                    )
                    SettingsActionButton(
                        title: Localizer.text(.copyAssetRecipeJSON, language: language),
                        symbolName: "curlybraces.square",
                        action: intents.copyAssetRecipeJSON
                    )
                    SettingsActionButton(
                        title: Localizer.text(.openPromptTemplates, language: language),
                        symbolName: "folder",
                        action: intents.openPromptTemplates
                    )
                    SettingsActionButton(
                        title: Localizer.text(.copyPromptTemplate, language: language),
                        symbolName: "doc.text",
                        action: intents.copyPromptTemplate
                    )
                    SettingsActionButton(
                        title: Localizer.text(.copyPromptPack, language: language),
                        symbolName: "doc.on.doc",
                        action: intents.copyPromptPack
                    )
                    SettingsActionButton(
                        title: Localizer.text(.importPetPackage, language: language),
                        symbolName: "square.and.arrow.down",
                        action: intents.importPetPackage
                    )
                }
            }

            SettingsGroup(title: Localizer.text(.animationStateSettings, language: language), symbolName: "rectangle.3.group") {
                ForEach(store.model.animationManifestRows) { row in
                    HStack(alignment: .top, spacing: 10) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(row.displayStateName).font(.caption.weight(.semibold))
                            Text("Type: \(readableAnimationType(row.type))").font(.caption2).foregroundStyle(.secondary)
                            Text("File: \(row.file)").font(.caption2).foregroundStyle(.secondary)
                            Text("fps: \(String(format: "%.1f", row.fps))").font(.caption2).foregroundStyle(.secondary)
                            Text("Loop: \(row.loopMode.rawValue)").font(.caption2).foregroundStyle(.secondary)
                            Text("Scale: \(row.scaleMode.rawValue)").font(.caption2).foregroundStyle(.secondary)
                            Text("Atlas: \(row.columns)x\(row.rows) @ \(row.cellWidth)x\(row.cellHeight)")
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(row.sourceDescription)
                            .font(.caption2)
                            .foregroundStyle(row.isFallback ? .orange : .secondary)
                            .lineLimit(2)
                            .multilineTextAlignment(.trailing)
                    }
                    .padding(10)
                    .background(Color(nsColor: .textBackgroundColor))
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
            }

            SettingsGroup(title: Localizer.text(.animationStateSettings, language: language), symbolName: "slider.horizontal.3") {
                if store.model.animationManifestRows.isEmpty {
                    Text(language == .zhHans ? "未找到可编辑的状态配置。" : "No animation states available.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Picker("State", selection: selectedStateBinding) {
                        ForEach(store.model.animationManifestRows) { row in
                            Text(row.displayStateName).tag(row.state)
                        }
                    }
                    .pickerStyle(.menu)

                    Picker("Type", selection: selectedManifestTypeBinding) {
                        Text("Spritesheet").tag(AnimationKind.spritesheet)
                        Text("Frame Sequence").tag(AnimationKind.frameSequence)
                        Text("Video Loop").tag(AnimationKind.videoLoop)
                        Text("Placeholder").tag(AnimationKind.placeholder)
                    }

                    HStack {
                        Text("File")
                        TextField("", text: selectedManifestFileBinding)
                    }
                    .disabled(!selectedManifestFileEditingEnabled)

                    HStack {
                        Text("FPS")
                        TextField("", value: selectedManifestFPSBinding, format: .number)
                            .textFieldStyle(.roundedBorder)
                    }
                    .disabled(!selectedManifestFPSEditingEnabled)

                    HStack {
                        Text("Loop Mode")
                        Picker("", selection: selectedManifestLoopModeBinding) {
                            Text("Loop").tag(LoopMode.loop)
                            Text("Crossfade").tag(LoopMode.crossfade)
                            Text("PingPong").tag(LoopMode.pingPong)
                            Text("Hold Last Frame").tag(LoopMode.holdLastFrame)
                        }
                        .pickerStyle(.menu)
                    }
                    .disabled(!selectedManifestLoopModeEnabled)

                    HStack {
                        Text("Crossfade (ms)")
                        TextField("", value: selectedManifestCrossfadeBinding, format: .number)
                            .textFieldStyle(.roundedBorder)
                    }
                    .disabled(!selectedManifestCrossfadeEnabled)

                    HStack {
                        Text("Scale Mode")
                        Picker("", selection: selectedManifestScaleBinding) {
                            Text("Fit").tag(ScaleMode.fit)
                            Text("Fill").tag(ScaleMode.fill)
                            Text("Center").tag(ScaleMode.center)
                        }
                        .pickerStyle(.menu)
                    }
                    .disabled(!selectedManifestScaleModeEnabled)

                    HStack {
                        Text("Columns")
                        TextField("", value: selectedManifestColumnsBinding, format: .number)
                            .textFieldStyle(.roundedBorder)
                    }
                    .disabled(!selectedManifestGeometryEnabled)

                    HStack {
                        Text("Rows")
                        TextField("", value: selectedManifestRowsBinding, format: .number)
                            .textFieldStyle(.roundedBorder)
                    }
                    .disabled(!selectedManifestGeometryEnabled)

                    HStack {
                        Text("Cell Width")
                        TextField("", value: selectedManifestCellWidthBinding, format: .number)
                            .textFieldStyle(.roundedBorder)
                    }
                    .disabled(!selectedManifestGeometryEnabled)

                    HStack {
                        Text("Cell Height")
                        TextField("", value: selectedManifestCellHeightBinding, format: .number)
                            .textFieldStyle(.roundedBorder)
                    }
                    .disabled(!selectedManifestGeometryEnabled)

                    Button(Localizer.text(.saveStateManifest, language: language)) {
                        intents.saveAnimationManifest(selectedManifestBinding.wrappedValue)
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
    }

    private var language: AppLanguage {
        store.model.preferences.language
    }

    private var selectedPromptStateName: String? {
        if store.model.assetPromptStateRows.contains(where: { $0.stateName == store.selectedPromptState }) {
            return store.selectedPromptState
        }
        return store.model.assetPromptStateRows.first?.stateName
    }

    private var selectedPromptStateRow: PetAssetStatePromptRow? {
        guard let selectedPromptStateName else { return nil }
        return store.model.assetPromptStateRows.first { $0.stateName == selectedPromptStateName }
    }

    private var selectedPromptText: String {
        store.model.assetPromptStudio.composedPromptText(
            for: selectedPromptStateName,
            kind: store.model.assetPromptDraft.selectedKind
        )
    }

    private func controlRow(_ id: AssetPromptControlID) -> AssetPromptControlRow {
        store.model.assetPromptControlRows.first { $0.id == id }
        ?? AssetPromptControlRow(id: id, title: id.rawValue, detail: "")
    }

    private func fieldRow(_ id: AssetPromptDraftFieldID) -> AssetPromptFieldRow {
        store.model.assetPromptFieldRows.first { $0.id == id }
        ?? AssetPromptFieldRow(
            id: id,
            title: id.rawValue,
            detail: "",
            value: "",
            mockValue: "",
            isMultiline: false
        )
    }

    private func updateAssetPromptPreferences(_ update: (inout PetAssetPromptDraft) -> Void) {
        var preferences = store.model.preferences
        var draft = preferences.assetPromptPreferences.promptDraft
        update(&draft)
        preferences.assetPromptPreferences.promptDraft = draft
        intents.updatePreferences(preferences)
    }

    private func applyChineseMockPromptFields() {
        var preferences = store.model.preferences
        preferences.assetPromptPreferences.applyChineseMockPromptFields()
        intents.updatePreferences(preferences)
    }

    private var selectedPromptStateBinding: Binding<String> {
        Binding(
            get: { selectedPromptStateName ?? "" },
            set: { value in
                store.selectedPromptState = value
            }
        )
    }

    private var selectedKindBinding: Binding<PetAssetPromptKind> {
        Binding(
            get: { store.model.assetPromptDraft.selectedKind },
            set: { value in
                updateAssetPromptPreferences { draft in
                    draft.selectedKind = value
                }
            }
        )
    }

    private var selectedLanguageBinding: Binding<PetAssetPromptLanguage> {
        Binding(
            get: { store.model.assetPromptDraft.language },
            set: { value in
                updateAssetPromptPreferences { draft in
                    draft.language = value
                }
            }
        )
    }

    private var characterDescriptionBinding: Binding<String> {
        Binding(
            get: { store.model.assetPromptDraft.characterDescription },
            set: { value in
                updateAssetPromptPreferences { draft in
                    draft.characterDescription = value
                }
            }
        )
    }

    private var styleGuideBinding: Binding<String> {
        Binding(
            get: { store.model.assetPromptDraft.styleGuide },
            set: { value in
                updateAssetPromptPreferences { draft in
                    draft.styleGuide = value
                }
            }
        )
    }

    private var backgroundColorBinding: Binding<String> {
        Binding(
            get: { store.model.assetPromptDraft.backgroundColor },
            set: { value in
                updateAssetPromptPreferences { draft in
                    draft.backgroundColor = value
                }
            }
        )
    }

    private var outputCanvasBinding: Binding<String> {
        Binding(
            get: { store.model.assetPromptDraft.outputCanvas },
            set: { value in
                updateAssetPromptPreferences { draft in
                    draft.outputCanvas = value
                }
            }
        )
    }

    private var negativePromptBinding: Binding<String> {
        Binding(
            get: { store.model.assetPromptDraft.negativePrompt },
            set: { value in
                updateAssetPromptPreferences { draft in
                    draft.negativePrompt = value
                }
            }
        )
    }

    private var fieldGuideRows: [PetAssetStateRecipe] {
        store.model.assetPromptStudio.recipe.states
    }

    private var selectedStateBinding: Binding<NormalizedPetState> {
        Binding(
            get: {
                store.model.animationManifestRows
                    .first(where: { $0.state.rawValue == store.selectedAnimationState })?
                    .state
                ?? store.model.animationManifestRows.first?.state
                ?? .idle
            },
            set: { newValue in
                store.selectedAnimationState = newValue.rawValue
            }
        )
    }

    private var selectedManifestBinding: Binding<AnimationManifestSettingsRow> {
        Binding(
            get: {
                selectedManifest()
            },
            set: { newValue in
                guard let index = store.model.animationManifestRows.firstIndex(where: { $0.state == newValue.state }) else {
                    return
                }
                store.model.animationManifestRows[index] = newValue
            }
        )
    }

    private var selectedManifestType: AnimationKind {
        selectedManifestBinding.wrappedValue.type
    }

    private var selectedManifestFileEditingEnabled: Bool {
        selectedManifestBinding.wrappedValue.type != .placeholder
    }

    private var selectedManifestFPSEditingEnabled: Bool {
        selectedManifestType == .spritesheet || selectedManifestType == .frameSequence
    }

    private var selectedManifestLoopModeEnabled: Bool {
        selectedManifestType == .frameSequence || selectedManifestType == .videoLoop
    }

    private var selectedManifestCrossfadeEnabled: Bool {
        selectedManifestType == .videoLoop
    }

    private var selectedManifestScaleModeEnabled: Bool {
        selectedManifestType != .placeholder
    }

    private var selectedManifestGeometryEnabled: Bool {
        selectedManifestType == .spritesheet
    }

    private var selectedManifestTypeBinding: Binding<AnimationKind> {
        Binding(
            get: { selectedManifestBinding.wrappedValue.type },
            set: { newValue in
                var next = selectedManifestBinding.wrappedValue
                next.type = newValue
                selectedManifestBinding.wrappedValue = next
            }
        )
    }

    private var selectedManifestFileBinding: Binding<String> {
        Binding(
            get: { selectedManifestBinding.wrappedValue.file },
            set: { value in
                var next = selectedManifestBinding.wrappedValue
                next.file = value
                selectedManifestBinding.wrappedValue = next
            }
        )
    }

    private var selectedManifestFPSBinding: Binding<Double> {
        Binding(
            get: { selectedManifestBinding.wrappedValue.fps },
            set: { value in
                var next = selectedManifestBinding.wrappedValue
                next.fps = max(1, value)
                selectedManifestBinding.wrappedValue = next
            }
        )
    }

    private var selectedManifestLoopModeBinding: Binding<LoopMode> {
        Binding(
            get: { selectedManifestBinding.wrappedValue.loopMode },
            set: { value in
                var next = selectedManifestBinding.wrappedValue
                next.loopMode = value
                selectedManifestBinding.wrappedValue = next
            }
        )
    }

    private var selectedManifestCrossfadeBinding: Binding<Int> {
        Binding(
            get: { selectedManifestBinding.wrappedValue.crossfadeDurationMs },
            set: { value in
                var next = selectedManifestBinding.wrappedValue
                next.crossfadeDurationMs = max(0, value)
                selectedManifestBinding.wrappedValue = next
            }
        )
    }

    private var selectedManifestScaleBinding: Binding<ScaleMode> {
        Binding(
            get: { selectedManifestBinding.wrappedValue.scaleMode },
            set: { value in
                var next = selectedManifestBinding.wrappedValue
                next.scaleMode = value
                selectedManifestBinding.wrappedValue = next
            }
        )
    }

    private var selectedManifestColumnsBinding: Binding<Int> {
        Binding(
            get: { selectedManifestBinding.wrappedValue.columns },
            set: { value in
                var next = selectedManifestBinding.wrappedValue
                next.columns = max(1, value)
                selectedManifestBinding.wrappedValue = next
            }
        )
    }

    private var selectedManifestRowsBinding: Binding<Int> {
        Binding(
            get: { selectedManifestBinding.wrappedValue.rows },
            set: { value in
                var next = selectedManifestBinding.wrappedValue
                next.rows = max(1, value)
                selectedManifestBinding.wrappedValue = next
            }
        )
    }

    private var selectedManifestCellWidthBinding: Binding<Int> {
        Binding(
            get: { selectedManifestBinding.wrappedValue.cellWidth },
            set: { value in
                var next = selectedManifestBinding.wrappedValue
                next.cellWidth = max(1, value)
                selectedManifestBinding.wrappedValue = next
            }
        )
    }

    private var selectedManifestCellHeightBinding: Binding<Int> {
        Binding(
            get: { selectedManifestBinding.wrappedValue.cellHeight },
            set: { value in
                var next = selectedManifestBinding.wrappedValue
                next.cellHeight = max(1, value)
                selectedManifestBinding.wrappedValue = next
            }
        )
    }

    private func selectedManifest() -> AnimationManifestSettingsRow {
        if let matched = store.model.animationManifestRows
            .first(where: { $0.state.rawValue == store.selectedAnimationState }) {
            return matched
        }
        if let first = store.model.animationManifestRows.first {
            return first
        }
        return AnimationManifestSettingsRow(
            state: .idle,
            displayStateName: "idle",
            type: .placeholder,
            file: "",
            fps: 30,
            loopMode: .loop,
            crossfadeDurationMs: 240,
            scaleMode: .fit,
            columns: 8,
            rows: 9,
            cellWidth: 192,
            cellHeight: 208,
            sourceDescription: "No state-specific manifest",
            isFallback: false
        )
    }

    private func readableAnimationType(_ kind: AnimationKind) -> String {
        switch kind {
        case .spritesheet:
            return "Spritesheet"
        case .frameSequence:
            return "Frame Sequence"
        case .videoLoop:
            return "Video Loop"
        case .placeholder:
            return "Placeholder"
        }
    }
}

private struct PetsAndAssetsSettingsPage: View {
    @ObservedObject var store: SettingsWindowViewStore
    let intents: SettingsWindowIntents

    var body: some View {
        SettingsPageScroll(
            title: Localizer.text(.settingsPetsAndAssets, language: language),
            subtitle: Localizer.text(.petsAndAssetsSubtitle, language: language)
        ) {
            SettingsGroup(title: Localizer.text(.selectedPet, language: language), symbolName: "sparkles") {
                PetChoiceRow(
                    title: store.model.selectedPetEntry == nil ? store.model.selectedPetName : Localizer.text(.noPetSelection, language: language),
                    detail: store.model.petHealthSummary,
                    status: nil,
                    language: language,
                    isSelected: store.model.preferences.selectedPetID == nil
                ) {
                    updateSelectedPet(nil)
                }

                ForEach(store.model.pets, id: \.id) { pet in
                    PetChoiceRow(
                        title: pet.displayName,
                        detail: pet.diagnostic?.message ?? (pet.description.isEmpty ? pet.id : pet.description),
                        status: pet.validationStatus,
                        language: language,
                        isSelected: store.model.preferences.selectedPetID == pet.id
                    ) {
                        updateSelectedPet(pet.id)
                    }
                }
            }

            SettingsGroup(title: Localizer.text(.copySelectedPrompt, language: language), symbolName: "doc.text") {
                Text("当前宠物健康状态")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                ReadableTextBlock(text: store.model.petHealthSummary, language: language)
                SettingsActionButton(
                    title: Localizer.text(.importPetPackage, language: language),
                    symbolName: "square.and.arrow.down",
                    action: intents.importPetPackage
                )
            }
        }
    }

    private var language: AppLanguage {
        store.model.preferences.language
    }

    private func updateSelectedPet(_ id: String?) {
        var preferences = store.model.preferences
        preferences.selectedPetID = id
        intents.updatePreferences(preferences)
    }
}

private struct DiagnosticsSettingsPage: View {
    @ObservedObject var store: SettingsWindowViewStore
    let intents: SettingsWindowIntents

    var body: some View {
        SettingsPageScroll(
            title: Localizer.text(.settingsDiagnostics, language: language),
            subtitle: Localizer.text(.diagnosticsSubtitle, language: language)
        ) {
            SettingsGroup(title: Localizer.text(.sourcePaths, language: language), symbolName: "externaldrive.connected.to.line.below") {
                DiagnosticsGrid(summary: store.model.diagnosticsSummary, language: language)
            }

            SettingsGroup(title: Localizer.text(.workflowShortcuts, language: language), symbolName: "terminal") {
                ReadableTextBlock(text: store.model.workflowText, language: language)
            }

            SettingsGroup(title: Localizer.text(.rawDiagnostics, language: language), symbolName: "doc.plaintext") {
                HStack {
                    Spacer()
                    Button {
                        intents.copyDiagnostics()
                    } label: {
                        Label(Localizer.text(.copyDiagnostics, language: language), systemImage: "doc.on.doc")
                    }
                }
                ReadableTextBlock(text: store.model.diagnosticText, language: language)
            }
        }
    }

    private var language: AppLanguage {
        store.model.preferences.language
    }
}

private struct SettingsPageScroll<Content: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(title)
                        .font(.system(size: 28, weight: .semibold))
                    Text(subtitle)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                .padding(.bottom, 4)

                content
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct SettingsGroup<Content: View>: View {
    let title: String
    let symbolName: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: symbolName)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.primary)
            VStack(alignment: .leading, spacing: 10) {
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(Color(nsColor: .controlBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(Color(nsColor: .separatorColor).opacity(0.7), lineWidth: 1)
            )
        }
    }
}

private struct StatusCard: View {
    let title: String
    let value: String
    let detail: String
    let symbolName: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: symbolName)
                .font(.title2)
                .foregroundStyle(tint)
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 18, weight: .semibold))
                .lineLimit(2)
            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(3)
        }
        .frame(maxWidth: .infinity, minHeight: 130, alignment: .topLeading)
        .padding(14)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(tint.opacity(0.35), lineWidth: 1)
        )
    }
}

private struct ToggleCard: View {
    let title: String
    let detail: String
    let symbolName: String
    @Binding var isOn: Bool
    var tint: Color = .accentColor

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: symbolName)
                .font(.title3)
                .foregroundStyle(tint)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            Toggle("", isOn: $isOn)
                .toggleStyle(.switch)
                .labelsHidden()
        }
        .padding(12)
        .background(Color(nsColor: .textBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

private struct SliderCard: View {
    let title: String
    let detail: String
    let symbolName: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let formattedValue: String
    var tint: Color = .accentColor

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: symbolName)
                .font(.title3)
                .foregroundStyle(tint)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(title)
                        .font(.system(size: 14, weight: .semibold))
                    Spacer()
                    Text(formattedValue)
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Slider(value: $value, in: range, step: step)
            }
        }
        .padding(12)
        .background(Color(nsColor: .textBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

private struct PathStatusRow: View {
    let path: String?
    let fallback: String

    var body: some View {
        Label(path ?? fallback, systemImage: path == nil ? "location.magnifyingglass" : "checkmark.circle")
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(2)
            .truncationMode(.middle)
    }
}

private struct PetChoiceRow: View {
    let title: String
    let detail: String
    let status: PetPackageValidationStatus?
    let language: AppLanguage
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(title)
                            .font(.system(size: 14, weight: .semibold))
                        if let status {
                            PetStatusBadge(status: status, language: language)
                        }
                    }
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                Spacer()
            }
            .padding(12)
            .background(isSelected ? Color.accentColor.opacity(0.12) : Color(nsColor: .textBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(isSelected ? Color.accentColor.opacity(0.4) : Color.clear, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct PetStatusBadge: View {
    let status: PetPackageValidationStatus
    let language: AppLanguage

    var body: some View {
        Text(title)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(color.opacity(0.14))
            .clipShape(Capsule())
    }

    private var title: String {
        switch status {
        case .loadable:
            return Localizer.text(.petStatusLoadable, language: language)
        case .compatible:
            return Localizer.text(.petStatusCompatible, language: language)
        case .broken:
            return Localizer.text(.petStatusBroken, language: language)
        }
    }

    private var color: Color {
        switch status {
        case .loadable:
            return .green
        case .compatible:
            return .orange
        case .broken:
            return .red
        }
    }
}

private struct ActionGrid<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 190), spacing: 10)], spacing: 10) {
            content
        }
    }
}

private struct SettingsActionButton: View {
    let title: String
    let symbolName: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: symbolName)
                .frame(maxWidth: .infinity, minHeight: 34)
        }
        .buttonStyle(.bordered)
    }
}

private struct ReadableTextBlock: View {
    let text: String
    let language: AppLanguage

    var body: some View {
        ScrollView {
            Text(text.isEmpty ? Localizer.text(.unavailableValue, language: language) : text)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.primary)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
        }
        .frame(minHeight: 120)
        .background(Color(nsColor: .textBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

private struct DiagnosticsGrid: View {
    let summary: SettingsDiagnosticsSummary
    let language: AppLanguage

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 10)], spacing: 10) {
            DiagnosticValue(title: Localizer.text(.diagnosticCodexHome, language: language), value: summary.codexHome)
            DiagnosticValue(title: Localizer.text(.diagnosticPackage, language: language), value: summary.packageName)
            DiagnosticValue(title: Localizer.text(.diagnosticSnapshots, language: language), value: summary.snapshotCount)
            DiagnosticValue(title: Localizer.text(.diagnosticState, language: language), value: summary.resolvedState)
            DiagnosticValue(title: Localizer.text(.diagnosticDatabase, language: language), value: summary.databasePath)
            DiagnosticValue(title: Localizer.text(.diagnosticRollout, language: language), value: summary.rolloutPath)
            DiagnosticValue(title: Localizer.text(.diagnosticRepository, language: language), value: summary.repositoryPath)
            DiagnosticValue(title: Localizer.text(.diagnosticPrompt, language: language), value: summary.promptTemplatePath)
        }
    }
}

private struct DiagnosticValue: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.caption.monospaced())
                .lineLimit(2)
                .truncationMode(.middle)
                .textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color(nsColor: .textBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}
