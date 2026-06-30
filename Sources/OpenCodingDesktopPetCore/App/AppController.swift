import AppKit
import Foundation

@MainActor
public final class AppController {
    private let overlayController: OverlayWindowController
    private var statusMenuController: StatusMenuController?
    private lazy var settingsWindowController = SettingsWindowController(
        onPreferencesChanged: { [weak self] preferences in
            self?.apply(preferences: preferences)
        },
        onReloadCodexState: { [weak self] in
            self?.reloadCodexState()
        },
        onReloadPetPackage: { [weak self] in
            self?.reloadPetPackage()
        },
        onResetWindowLayout: { [weak self] in
            self?.resetWindowLayout()
        },
        onCopyCurrentStatus: { [weak self] in
            self?.copyCurrentStatus()
        },
        onCopyAssetRecipeJSON: { [weak self] in
            self?.copyAssetRecipeJSON()
        },
        onCopyAtlasPrompt: { [weak self] stateName in
            self?.copyAtlasPrompt(stateName: stateName)
        },
        onCopyVideoPrompt: { [weak self] stateName in
            self?.copyVideoPrompt(stateName: stateName)
        },
        onCopySelectedPrompt: { [weak self] stateName in
            self?.copySelectedPrompt(stateName: stateName)
        },
        onCopyPromptTemplate: { [weak self] in
            self?.copyPromptTemplate()
        },
        onCopyPromptPack: { [weak self] in
            self?.copyPromptPack()
        },
        onOpenPromptTemplates: { [weak self] in
            self?.openPromptTemplates()
        },
        saveAnimationManifest: { [weak self] row in
            self?.saveAnimationManifest(row)
        },
        onImportPetPackage: { [weak self] in
            self?.importPetPackage()
        }
    )
    private var codexHome: URL
    private var claudeHome: URL
    private var petPackage: PetPackage
    private var petsRoot: URL
    private var petRegistry: PetRegistry
    private let selectedPetStore: SelectedPetStore
    private let preferencesStore: PreferencesStore
    private var preferences: OverlayPreferences
    private let stateEngine: StateEngine
    private var codexAdapter: CodexStatusAdapter
    private var claudeCodeAdapter: ClaudeCodeStatusAdapter?
    private var animationEngine: AnimationEngine?
    private var codexAdapterTask: Task<Void, Never>?
    private var claudeCodeAdapterTask: Task<Void, Never>?
    private var codexDiagnosticTask: Task<Void, Never>?
    private var claudeCodeDiagnosticTask: Task<Void, Never>?
    private var shellTask: Task<Void, Never>?
    private let shellAdapter: ShellIntegrationAdapter
    private let workflowHints: WorkflowHintProvider
    private var snapshotsByID: [String: NormalizedSessionSnapshot] = [:]
    private var latestDiagnostic: CodexStatusDiagnostic?
    private var currentResolvedState: NormalizedPetState = .idle
    private var reloadStatusText: String = ""
    private let statusPresenter = PetStatusPresenter()
    private let taskCardOrderCoordinator = TaskCardOrderCoordinator()
    private var recentCompletedCardsByID: [String: PetActivityCard] = [:]
    private var statusCardDismissalRegistry = StatusCardDismissalRegistry()
    private var currentBatchIDsBySource: [String: Set<String>] = [:]
    private var completedCardHoldDuration: TimeInterval = 5

