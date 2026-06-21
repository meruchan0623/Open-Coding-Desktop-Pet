import AppKit
public final class StatusMenuController: NSObject {
    private let statusItem: NSStatusItem
    public var onTogglePet: () -> Void
    public var onToggleTaskPanel: () -> Void
    public var onOpenSettings: () -> Void
    public var onReload: () -> Void
    public var onReloadPetPackage: () -> Void
    public var onResetPetSize: () -> Void
    public var onResetWindowLayout: () -> Void
    public var onRestoreHiddenStatusCards: () -> Void
    public var onCopyCurrentStatus: () -> Void
    public var onCopyDiagnostics: () -> Void
    public var onCopyShellHookCommand: () -> Void
    private var isPetVisible: Bool
    private var isTaskPanelVisible: Bool
    private var togglePetItem: NSMenuItem?
    private var toggleTaskPanelItem: NSMenuItem?
    private var restoreHiddenCardsItem: NSMenuItem?
    private var currentStatusItem: NSMenuItem?
    private var currentStatusSummary: String = ""
    private var hiddenStatusCardCount = 0
    private var language: AppLanguage = .zhHans
    private var didRemoveStatusItem = false

    public init(
        onTogglePet: @escaping () -> Void,
        onToggleTaskPanel: @escaping () -> Void = {},
        onOpenSettings: @escaping () -> Void,
        onReload: @escaping () -> Void,
        onReloadPetPackage: @escaping () -> Void = {},
        onResetPetSize: @escaping () -> Void = {},
        onResetWindowLayout: @escaping () -> Void = {},
        onRestoreHiddenStatusCards: @escaping () -> Void = {},
        onCopyCurrentStatus: @escaping () -> Void = {},
        onCopyDiagnostics: @escaping () -> Void = {},
        onCopyShellHookCommand: @escaping () -> Void = {},
        isPetVisible: Bool = true
    ) {
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.onTogglePet = onTogglePet
        self.onToggleTaskPanel = onToggleTaskPanel
        self.onOpenSettings = onOpenSettings
        self.onReload = onReload
        self.onReloadPetPackage = onReloadPetPackage
        self.onResetPetSize = onResetPetSize
        self.onResetWindowLayout = onResetWindowLayout
        self.onRestoreHiddenStatusCards = onRestoreHiddenStatusCards
        self.onCopyCurrentStatus = onCopyCurrentStatus
        self.onCopyDiagnostics = onCopyDiagnostics
        self.onCopyShellHookCommand = onCopyShellHookCommand
        self.isPetVisible = isPetVisible
        self.isTaskPanelVisible = true
        super.init()
    }

