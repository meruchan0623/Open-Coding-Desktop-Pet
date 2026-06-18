import AppKit
import Foundation

@MainActor
public final class AppController {
    private let overlayController: OverlayWindowController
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
    }

    private static func logError(_ message: String) {
        fputs("OpenCodingDesktopPet: \(message)\n", stderr)
        fflush(stderr)
    }

    public func start() {
        installMenu()
        let package = PetPackageLoader().loadBestAvailablePackage()
        let animationEngine = AnimationEngine(package: package)
        self.animationEngine = animationEngine
        overlayController.show(animationView: animationEngine.view)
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
    }

    public func stop() {
        adapterTask?.cancel()
        adapterTask = nil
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
}
