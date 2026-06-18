import AppKit
public final class StatusMenuController: NSObject {
    private let statusItem: NSStatusItem
    public var onTogglePet: () -> Void
    public var onOpenSettings: () -> Void
    public var onReload: () -> Void
    private var isPetVisible: Bool
    private var togglePetItem: NSMenuItem?
    private var didRemoveStatusItem = false

    public init(
        onTogglePet: @escaping () -> Void,
        onOpenSettings: @escaping () -> Void,
        onReload: @escaping () -> Void,
        isPetVisible: Bool = true
    ) {
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.onTogglePet = onTogglePet
        self.onOpenSettings = onOpenSettings
        self.onReload = onReload
        self.isPetVisible = isPetVisible
        super.init()
    }

    @MainActor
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

    @MainActor
    public func refreshVisibilityMenuTitle() {
        guard let togglePetItem else { return }
        togglePetItem.title = isPetVisible ? "Hide Pet" : "Show Pet"
    }

    @MainActor
    public func setPetVisible(_ visible: Bool) {
        isPetVisible = visible
        refreshVisibilityMenuTitle()
    }

    @MainActor
    public func cleanup() {
        guard !didRemoveStatusItem else { return }
        didRemoveStatusItem = true
        NSStatusBar.system.removeStatusItem(statusItem)
        statusItem.menu = nil
        togglePetItem = nil
    }

    @MainActor
    public func visibleMenuTitle() -> String {
        isPetVisible ? "Hide Pet" : "Show Pet"
    }

    @MainActor
    public func invokeToggle() {
        togglePetVisibility(nil)
    }

    @MainActor
    public func invokeOpenSettings() {
        onOpenSettings()
    }

    @MainActor
    public func invokeReload() {
        onReload()
    }

    @MainActor
    @objc private func togglePetVisibility(_ sender: Any?) {
        isPetVisible.toggle()
        refreshVisibilityMenuTitle()
        onTogglePet()
    }

    @MainActor
    @objc private func openSettings(_ sender: Any?) {
        onOpenSettings()
    }

    @MainActor
    @objc private func reloadCodexState(_ sender: Any?) {
        onReload()
    }

    deinit {
        if !didRemoveStatusItem {
            NSStatusBar.system.removeStatusItem(statusItem)
        }
    }
}