    public init(
        codexHome: URL = CodexPaths.defaultCodexHome(),
        claudeHome: URL = ClaudeCodePaths.defaultClaudeHome(),
        pollInterval: TimeInterval = 1.0
    ) {
        self.codexHome = codexHome
        self.claudeHome = claudeHome
        let preferencesStore = PreferencesStore()
        let loadedPreferences: OverlayPreferences
        do {
            loadedPreferences = try preferencesStore.load()
        } catch PreferencesStoreError.decodeFailed {
            Self.logError("Failed to decode persisted overlay preferences; using defaults.")
            loadedPreferences = .default
        } catch {
            Self.logError("Failed to load overlay preferences: \(error)")
            loadedPreferences = .default
        }
        let effectiveCodexHome = loadedPreferences.codexHomePath
            .map { URL(fileURLWithPath: $0, isDirectory: true) } ?? codexHome
        let effectiveClaudeHome = loadedPreferences.claudeCodeHomePath
            .map { URL(fileURLWithPath: $0, isDirectory: true) } ?? claudeHome

        self.overlayController = OverlayWindowController(
            preferences: loadedPreferences
        ) { preferences in
            do {
                try preferencesStore.save(preferences)
            } catch {
                Self.logError("Failed to persist overlay preferences: \(error)")
            }
        }
        self.preferencesStore = preferencesStore
        self.preferences = loadedPreferences
        self.stateEngine = StateEngine()
        self.codexHome = effectiveCodexHome
        self.claudeHome = effectiveClaudeHome
        self.petsRoot = effectiveCodexHome.appendingPathComponent("pets", isDirectory: true)
        self.petRegistry = PetRegistry(petsRoot: petsRoot)
        self.selectedPetStore = SelectedPetStore()
        self.selectedPetStore.save(selectedPetID: loadedPreferences.selectedPetID)
        self.codexAdapter = CodexStatusAdapter(
            codexHome: effectiveCodexHome,
            pollInterval: loadedPreferences.pollIntervalSeconds > 0 ? loadedPreferences.pollIntervalSeconds : pollInterval
        )
        // Auto-detect Claude Code sessions
        if ClaudeCodePaths.recentSessionFiles(claudeHome: effectiveClaudeHome).isEmpty == false {
            self.claudeCodeAdapter = ClaudeCodeStatusAdapter(
                claudeHome: effectiveClaudeHome,
                pollInterval: loadedPreferences.pollIntervalSeconds > 0 ? loadedPreferences.pollIntervalSeconds : pollInterval
            )
        } else {
            self.claudeCodeAdapter = nil
        }
        self.shellAdapter = ShellIntegrationAdapter()
        self.workflowHints = WorkflowHintProvider()
        self.petPackage = PetPackageLoader(
            petsRoot: petsRoot,
            selectedPetStore: selectedPetStore
        ).loadBestAvailablePackage()
        self.overlayController.setPreferencesChangedHandler { [weak self] preferences in
            self?.handleOverlayPreferencesChanged(preferences)
        }
        self.overlayController.setDragStateHandler { [weak self] dragState in
            guard let self else { return }
            let state = self.stateEngine.resolve(
                snapshots: Array(self.snapshotsByID.values),
                now: Date(),
                dragState: dragState
            )
            self.applyResolvedState(state)
        }
        self.overlayController.setOpenSettingsHandler { [weak self] in
            self?.showSettings()
        }
        self.overlayController.setCollapseToggledHandler { [weak self] collapsed in
            guard let self else { return }
            self.preferences.isTaskPanelCollapsed = collapsed
            do {
                try self.preferencesStore.save(self.preferences)
            } catch {
                Self.logError("Failed to persist task panel collapse preference: \(error)")
            }
            self.updateStatusBubbleFromCurrentSnapshots()
        }
        self.overlayController.setTaskCardDismissHandler { [weak self] dismissalKey in
            guard let self else { return }
            self.statusCardDismissalRegistry.hide(dismissalKey)
            self.updateHiddenStatusCardsMenuState()
            self.updateStatusBubbleFromCurrentSnapshots()
        }
    }

    private nonisolated static func logError(_ message: String) {
        fputs("OpenCodingDesktopPet: \(message)\n", stderr)
        fflush(stderr)
    }

    public func start() {
        installMenu()
        statusMenuController = StatusMenuController(
            onTogglePet: { [weak self] in
                self?.overlayController.toggleVisibility()
                if let self {
                    self.statusMenuController?.setPetVisible(self.overlayController.isVisible)
                }
            },
            onToggleTaskPanel: { [weak self] in self?.toggleTaskPanelVisibility() },
            onOpenSettings: { [weak self] in self?.showSettings() },
            onReload: { [weak self] in self?.reloadCodexState() },
            onReloadPetPackage: { [weak self] in self?.reloadPetPackage() },
            onResetPetSize: { [weak self] in self?.resetPetSize() },
            onResetWindowLayout: { [weak self] in self?.resetWindowLayout() },
            onRestoreHiddenStatusCards: { [weak self] in self?.restoreHiddenStatusCards() },
            onCopyCurrentStatus: { [weak self] in self?.copyCurrentStatus() },
            onCopyDiagnostics: { [weak self] in self?.copyDiagnostics() },
            onCopyShellHookCommand: { [weak self] in self?.copyShellHookCommand() },
        )
        statusMenuController?.installMenu(language: preferences.language)
        let animationEngine = AnimationEngine(package: petPackage)
        animationEngine.applyContentScale(preferences.animationContentScale)
        self.animationEngine = animationEngine
        overlayController.show(animationView: animationEngine.view)
        overlayController.apply(preferences: preferences)
        statusMenuController?.setPetVisible(overlayController.isVisible)
        statusMenuController?.setTaskPanelVisible(preferences.showStatusBubble)
        updateHiddenStatusCardsMenuState()
        statusMenuController?.refreshVisibilityMenuTitle()
        statusMenuController?.setStatusSummary(Localizer.text(.idle, language: preferences.language))
        applyResolvedState(.idle)

        startAdapterStreams()

        settingsWindowController.update(model: currentSettingsModel())
    }

