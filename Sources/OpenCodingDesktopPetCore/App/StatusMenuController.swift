import AppKit

@MainActor
public final class StatusMenuController: NSObject {
    private let statusItem: NSStatusItem
    private let overlayWindowController: OverlayWindowController
    private let onOpenSettings: () -> Void
    private let onReloadCodexState: () -> Void
    private var togglePetItem: NSMenuItem?

    public init(
        overlayWindowController: OverlayWindowController,
        onOpenSettings: @escaping () -> Void,
        onReloadCodexState: @escaping () -> Void
    ) {
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.overlayWindowController = overlayWindowController
        self.onOpenSettings = onOpenSettings
        self.onReloadCodexState = onReloadCodexState
        super.init()
    }

    public func installMenu() {
        statusItem.button?.title = "Codex"

        let menu = NSMenu()
        let toggleItem = NSMenuItem(
            title: "Hide Pet",
            action: #selector(togglePetVisibility(_:)),
            keyEquivalent: ""
        )
        toggleItem.target = self
        menu.addItem(toggleItem)

        let settingsItem = NSMenuItem(
            title: "Open Settings",
            action: #selector(openSettings(_:)),
            keyEquivalent: ""
        )
        settingsItem.target = self
        menu.addItem(settingsItem)

        let reloadItem = NSMenuItem(
            title: "Reload Codex State",
            action: #selector(reloadCodexState(_:)),
            keyEquivalent: ""
        )
        reloadItem.target = self
        menu.addItem(reloadItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "Quit Open Coding Desktop Pet",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        quitItem.target = NSApplication.shared
        menu.addItem(quitItem)

        statusItem.menu = menu
        togglePetItem = toggleItem
        refreshVisibilityMenuTitle()
    }

    public func refreshVisibilityMenuTitle() {
        guard let togglePetItem else { return }
        togglePetItem.title = overlayWindowController.isVisible ? "Hide Pet" : "Show Pet"
    }

    @objc private func togglePetVisibility(_ sender: Any?) {
        overlayWindowController.toggleVisibility()
        refreshVisibilityMenuTitle()
    }

    @objc private func openSettings(_ sender: Any?) {
        onOpenSettings()
    }

    @objc private func reloadCodexState(_ sender: Any?) {
        onReloadCodexState()
    }

}