    @MainActor
    public func installMenu(language: AppLanguage = .zhHans) {
        self.language = language
        statusItem.button?.title = ""
        statusItem.button?.image = makeStatusImage()
        statusItem.button?.imagePosition = .imageOnly

        let menu = NSMenu()
        let statusSummaryItem = NSMenuItem(
            title: currentStatusMenuTitle(),
            action: nil,
            keyEquivalent: ""
        )
        statusSummaryItem.isEnabled = false
        menu.addItem(statusSummaryItem)
        menu.addItem(.separator())

        let toggleItem = NSMenuItem(
            title: Localizer.text(.hidePet, language: language),
            action: #selector(togglePetVisibility(_:)),
            keyEquivalent: ""
        )
        toggleItem.target = self
        menu.addItem(toggleItem)

        let toggleTaskPanelItem = NSMenuItem(
            title: Localizer.text(.hideTaskPanel, language: language),
            action: #selector(toggleTaskPanelVisibility(_:)),
            keyEquivalent: ""
        )
        toggleTaskPanelItem.target = self
        menu.addItem(toggleTaskPanelItem)

        let settingsItem = NSMenuItem(
            title: Localizer.text(.openSettings, language: language),
            action: #selector(openSettings(_:)),
            keyEquivalent: ""
        )
        settingsItem.target = self
        menu.addItem(settingsItem)

        let reloadItem = NSMenuItem(
            title: Localizer.text(.reloadCodexState, language: language),
            action: #selector(reloadCodexState(_:)),
            keyEquivalent: ""
        )
        reloadItem.target = self
        menu.addItem(reloadItem)

        let reloadPetItem = NSMenuItem(
            title: Localizer.text(.reloadPetPackage, language: language),
            action: #selector(reloadPetPackage(_:)),
            keyEquivalent: ""
        )
        reloadPetItem.target = self
        menu.addItem(reloadPetItem)

        let resetPetSizeItem = NSMenuItem(
            title: Localizer.text(.resetPetSize, language: language),
            action: #selector(resetPetSize(_:)),
            keyEquivalent: ""
        )
        resetPetSizeItem.target = self
        menu.addItem(resetPetSizeItem)

        let resetWindowLayoutItem = NSMenuItem(
            title: Localizer.text(.resetWindowLayout, language: language),
            action: #selector(resetWindowLayout(_:)),
            keyEquivalent: ""
        )
        resetWindowLayoutItem.target = self
        menu.addItem(resetWindowLayoutItem)

        let restoreHiddenCardsItem = NSMenuItem(
            title: Localizer.text(.restoreHiddenStatusCards, language: language),
            action: #selector(restoreHiddenStatusCards(_:)),
            keyEquivalent: ""
        )
        restoreHiddenCardsItem.target = self
        restoreHiddenCardsItem.isEnabled = hiddenStatusCardCount > 0
        menu.addItem(restoreHiddenCardsItem)

        menu.addItem(.separator())

        let copyCurrentStatusItem = NSMenuItem(
            title: Localizer.text(.copyCurrentStatus, language: language),
            action: #selector(copyCurrentStatus(_:)),
            keyEquivalent: ""
        )
        copyCurrentStatusItem.target = self
        menu.addItem(copyCurrentStatusItem)

        let copyDiagnosticsItem = NSMenuItem(
            title: Localizer.text(.copyDiagnostics, language: language),
            action: #selector(copyDiagnostics(_:)),
            keyEquivalent: ""
        )
        copyDiagnosticsItem.target = self
        menu.addItem(copyDiagnosticsItem)

        let copyShellHookItem = NSMenuItem(
            title: Localizer.text(.copyShellHookCommand, language: language),
            action: #selector(copyShellHookCommand(_:)),
            keyEquivalent: ""
        )
        copyShellHookItem.target = self
        menu.addItem(copyShellHookItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: Localizer.text(.quit, language: language),
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        quitItem.target = NSApplication.shared
        menu.addItem(quitItem)

        statusItem.menu = menu
        togglePetItem = toggleItem
        self.toggleTaskPanelItem = toggleTaskPanelItem
        self.restoreHiddenCardsItem = restoreHiddenCardsItem
        currentStatusItem = statusSummaryItem
        refreshVisibilityMenuTitle()
        refreshTaskPanelMenuTitle()
        refreshHiddenCardsMenuState()
        refreshStatusButtonMetadata()
    }

    @MainActor
    public func refreshVisibilityMenuTitle() {
        guard let togglePetItem else { return }
        togglePetItem.title = isPetVisible
            ? Localizer.text(.hidePet, language: language)
            : Localizer.text(.showPet, language: language)
        refreshStatusButtonMetadata()
    }

    @MainActor
    public func setPetVisible(_ visible: Bool) {
        isPetVisible = visible
        refreshVisibilityMenuTitle()
    }

    @MainActor
    public func setTaskPanelVisible(_ visible: Bool) {
        isTaskPanelVisible = visible
        refreshTaskPanelMenuTitle()
    }

    @MainActor
    public func refreshTaskPanelMenuTitle() {
        guard let toggleTaskPanelItem else { return }
        toggleTaskPanelItem.title = isTaskPanelVisible
            ? Localizer.text(.hideTaskPanel, language: language)
            : Localizer.text(.showTaskPanel, language: language)
        refreshStatusButtonMetadata()
    }

    @MainActor
    public func setStatusSummary(_ summary: String) {
        currentStatusSummary = summary
        currentStatusItem?.title = currentStatusMenuTitle()
        refreshStatusButtonMetadata()
    }

    @MainActor
    public func setHasHiddenStatusCards(_ hasHiddenCards: Bool) {
        setHiddenStatusCardCount(hasHiddenCards ? 1 : 0)
    }

    @MainActor
    public func setHiddenStatusCardCount(_ count: Int) {
        hiddenStatusCardCount = max(0, count)
        refreshHiddenCardsMenuState()
    }

    @MainActor
    public func cleanup() {
        guard !didRemoveStatusItem else { return }
        didRemoveStatusItem = true
        NSStatusBar.system.removeStatusItem(statusItem)
        statusItem.menu = nil
        togglePetItem = nil
        toggleTaskPanelItem = nil
        restoreHiddenCardsItem = nil
        currentStatusItem = nil
    }

    @MainActor
    public func visibleMenuTitle() -> String {
        isPetVisible
            ? Localizer.text(.hidePet, language: language)
            : Localizer.text(.showPet, language: language)
    }

    @MainActor
    public func taskPanelMenuTitle() -> String {
        isTaskPanelVisible
            ? Localizer.text(.hideTaskPanel, language: language)
            : Localizer.text(.showTaskPanel, language: language)
    }

    @MainActor
    public func installedMenuTitles() -> [String] {
        statusItem.menu?.items.compactMap { $0.isSeparatorItem ? nil : $0.title } ?? []
    }

    @MainActor
    public func isRestoreHiddenStatusCardsEnabled() -> Bool {
        restoreHiddenCardsItem?.isEnabled ?? false
    }

    @MainActor
    public func restoreHiddenStatusCardsMenuTitle() -> String? {
        restoreHiddenCardsItem?.title
    }

    @MainActor
    public func statusSummaryMenuTitle() -> String {
        currentStatusMenuTitle()
    }

    @MainActor
    public func hasTemplateStatusImage() -> Bool {
        statusItem.button?.image?.isTemplate == true
    }

    @MainActor
    public func statusButtonToolTip() -> String? {
        statusItem.button?.toolTip
    }

    @MainActor
    public func statusButtonAccessibilityLabel() -> String? {
        statusItem.button?.accessibilityLabel()
    }

    @MainActor
    public func invokeToggle() {
        togglePetVisibility(nil)
    }

    @MainActor
    public func invokeToggleTaskPanel() {
        toggleTaskPanelVisibility(nil)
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
    public func invokeReloadPetPackage() {
        onReloadPetPackage()
    }

    @MainActor
    public func invokeResetPetSize() {
        onResetPetSize()
    }

    @MainActor
    public func invokeResetWindowLayout() {
        onResetWindowLayout()
    }

    @MainActor
    public func invokeRestoreHiddenStatusCards() {
        onRestoreHiddenStatusCards()
    }

    @MainActor
    public func invokeCopyCurrentStatus() {
        onCopyCurrentStatus()
    }

    @MainActor
    public func invokeCopyDiagnostics() {
        onCopyDiagnostics()
    }

    @MainActor
    public func invokeCopyShellHookCommand() {
        onCopyShellHookCommand()
    }

    @MainActor
    @objc private func togglePetVisibility(_ sender: Any?) {
        isPetVisible.toggle()
        refreshVisibilityMenuTitle()
        onTogglePet()
    }

    @MainActor
    @objc private func toggleTaskPanelVisibility(_ sender: Any?) {
        isTaskPanelVisible.toggle()
        refreshTaskPanelMenuTitle()
        onToggleTaskPanel()
    }

    @MainActor
    @objc private func openSettings(_ sender: Any?) {
        onOpenSettings()
    }

    @MainActor
    @objc private func reloadCodexState(_ sender: Any?) {
        onReload()
    }

    @MainActor
    @objc private func reloadPetPackage(_ sender: Any?) {
        onReloadPetPackage()
    }

    @MainActor
    @objc private func resetPetSize(_ sender: Any?) {
        onResetPetSize()
    }

    @MainActor
    @objc private func resetWindowLayout(_ sender: Any?) {
        onResetWindowLayout()
    }

    @MainActor
    @objc private func restoreHiddenStatusCards(_ sender: Any?) {
        onRestoreHiddenStatusCards()
    }

    @MainActor
    @objc private func copyCurrentStatus(_ sender: Any?) {
        onCopyCurrentStatus()
    }

    @MainActor
    @objc private func copyDiagnostics(_ sender: Any?) {
        onCopyDiagnostics()
    }

    @MainActor
    @objc private func copyShellHookCommand(_ sender: Any?) {
        onCopyShellHookCommand()
    }

    private func makeStatusImage() -> NSImage {
        if let image = NSImage(named: "codexPetTemplate") {
            image.isTemplate = true
            return image
        }
        let image = NSImage(size: NSSize(width: 18, height: 18))
        image.lockFocus()
        NSColor.labelColor.setStroke()
        let path = NSBezierPath(roundedRect: NSRect(x: 3, y: 3, width: 12, height: 12), xRadius: 3, yRadius: 3)
        path.lineWidth = 2
        path.stroke()
        NSBezierPath(ovalIn: NSRect(x: 6, y: 8, width: 2, height: 2)).fill()
        NSBezierPath(ovalIn: NSRect(x: 10, y: 8, width: 2, height: 2)).fill()
        image.unlockFocus()
        image.isTemplate = true
        return image
    }

    private func currentStatusMenuTitle() -> String {
        let summary = currentStatusSummary.trimmingCharacters(in: .whitespacesAndNewlines)
        let value = summary.isEmpty ? Localizer.text(.idle, language: language) : summary
        return "\(Localizer.text(.statusMenuCurrentStatus, language: language))：\(value)"
    }

    @MainActor
    private func refreshStatusButtonMetadata() {
        let hiddenStates = [
            isPetVisible ? nil : Localizer.text(.showPet, language: language),
            isTaskPanelVisible ? nil : Localizer.text(.showTaskPanel, language: language)
        ].compactMap { $0 }
        let suffix = hiddenStates.isEmpty ? "" : " · \(hiddenStates.joined(separator: " · "))"
        let label = "\(currentStatusMenuTitle())\(suffix)"
        statusItem.button?.toolTip = label
        statusItem.button?.setAccessibilityLabel(label)
    }

    @MainActor
    private func refreshHiddenCardsMenuState() {
        restoreHiddenCardsItem?.title = restoreHiddenStatusCardsTitle()
        restoreHiddenCardsItem?.isEnabled = hiddenStatusCardCount > 0
    }

    private func restoreHiddenStatusCardsTitle() -> String {
        let baseTitle = Localizer.text(.restoreHiddenStatusCards, language: language)
        guard hiddenStatusCardCount > 0 else { return baseTitle }
        switch language {
        case .zhHans:
            return "\(baseTitle)（\(hiddenStatusCardCount)）"
        case .en:
            return "\(baseTitle) (\(hiddenStatusCardCount))"
        }
    }

    deinit {
        if !didRemoveStatusItem {
            NSStatusBar.system.removeStatusItem(statusItem)
        }
    }
}
