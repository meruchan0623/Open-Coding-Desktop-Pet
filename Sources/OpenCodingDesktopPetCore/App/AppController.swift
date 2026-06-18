import AppKit
import Foundation

@MainActor
public final class AppController {
    private let overlayController: OverlayWindowController
    private var statusMenuController: StatusMenuController?
    private let settingsWindowController: SettingsWindowController
    private let codexHome: URL
    private let petPackage: PetPackage
    private let preferencesStore: PreferencesStore
    private let stateEngine: StateEngine
    private let adapter: CodexStatusAdapter
    private var animationEngine: AnimationEngine?
    private var adapterTask: Task<Void, Never>?
    private var snapshotsByID: [String: NormalizedSessionSnapshot] = [:]

    public init(
        codexHome: URL = CodexPaths.defaultCodexHome(),
        pollInterval: TimeInterval = 1.0
    ) {
        self.codexHome = codexHome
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
        self.stateEngine = StateEngine()
        self.adapter = CodexStatusAdapter(
            codexHome: codexHome,
            pollInterval: pollInterval
        )
        let petsRoot = codexHome.appendingPathComponent("pets", isDirectory: true)
        self.petPackage = PetPackageLoader(
            petsRoot: petsRoot
        ).loadBestAvailablePackage()
        self.settingsWindowController = SettingsWindowController()
    }

    private static func logError(_ message: String) {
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
            onOpenSettings: { [weak self] in self?.showSettings() },
            onReload: { [weak self] in self?.reloadCodexState() }
        )
        statusMenuController?.installMenu()
        let animationEngine = AnimationEngine(package: petPackage)
        self.animationEngine = animationEngine
        overlayController.show(animationView: animationEngine.view)
        statusMenuController?.setPetVisible(overlayController.isVisible)
        statusMenuController?.refreshVisibilityMenuTitle()
        animationEngine.apply(state: .idle)

        adapterTask = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                try await self.adapter.start()
                for await snapshot in self.adapter.snapshots {
                    self.snapshotsByID[snapshot.id] = snapshot
                    let state = self.stateEngine.resolve(
                        snapshots: Array(self.snapshotsByID.values),
                        now: Date()
                    )
                    animationEngine.apply(state: state)
                }
            } catch {
                animationEngine.apply(state: .failed)
            }
        }

        settingsWindowController.update(text: currentDiagnosticText())
    }

    public func stop() {
        adapterTask?.cancel()
        adapterTask = nil
        statusMenuController?.cleanup()
        statusMenuController = nil
        Task { @MainActor [weak self] in
            guard let self else { return }
            await self.adapter.stop()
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
        settingsWindowController.update(text: currentDiagnosticText())
        settingsWindowController.show()
    }

    private func showSettings() {
        openSettingsWindow()
    }

    private func reloadCodexState() {
        let state = stateEngine.resolve(
            snapshots: Array(snapshotsByID.values),
            now: Date()
        )
        animationEngine?.apply(state: state)
        settingsWindowController.update(text: currentDiagnosticText())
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
summary: \(latestSnapshot.summary ?? "n/a")
"""
        } else {
            snapshotSummary = "none"
        }

        return """
Open Coding Desktop Pet Diagnostic Snapshot
-----------------------------------------
Codex Home: \(codexHome.path)
Package: \(petPackage.displayName)
Window Frame: x=\(frame.x) y=\(frame.y) width=\(frame.width) height=\(frame.height)
Snapshot Count: \(snapshotsByID.count)
Resolved State: \(currentState.rawValue)
Latest Snapshot:
\(snapshotSummary)
"""
    }
}