    public func showSettingsForAutomation() {
        showSettings()
    }

    private func startAdapterStreams() {
        codexAdapterTask?.cancel()
        codexDiagnosticTask?.cancel()
        claudeCodeAdapterTask?.cancel()
        claudeCodeDiagnosticTask?.cancel()
        shellTask?.cancel()

        // Start Codex adapter stream
        codexAdapterTask = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                try await self.codexAdapter.start()
                for await snapshot in self.codexAdapter.snapshots {
                    self.ingestSnapshot(snapshot, sourceApp: "codex")
                }
            } catch {
                self.applyResolvedState(.failed)
            }
        }
        codexDiagnosticTask = Task { @MainActor [weak self] in
            guard let self else { return }
            for await diagnostic in self.codexAdapter.diagnostics {
                self.latestDiagnostic = diagnostic
                if self.settingsWindowController.isVisible {
                    self.settingsWindowController.update(model: self.currentSettingsModel())
                }
            }
        }

        // Start Claude Code adapter stream (if adapter was created)
        if let claudeAdapter = claudeCodeAdapter {
            claudeCodeAdapterTask = Task { @MainActor [weak self] in
                guard let self else { return }
                do {
                    try await claudeAdapter.start()
                    for await snapshot in claudeAdapter.snapshots {
                        self.ingestSnapshot(snapshot, sourceApp: "claude-code")
                    }
                } catch {
                    // Claude Code adapter failure shouldn't affect Codex
                    Self.logError("Claude Code adapter stream failed: \(error)")
                }
            }
            claudeCodeDiagnosticTask = Task { @MainActor [weak self] in
                guard let self else { return }
                for await diagnostic in claudeAdapter.diagnostics {
                    if self.latestDiagnostic == nil
                        || (diagnostic.status != .unavailable) {
                        self.latestDiagnostic = diagnostic
                    }
                    if self.settingsWindowController.isVisible {
                        self.settingsWindowController.update(model: self.currentSettingsModel())
                    }
                }
            }
        }

        startShellStreamIfNeeded()
    }

    /// Ingests a snapshot from any adapter, handling batch boundaries.
    private func ingestSnapshot(_ snapshot: NormalizedSessionSnapshot, sourceApp: String) {
        let batchBoundary = "\(sourceApp)-batch-boundary"
        if snapshot.sourceApp == batchBoundary {
            let activeIDs = currentBatchIDsBySource[sourceApp] ?? []
            snapshotsByID = snapshotsByID.filter { key, value in
                value.sourceApp != sourceApp || activeIDs.contains(key)
            }
            currentBatchIDsBySource[sourceApp] = []
        } else {
            currentBatchIDsBySource[sourceApp, default: []].insert(snapshot.id)
            snapshotsByID[snapshot.id] = snapshot
        }
        let state = stateEngine.resolve(
            snapshots: Array(snapshotsByID.values),
            now: Date()
        )
        applyResolvedState(state)
        updateStatusBubbleFromCurrentSnapshots()
    }

    private func startShellStreamIfNeeded() {
        shellTask?.cancel()
        shellTask = nil
        guard preferences.enableShellIntegration else { return }

        let interval = max(0.5, preferences.pollIntervalSeconds)
        shellTask = Task { [weak self, interval] in
            let shellAdapter = ShellIntegrationAdapter()
            while !Task.isCancelled {
                do {
                    let shellSnapshots = try shellAdapter.recentSnapshots(limit: 20)
                    await MainActor.run {
                        guard let self else { return }
                        self.applyShellSnapshots(shellSnapshots)
                    }
                } catch {
                    Self.logError("Failed to read shell integration events: \(error)")
                }
                try? await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
            }
        }
    }

    private func applyShellSnapshots(_ shellSnapshots: [NormalizedSessionSnapshot]) {
        removeTerminalSnapshots()
        for snapshot in shellSnapshots {
            snapshotsByID[snapshot.id] = snapshot
        }
        let state = stateEngine.resolve(
            snapshots: Array(snapshotsByID.values),
            now: Date()
        )
        applyResolvedState(state)
        updateStatusBubbleFromCurrentSnapshots()
        if settingsWindowController.isVisible {
            settingsWindowController.update(model: currentSettingsModel())
        }
    }

    private func removeTerminalSnapshots() {
        snapshotsByID = snapshotsByID.filter { _, snapshot in
            snapshot.sourceApp != "terminal"
        }
    }

    public func stop() {
        codexAdapterTask?.cancel()
        codexAdapterTask = nil
        codexDiagnosticTask?.cancel()
        codexDiagnosticTask = nil
        claudeCodeAdapterTask?.cancel()
        claudeCodeAdapterTask = nil
        claudeCodeDiagnosticTask?.cancel()
        claudeCodeDiagnosticTask = nil
        shellTask?.cancel()
        shellTask = nil
        statusMenuController?.cleanup()
        statusMenuController = nil
        Task { @MainActor [weak self] in
            guard let self else { return }
            await self.codexAdapter.stop()
            await self.claudeCodeAdapter?.stop()
        }
    }

    private func installMenu() {
        let mainMenu = NSMenu()
        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)

        let appMenu = NSMenu()
        appMenu.addItem(
            NSMenuItem(
                title: "Quit Open Coding Desktop Pet",
                action: #selector(NSApplication.terminate(_:)),
                keyEquivalent: "q"
            )
        )
        appMenuItem.submenu = appMenu
        NSApplication.shared.mainMenu = mainMenu
    }

    private func openSettingsWindow() {
        settingsWindowController.update(model: currentSettingsModel())
        settingsWindowController.show()
    }

    private func showSettings() {
        openSettingsWindow()
    }

    private func reloadCodexState() {
        codexAdapterTask?.cancel()
        codexDiagnosticTask?.cancel()
        claudeCodeAdapterTask?.cancel()
        claudeCodeDiagnosticTask?.cancel()
        Task { @MainActor [weak self] in
            guard let self else { return }
            await self.codexAdapter.stop()
            await self.claudeCodeAdapter?.stop()
            self.codexAdapter = CodexStatusAdapter(
                codexHome: self.codexHome,
                pollInterval: self.preferences.pollIntervalSeconds
            )
            // Re-detect Claude Code sessions
            if ClaudeCodePaths.recentSessionFiles(claudeHome: self.claudeHome).isEmpty == false {
                self.claudeCodeAdapter = ClaudeCodeStatusAdapter(
                    claudeHome: self.claudeHome,
                    pollInterval: self.preferences.pollIntervalSeconds > 0 ? self.preferences.pollIntervalSeconds : 1.0
                )
            } else {
                self.claudeCodeAdapter = nil
            }
            self.snapshotsByID.removeAll()
            self.latestDiagnostic = nil
            self.recentCompletedCardsByID.removeAll()
            self.statusCardDismissalRegistry.restoreAll()
            self.currentBatchIDsBySource.removeAll()
            self.updateHiddenStatusCardsMenuState()
            self.taskCardOrderCoordinator.reset()
            self.reloadStatusText = "Agent 状态已重载 \(Date())"
            self.startAdapterStreams()
            self.applyResolvedState(.idle)
            self.updateStatusBubbleFromCurrentSnapshots()
            self.settingsWindowController.update(model: self.currentSettingsModel())
        }
    }

    private func refreshResolvedState() {
        let state = stateEngine.resolve(snapshots: Array(snapshotsByID.values), now: Date())
        applyResolvedState(state)
        settingsWindowController.update(model: currentSettingsModel())
    }

    private func reloadPetPackage() {
        selectedPetStore.save(selectedPetID: preferences.selectedPetID)
        petPackage = PetPackageLoader(
            petsRoot: petsRoot,
            selectedPetStore: selectedPetStore
        ).loadBestAvailablePackage()
        petRegistry = PetRegistry(petsRoot: petsRoot)
        let animationEngine = AnimationEngine(package: petPackage)
        animationEngine.applyContentScale(preferences.animationContentScale)
        self.animationEngine = animationEngine
        overlayController.show(animationView: animationEngine.view)
        overlayController.apply(preferences: preferences)
        applyResolvedState(currentResolvedState)
        reloadStatusText = "桌宠包已重载：\(petPackage.displayName)"
        settingsWindowController.update(model: currentSettingsModel())
    }

    private func resetPetSize() {
        guard let updatedPreferences = overlayController.resetPetContentWidthToDefault() else {
            return
        }
        preferences = updatedPreferences
        reloadStatusText = "已重置桌宠大小"
        settingsWindowController.update(model: currentSettingsModel())
        updateStatusBubbleFromCurrentSnapshots()
    }

    private func resetWindowLayout() {
        let updatedPreferences = overlayController.resetWindowLayout(to: preferences)
        preferences = updatedPreferences
        animationEngine?.applyContentScale(updatedPreferences.animationContentScale)
        reloadStatusText = Localizer.text(.resetWindowLayout, language: preferences.language)
        statusMenuController?.setTaskPanelVisible(preferences.showStatusBubble)
        settingsWindowController.update(model: currentSettingsModel())
        updateStatusBubbleFromCurrentSnapshots()
    }

    private func toggleTaskPanelVisibility() {
        var updatedPreferences = preferences
        updatedPreferences.showStatusBubble.toggle()
        apply(preferences: updatedPreferences)
        statusMenuController?.setTaskPanelVisible(updatedPreferences.showStatusBubble)
        reloadStatusText = Localizer.text(
            updatedPreferences.showStatusBubble ? .showTaskPanel : .hideTaskPanel,
            language: updatedPreferences.language
        )
        settingsWindowController.update(model: currentSettingsModel())
    }

    private func restoreHiddenStatusCards() {
        statusCardDismissalRegistry.restoreAll()
        updateHiddenStatusCardsMenuState()
        taskCardOrderCoordinator.reset()
        reloadStatusText = "已恢复隐藏的状态卡片"
        updateStatusBubbleFromCurrentSnapshots()
        settingsWindowController.update(model: currentSettingsModel())
    }

    private func handleOverlayPreferencesChanged(_ updatedPreferences: OverlayPreferences) {
        preferences = updatedPreferences
        do {
            try preferencesStore.save(updatedPreferences)
        } catch {
            Self.logError("Failed to persist overlay preferences: \(error)")
        }
        if settingsWindowController.isVisible {
            settingsWindowController.update(model: currentSettingsModel())
        }
    }

    private func apply(preferences newPreferences: OverlayPreferences) {
        let oldPreferences = preferences
        let impact = PreferencesChangeImpact(old: oldPreferences, new: newPreferences)
        preferences = newPreferences
        selectedPetStore.save(selectedPetID: newPreferences.selectedPetID)
        if impact.requiresPetPackageReload {
            let nextCodexHome = newPreferences.codexHomePath
                .map { URL(fileURLWithPath: $0, isDirectory: true) } ?? CodexPaths.defaultCodexHome()
            codexHome = nextCodexHome
            let nextClaudeHome = newPreferences.claudeCodeHomePath
                .map { URL(fileURLWithPath: $0, isDirectory: true) } ?? ClaudeCodePaths.defaultClaudeHome()
            claudeHome = nextClaudeHome
            petsRoot = codexHome.appendingPathComponent("pets", isDirectory: true)
            petRegistry = PetRegistry(petsRoot: petsRoot)
        }
        if impact.requiresCodexAdapterRestart {
            restartAdapters()
        }
        do {
            try preferencesStore.save(newPreferences)
        } catch {
            Self.logError("Failed to persist overlay preferences: \(error)")
        }
        animationEngine?.applyContentScale(newPreferences.animationContentScale)
        overlayController.apply(preferences: newPreferences)
        if impact.requiresMenuRefresh {
            statusMenuController?.installMenu(language: newPreferences.language)
        }
        statusMenuController?.setTaskPanelVisible(newPreferences.showStatusBubble)
        if impact.requiresShellStreamRestart && !impact.requiresCodexAdapterRestart {
            startShellStreamIfNeeded()
        }
        if impact.requiresPetPackageReload {
            reloadPetPackage()
        } else {
            updateStatusBubbleFromCurrentSnapshots()
            if settingsWindowController.isVisible {
                settingsWindowController.update(model: currentSettingsModel())
            }
        }
    }

    private func restartAdapters() {
        codexAdapterTask?.cancel()
        codexDiagnosticTask?.cancel()
        claudeCodeAdapterTask?.cancel()
        claudeCodeDiagnosticTask?.cancel()
        Task { @MainActor [weak self] in
            guard let self else { return }
            await self.codexAdapter.stop()
            await self.claudeCodeAdapter?.stop()
            self.codexAdapter = CodexStatusAdapter(
                codexHome: self.codexHome,
                pollInterval: self.preferences.pollIntervalSeconds
            )
            // Re-detect Claude Code
            if ClaudeCodePaths.recentSessionFiles(claudeHome: self.claudeHome).isEmpty == false {
                self.claudeCodeAdapter = ClaudeCodeStatusAdapter(
                    claudeHome: self.claudeHome,
                    pollInterval: self.preferences.pollIntervalSeconds > 0 ? self.preferences.pollIntervalSeconds : 1.0
                )
            } else {
                self.claudeCodeAdapter = nil
            }
            self.snapshotsByID.removeAll()
            self.latestDiagnostic = nil
            self.recentCompletedCardsByID.removeAll()
            self.statusCardDismissalRegistry.restoreAll()
            self.currentBatchIDsBySource.removeAll()
            self.updateHiddenStatusCardsMenuState()
            self.taskCardOrderCoordinator.reset()
            self.startAdapterStreams()
            self.applyResolvedState(.idle)
            self.updateStatusBubbleFromCurrentSnapshots()
            if self.settingsWindowController.isVisible {
                self.settingsWindowController.update(model: self.currentSettingsModel())
            }
        }
    }
    private func applyResolvedState(_ state: NormalizedPetState) {
        currentResolvedState = state
        animationEngine?.apply(state: state)
    }

    private func updateStatusBubble(snapshot: NormalizedSessionSnapshot) {
        _ = snapshot
        updateStatusBubbleFromCurrentSnapshots()
    }

    private func updateStatusBubbleFromCurrentSnapshots() {
        let presentation = statusPresenter.presentation(
            snapshots: Array(snapshotsByID.values),
            resolvedState: currentResolvedState,
            language: preferences.language
        )
        statusMenuController?.setStatusSummary(presentation.title)
        let mergedPresentation = presentationWithRecentCompletions(presentation)
        let visiblePresentation = presentationFilteringDismissedCards(mergedPresentation)
        let orderedPresentation = presentationWithStableTaskCardOrder(visiblePresentation)
        let model = TaskPanelOverlayModel(
            presentation: orderedPresentation,
            isCollapsed: preferences.isTaskPanelCollapsed,
            maxCards: 4,
            language: preferences.language
        )
        overlayController.updateTaskPanel(
            model: model,
            isVisible: preferences.showStatusBubble && !model.cards.isEmpty
        )
    }

    private func presentationWithRecentCompletions(_ presentation: PetStatusPresentation) -> PetStatusPresentation {
        var merged = presentation
        let now = Date()

        for card in presentation.activityCards where card.isComplete {
            guard card.sourceApp != "open-coding-pet" else { continue }
            recentCompletedCardsByID[card.id] = card
        }

        recentCompletedCardsByID = recentCompletedCardsByID.filter { _, card in
            now.timeIntervalSince(card.updatedAt) <= completedCardHoldDuration
        }

        let existingIDs = Set(merged.activityCards.map(\.id))
        let retained = recentCompletedCardsByID.values
            .filter { !existingIDs.contains($0.id) }
            .sorted { $0.updatedAt > $1.updatedAt }

        merged.activityCards = Array((merged.activityCards + retained).prefix(4))
        return merged
    }

    private func presentationFilteringDismissedCards(_ presentation: PetStatusPresentation) -> PetStatusPresentation {
        let filtered = statusCardDismissalRegistry.filteredPresentation(presentation)
        updateHiddenStatusCardsMenuState()
        return filtered
    }

    private func updateHiddenStatusCardsMenuState() {
        statusMenuController?.setHiddenStatusCardCount(statusCardDismissalRegistry.hiddenCount)
    }

    private func presentationWithStableTaskCardOrder(_ presentation: PetStatusPresentation) -> PetStatusPresentation {
        var ordered = presentation
        ordered.activityCards = taskCardOrderCoordinator.orderedCards(presentation.activityCards)
        return ordered
    }

    private func currentSettingsModel() -> SettingsWindowModel {
        SettingsWindowModel(
            preferences: preferences,
            pets: (try? petRegistry.allPetEntries()) ?? [],
            currentPetPackage: petPackage,
            activityText: currentActivityText(),
            workflowText: currentWorkflowText(),
            promptPreviewText: currentPromptPreviewText(),
            diagnosticText: currentDiagnosticText(),
            reloadStatusText: reloadStatusText
        )
    }

    private func currentActivityText() -> String {
        statusPresenter.dashboardText(
            snapshots: Array(snapshotsByID.values),
            resolvedState: currentResolvedState,
            language: preferences.language
        )
    }

    private func currentWorkflowText() -> String {
        workflowHints.workflowSummary(petId: preferences.selectedPetID ?? petPackage.id)
    }

    private func currentPromptPreviewText() -> String {
        workflowHints.promptTemplateMarkdown
    }

    private func currentDiagnosticText() -> String {
        let currentState = stateEngine.resolve(
            snapshots: Array(snapshotsByID.values),
            now: Date()
        )
        let frame = overlayController.currentFrame
        let latestSnapshot = snapshotsByID.values.max { lhs, rhs in
            lhs.updatedAt < rhs.updatedAt
        }

        let snapshotSummary: String
        if let latestSnapshot {
            snapshotSummary = """
\(latestSnapshot.id) / \(latestSnapshot.title)
state: \(latestSnapshot.state.rawValue)
updated: \(latestSnapshot.updatedAt)
project: \(latestSnapshot.projectPath ?? "n/a")
tool: \(latestSnapshot.activeTool ?? "n/a")
command: \(latestSnapshot.activeCommand ?? "n/a")
summary: \(diagnosticPreview(latestSnapshot.summary))
"""
        } else {
            snapshotSummary = "none"
        }

        let diagnosticSummary: String
        if let latestDiagnostic {
            diagnosticSummary = """
status: \(latestDiagnostic.status.rawValue)
matched: \(latestDiagnostic.matchedEvent ?? "n/a")
database: \(latestDiagnostic.databasePath ?? "n/a")
rollout: \(latestDiagnostic.rolloutPath ?? "n/a")
preview: \(diagnosticPreview(latestDiagnostic.threadPreview))
model: \(latestDiagnostic.model ?? "n/a")
message: \(diagnosticPreview(latestDiagnostic.message))
"""
        } else {
            diagnosticSummary = "none"
        }

        return """
Open Coding Desktop Pet Diagnostic Snapshot
-----------------------------------------
Codex Home: \(codexHome.path)
Package: \(petPackage.displayName)
Package Root: \(petPackage.rootURL?.path ?? "built-in placeholder")
Window Frame: x=\(frame.x) y=\(frame.y) width=\(frame.width) height=\(frame.height)
Snapshot Count: \(snapshotsByID.count)
Resolved State: \(currentState.rawValue)
Presentation:
\(currentPresentationDiagnostic())
Workflow Hints:
repository: \(workflowHints.repositoryRoot ?? "not found")
shell hook: \(workflowHints.shellHookCommand)
asset recipe: \(workflowHints.assetRecipeCommand(petId: preferences.selectedPetID ?? petPackage.id))
prompt templates: \(workflowHints.promptTemplatePath)
Latest Snapshot:
\(snapshotSummary)
Latest Diagnostic:
\(diagnosticSummary)
"""
    }

    private func currentPresentationDiagnostic() -> String {
        let presentation = statusPresenter.presentation(
            snapshots: Array(snapshotsByID.values),
            resolvedState: currentResolvedState,
            language: preferences.language
        )
        return """
title: \(presentation.title)
detail: \(presentation.detail ?? "n/a")
severity: \(presentation.severity.rawValue)
suggestedAction: \(presentation.suggestedAction ?? "n/a")
sessions: \(presentation.sessionCount), running: \(presentation.runningCount), waiting: \(presentation.waitingCount), failed: \(presentation.failedCount)
"""
    }

    private func currentStatusSummaryText() -> String {
        let presentation = statusPresenter.presentation(
            snapshots: Array(snapshotsByID.values),
            resolvedState: currentResolvedState,
            language: preferences.language
        )
        var lines = [
            "Open Coding Desktop Pet Status",
            "State: \(presentation.visualState.rawValue)",
            "Title: \(presentation.title)"
        ]
        if let detail = presentation.detail, !detail.isEmpty {
            lines.append("Detail: \(diagnosticPreview(detail, limit: 180))")
        }
        if let suggestedAction = presentation.suggestedAction, !suggestedAction.isEmpty {
            lines.append("Suggested Action: \(suggestedAction)")
        }
        lines.append("Severity: \(presentation.severity.rawValue)")
        lines.append(
            "Sessions: \(presentation.sessionCount) total, \(presentation.runningCount) running, \(presentation.waitingCount) waiting, \(presentation.failedCount) failed"
        )
        return lines.joined(separator: "\n")
    }

    private func diagnosticPreview(_ value: String?, limit: Int = 360) -> String {
        guard let value, !value.isEmpty else { return "n/a" }
        let compact = value
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard compact.count > limit else { return compact }
        return String(compact.prefix(limit)) + "..."
    }

    private func copyShellHookCommand() {
        copyToPasteboard(workflowHints.shellHookCommand)
    }

    private func copyCurrentStatus() {
        copyToPasteboard(currentStatusSummaryText())
        reloadStatusText = Localizer.text(.copyCurrentStatus, language: preferences.language)
        settingsWindowController.update(model: currentSettingsModel())
    }

    private func copyDiagnostics() {
        copyToPasteboard(currentDiagnosticText())
        reloadStatusText = Localizer.text(.copyDiagnostics, language: preferences.language)
        settingsWindowController.update(model: currentSettingsModel())
    }

    private func copyAssetRecipeJSON() {
        copyToPasteboard(workflowHints.assetRecipeJSON(petId: preferences.selectedPetID ?? petPackage.id))
        reloadStatusText = "已复制素材配置 JSON"
        settingsWindowController.update(model: currentSettingsModel())
    }

    private func copyPromptTemplate() {
        copyToPasteboard(workflowHints.promptTemplateMarkdown)
        reloadStatusText = "已复制提示词模板"
        settingsWindowController.update(model: currentSettingsModel())
    }

    private func copyPromptPack() {
        copyToPasteboard(workflowHints.promptPackMarkdown(petId: preferences.selectedPetID ?? petPackage.id))
        reloadStatusText = "已复制完整提示词包"
        settingsWindowController.update(model: currentSettingsModel())
    }

    private func copyAtlasPrompt(stateName: String?) {
        copyToPasteboard(workflowHints.composedPromptText(
            petId: preferences.selectedPetID ?? petPackage.id,
            draft: preferences.assetPromptPreferences.promptDraft,
            kind: .atlasImageSequence,
            stateName: stateName
        ))
        reloadStatusText = "已复制 Atlas 提示词"
        settingsWindowController.update(model: currentSettingsModel())
    }

    private func copyVideoPrompt(stateName: String?) {
        copyToPasteboard(workflowHints.composedPromptText(
            petId: preferences.selectedPetID ?? petPackage.id,
            draft: preferences.assetPromptPreferences.promptDraft,
            kind: .loopingVideo,
            stateName: stateName
        ))
        reloadStatusText = "已复制循环视频提示词"
        settingsWindowController.update(model: currentSettingsModel())
    }

    private func copySelectedPrompt(stateName: String?) {
        copyToPasteboard(workflowHints.composedPromptText(
            petId: preferences.selectedPetID ?? petPackage.id,
            draft: preferences.assetPromptPreferences.promptDraft,
            kind: preferences.assetPromptPreferences.selectedKind == .atlasImageSequence
                ? .atlasImageSequence
                : .loopingVideo,
            stateName: stateName
        ))
        reloadStatusText = "已复制当前提示词"
        settingsWindowController.update(model: currentSettingsModel())
    }

    private func saveAnimationManifest(_ row: AnimationManifestSettingsRow) {
        guard let packageURL = petPackage.rootURL else {
            reloadStatusText = "No writable pet package selected"
            settingsWindowController.update(model: currentSettingsModel())
            return
        }
        do {
            try AssetPackageWriter().writeAnimationManifest(
                packageURL: packageURL,
                state: row.state,
                manifest: row.animationManifest
            )
            reloadStatusText = "Saved animation manifest for \(row.displayStateName)"
            reloadPetPackage()
        } catch {
            reloadStatusText = "Failed to save animation manifest: \(error)"
            settingsWindowController.update(model: currentSettingsModel())
        }
    }

    private func openPromptTemplates() {
        let url = workflowHints.promptTemplateURL ?? writeFallbackPromptTemplate()
        if let url {
            NSWorkspace.shared.open(url)
            reloadStatusText = "已打开提示词模板：\(url.path)"
            settingsWindowController.update(model: currentSettingsModel())
        }
    }

    private func importPetPackage() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "导入"
        panel.message = "选择 Codex Pet 包目录或 pet.json 配置文件"
        if panel.runModal() != .OK {
            return
        }
        guard let url = panel.url else { return }
        let didAccessSecurityScope = url.startAccessingSecurityScopedResource()
        defer {
            if didAccessSecurityScope {
                url.stopAccessingSecurityScopedResource()
            }
        }

        do {
            let result = try PetPackageImporter().importPackage(from: url, into: petsRoot)
            preferences.selectedPetID = result.id
            selectedPetStore.save(selectedPetID: result.id)
            try preferencesStore.save(preferences)
            reloadStatusText = "已导入桌宠包：\(result.displayName)"
            reloadPetPackage()
        } catch {
            reloadStatusText = "导入桌宠包失败：\(error)"
            settingsWindowController.update(model: currentSettingsModel())
        }
    }

    private func copyToPasteboard(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    private func writeFallbackPromptTemplate() -> URL? {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("OpenCodingDesktopPet", isDirectory: true)
        guard let support else { return nil }
        do {
            try FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
            let url = support.appendingPathComponent("prompt-template.md")
            try workflowHints.promptTemplateMarkdown.write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            Self.logError("Failed to write fallback prompt template: \(error)")
            return nil
        }
    }
}
