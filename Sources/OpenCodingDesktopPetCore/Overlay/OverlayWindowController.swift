import AppKit

@MainActor
public final class OverlayWindowController: NSObject {
    private let window: NSPanel
    private var onPreferencesChanged: (OverlayPreferences) -> Void
    private var onOpenSettings: () -> Void
    private var onCollapseToggled: (Bool) -> Void
    private var onTaskCardDismissed: (String) -> Void
    private var onDragStateChanged: (NormalizedPetState?) -> Void
    private var currentPreferences: OverlayPreferences
    private weak var containerView: DraggableContainerView?
    private var initialMouseLocation: NSPoint?
    private var initialWindowFrame: NSRect?
    private var initialPetContentWidth: Double?
    private var initialPetTopLeftScreenPoint: NSPoint?
    private var currentTaskPanelCards: [TaskPanelCardModel] = []

    public init(
        preferences: OverlayPreferences,
        onInteractionEnd: @escaping (OverlayPreferences) -> Void = { _ in },
        onOpenSettings: @escaping () -> Void = {},
        onDragStateChanged: @escaping (NormalizedPetState?) -> Void = { _ in }
    ) {
        let adjustedPreferences = Self.adjusted(preferences)
        self.currentPreferences = adjustedPreferences
        self.onPreferencesChanged = onInteractionEnd
        self.onOpenSettings = onOpenSettings
        self.onCollapseToggled = { _ in }
        self.onTaskCardDismissed = { _ in }
        self.onDragStateChanged = onDragStateChanged
        self.window = NSPanel(
            contentRect: adjustedPreferences.frame.nsRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        super.init()
        configureWindow()
    }

    public func show(animationView: NSView) {
        let container = DraggableContainerView(
            content: animationView,
            layout: taskPanelLayout(for: currentPreferences),
            showResizeHandle: currentPreferences.showResizeHandle,
            statusBubblePlacement: currentPreferences.statusBubblePlacement,
            petHorizontalAlignment: currentPreferences.petHorizontalAlignment,
            isStatusBubbleVisible: currentPreferences.showStatusBubble,
            language: currentPreferences.language,
            onOpenSettings: { [weak self] in self?.onOpenSettings() },
            onCollapseToggled: { [weak self] collapsed in
                guard let self else { return }
                self.currentPreferences.isTaskPanelCollapsed = collapsed
                self.resizeWindowToCurrentLayout(anchor: .petTopLeft)
                self.onCollapseToggled(collapsed)
            },
            onTaskCardDismissed: { [weak self] id in
                self?.onTaskCardDismissed(id)
            },
            onResizeReset: { [weak self] in _ = self?.resetPetContentWidthToDefault() },
            onLayoutReset: { [weak self] in
                guard let self else { return }
                _ = self.resetWindowLayout(to: self.currentPreferences)
            },
            onInteractionStart: { [weak self] event, mode in self?.beginInteraction(event, mode: mode) },
            onDragMove: { [weak self] event in self?.continueDrag(event) },
            onResizeMove: { [weak self] event in self?.continueResize(event) },
            onInteractionEnd: { [weak self] event, _ in self?.endInteraction(event) }
        )
        containerView = container
        window.contentView = container
        window.orderFrontRegardless()
    }

    public func toggleVisibility() {
        if window.isVisible {
            window.orderOut(nil)
        } else {
            window.orderFrontRegardless()
        }
    }

    public var isVisible: Bool {
        window.isVisible
    }

    public var currentFrame: CodableRect {
        currentPreferences.frame
    }

    var debugPetTopLeftScreenPoint: NSPoint? {
        currentPetTopLeftScreenPoint()
    }

    var debugResizeHandleCenterScreenPoint: NSPoint? {
        guard let containerView else { return nil }
        containerView.layoutSubtreeIfNeeded()
        let local = containerView.resizeHandleCenterInWindow
        return NSPoint(x: window.frame.minX + local.x, y: window.frame.minY + local.y)
    }

    var debugCurrentPetContentWidth: Double {
        currentPreferences.petContentWidth
    }

    func debugSimulateResizeDrag(mouseDelta delta: NSPoint) {
        initialMouseLocation = .zero
        initialWindowFrame = window.frame
        initialPetContentWidth = currentPreferences.petContentWidth
        initialPetTopLeftScreenPoint = currentPetTopLeftScreenPoint()
        applyResize(mouseDelta: delta)
        initialMouseLocation = nil
        initialWindowFrame = nil
        initialPetContentWidth = nil
        initialPetTopLeftScreenPoint = nil
        persistCurrentWindowFrame()
    }

    public func apply(preferences: OverlayPreferences) {
        let previousPlacement = currentPreferences.statusBubblePlacement
        currentPreferences.alwaysOnTop = preferences.alwaysOnTop
        currentPreferences.isClickThrough = preferences.isClickThrough
        currentPreferences.lockAspectRatio = preferences.lockAspectRatio
        currentPreferences.showResizeHandle = preferences.showResizeHandle
        currentPreferences.showStatusBubble = preferences.showStatusBubble
        currentPreferences.statusBubblePlacement = preferences.statusBubblePlacement
        currentPreferences.petHorizontalAlignment = preferences.petHorizontalAlignment
        currentPreferences.isTaskPanelCollapsed = preferences.isTaskPanelCollapsed
        currentPreferences.language = preferences.language
        currentPreferences.petContentWidth = OverlayPreferences.clampedPetContentWidth(preferences.petContentWidth)
        currentPreferences.taskPanelScale = OverlayPreferences.clampedTaskPanelScale(preferences.taskPanelScale)
        configureWindow()
        resizeWindowToCurrentLayout(keepingTopEdge: true)
        if previousPlacement != preferences.statusBubblePlacement {
            resizeWindowForPlacementChange(from: previousPlacement, to: preferences.statusBubblePlacement)
        }
        containerView?.setResizeHandleVisible(preferences.showResizeHandle)
        containerView?.setStatusBubbleVisible(preferences.showStatusBubble)
        containerView?.setStatusBubblePlacement(preferences.statusBubblePlacement)
        containerView?.setPetHorizontalAlignment(preferences.petHorizontalAlignment)
        containerView?.setLayout(taskPanelLayout(for: currentPreferences))
        containerView?.setLanguage(preferences.language)
    }

    public func updateStatusBubble(
        title: String,
        detail: String?,
        isLoading: Bool = false,
        severity: PetStatusSeverity = .normal,
        isVisible: Bool
    ) {
        let card = TaskPanelCardModel(
            id: "legacy-status-bubble",
            title: title,
            detail: detail,
            statusKind: isLoading ? .loading : .idle,
            severity: severity
        )
        updateTaskPanel(
            model: TaskPanelOverlayModel(
                cards: [card],
                isCollapsed: false,
                visualState: isLoading ? .running : .idle
            ),
            isVisible: isVisible
        )
    }

    public func updateTaskPanel(model: TaskPanelOverlayModel, isVisible: Bool) {
        currentTaskPanelCards = model.cards
        currentPreferences.isTaskPanelCollapsed = model.isCollapsed
        let petAnchor = currentPetTopLeftScreenPoint()
        containerView?.updateTaskPanel(
            model: model,
            isVisible: isVisible && currentPreferences.showStatusBubble
        )
        resizeWindowToCurrentLayout(anchor: petAnchor.map { .fixedPetTopLeft($0) } ?? .petTopLeft)
    }

    public func setDragStateHandler(_ handler: @escaping (NormalizedPetState?) -> Void) {
        onDragStateChanged = handler
    }

    public func setOpenSettingsHandler(_ handler: @escaping () -> Void) {
        onOpenSettings = handler
    }

    public func setCollapseToggledHandler(_ handler: @escaping (Bool) -> Void) {
        onCollapseToggled = handler
    }

    public func setTaskCardDismissHandler(_ handler: @escaping (String) -> Void) {
        onTaskCardDismissed = handler
    }

    public func setPreferencesChangedHandler(_ handler: @escaping (OverlayPreferences) -> Void) {
        onPreferencesChanged = handler
    }

    public func contextMenuTitles(language: AppLanguage) -> [String] {
        Self.makeContextMenu(language: language, target: self).items.compactMap { item in
            item.isSeparatorItem ? nil : item.title
        }
    }

    public func invokeContextMenuOpenSettings() {
        onOpenSettings()
    }

    public func invokeResizeHandleAccessibilityPress() -> Bool {
        containerView?.performResizeHandleAccessibilityPress() ?? false
    }

    public func invokeTaskCardDismissAccessibilityPress() -> Bool {
        containerView?.performTaskCardDismissAccessibilityPress() ?? false
    }

    @discardableResult
    public func resetPetContentWidthToDefault() -> OverlayPreferences? {
        guard currentPreferences.petContentWidth != OverlayPreferences.defaultPetContentWidth else {
            return nil
        }
        currentPreferences.petContentWidth = OverlayPreferences.defaultPetContentWidth
        containerView?.setLayout(taskPanelLayout(for: currentPreferences))
        resizeWindowToCurrentLayout(anchor: .petTopLeft)
        persistCurrentWindowFrame()
        return currentPreferences
    }

    @discardableResult
    public func resetWindowLayout(to preferences: OverlayPreferences) -> OverlayPreferences {
        let adjustedPreferences = Self.adjusted(preferences.resettingWindowLayout())
        currentPreferences = adjustedPreferences
        window.setFrame(adjustedPreferences.frame.nsRect, display: true)
        apply(preferences: adjustedPreferences)
        persistCurrentWindowFrame()
        return currentPreferences
    }

    fileprivate static func makeContextMenu(language: AppLanguage, target: AnyObject) -> NSMenu {
        let menu = NSMenu()
        let settingsItem = NSMenuItem(
            title: Localizer.text(.openSettings, language: language),
            action: #selector(DraggableContainerView.openSettingsFromContextMenu(_:)),
            keyEquivalent: ""
        )
        settingsItem.target = target
        menu.addItem(settingsItem)
        let resetSizeItem = NSMenuItem(
            title: Localizer.text(.resetPetSize, language: language),
            action: #selector(DraggableContainerView.resetPetSizeFromContextMenu(_:)),
            keyEquivalent: ""
        )
        resetSizeItem.target = target
        menu.addItem(resetSizeItem)
        let resetLayoutItem = NSMenuItem(
            title: Localizer.text(.resetWindowLayout, language: language),
            action: #selector(DraggableContainerView.resetWindowLayoutFromContextMenu(_:)),
            keyEquivalent: ""
        )
        resetLayoutItem.target = target
        menu.addItem(resetLayoutItem)
        return menu
    }

    private func configureWindow() {
        window.isOpaque = false
        window.backgroundColor = .clear
        window.level = currentPreferences.alwaysOnTop ? .floating : .normal
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        window.hasShadow = false
        window.ignoresMouseEvents = currentPreferences.isClickThrough
    }

    private func beginInteraction(_ event: NSEvent, mode: InteractionMode) {
        initialMouseLocation = NSEvent.mouseLocation
        initialWindowFrame = window.frame
        initialPetContentWidth = currentPreferences.petContentWidth
        initialPetTopLeftScreenPoint = currentPetTopLeftScreenPoint()
    }

    private func continueDrag(_ event: NSEvent) {
        guard let initialMouseLocation, let initialWindowFrame else { return }
        let current = NSEvent.mouseLocation
        let delta = NSPoint(
            x: current.x - initialMouseLocation.x,
            y: current.y - initialMouseLocation.y
        )
        window.setFrameOrigin(
            NSPoint(
                x: initialWindowFrame.origin.x + delta.x,
                y: initialWindowFrame.origin.y + delta.y
            )
        )
        if abs(delta.x) > 2 {
            onDragStateChanged(delta.x < 0 ? .draggingLeft : .draggingRight)
        }
    }

    private func continueResize(_ event: NSEvent) {
        guard let initialMouseLocation else { return }
        let current = NSEvent.mouseLocation
        let delta = NSPoint(
            x: current.x - initialMouseLocation.x,
            y: current.y - initialMouseLocation.y
        )
        applyResize(mouseDelta: delta)
    }

    private func applyResize(mouseDelta delta: NSPoint) {
        guard let initialWindowFrame,
              let initialPetContentWidth
        else { return }
        let resizeDelta = TaskPanelOverlayLayout.petContentWidthDelta(forMouseDelta: delta)
        currentPreferences.petContentWidth = OverlayPreferences.clampedPetContentWidth(
            initialPetContentWidth + Double(resizeDelta)
        )
        containerView?.setLayout(taskPanelLayout(for: currentPreferences))

        let windowSize = windowSize(for: currentPreferences)
        if let initialPetTopLeftScreenPoint {
            setWindowSize(windowSize, keepingPetTopLeftScreenPoint: initialPetTopLeftScreenPoint)
        } else {
            let topY = initialWindowFrame.maxY
            let frame = NSRect(
                x: initialWindowFrame.minX,
                y: topY - windowSize.height,
                width: windowSize.width,
                height: windowSize.height
            )
            window.setFrame(frame, display: true)
        }
    }

    private func endInteraction(_ event: NSEvent) {
        guard initialMouseLocation != nil else { return }
        _ = event
        initialMouseLocation = nil
        initialWindowFrame = nil
        initialPetContentWidth = nil
        initialPetTopLeftScreenPoint = nil
        onDragStateChanged(nil)
        persistCurrentWindowFrame()
    }

    private func persistCurrentWindowFrame() {
        currentPreferences.frame = CodableRect(window.frame)
        onPreferencesChanged(currentPreferences)
    }

    private func resizeWindowForPlacementChange(from previousPlacement: StatusBubblePlacement, to nextPlacement: StatusBubblePlacement) {
        let currentFrame = window.frame
        _ = previousPlacement
        let nextSize = windowSize(for: currentPreferences, placement: nextPlacement)
        let nextFrame = NSRect(
            x: currentFrame.minX,
            y: currentFrame.maxY - nextSize.height,
            width: nextSize.width,
            height: nextSize.height
        )
        window.setFrame(nextFrame, display: true)
        currentPreferences.frame = CodableRect(nextFrame)
        onPreferencesChanged(currentPreferences)
    }

    private func resizeWindowToCurrentLayout(keepingTopEdge: Bool) {
        resizeWindowToCurrentLayout(anchor: keepingTopEdge ? .topEdge : .bottomLeft)
    }

    private func resizeWindowToCurrentLayout(anchor: WindowResizeAnchor) {
        let currentFrame = window.frame
        let nextSize = windowSize(for: currentPreferences)
        let nextFrame: NSRect
        switch anchor {
        case .topEdge:
            nextFrame = NSRect(
                x: currentFrame.minX,
                y: currentFrame.maxY - nextSize.height,
                width: nextSize.width,
                height: nextSize.height
            )
        case .bottomLeft:
            nextFrame = NSRect(origin: currentFrame.origin, size: nextSize)
        case .petTopLeft:
            guard let petTopLeft = currentPetTopLeftScreenPoint() else {
                resizeWindowToCurrentLayout(anchor: .topEdge)
                return
            }
            setWindowSize(nextSize, keepingPetTopLeftScreenPoint: petTopLeft)
            return
        case .fixedPetTopLeft(let petTopLeft):
            setWindowSize(nextSize, keepingPetTopLeftScreenPoint: petTopLeft)
            return
        }
        guard nextFrame.size != currentFrame.size else { return }
        window.setFrame(nextFrame, display: true)
        currentPreferences.frame = CodableRect(nextFrame)
    }

    private func currentPetTopLeftScreenPoint() -> NSPoint? {
        guard let containerView else { return nil }
        containerView.layoutSubtreeIfNeeded()
        let local = containerView.petTopLeftInWindow
        return NSPoint(x: window.frame.minX + local.x, y: window.frame.minY + local.y)
    }

    private func setWindowSize(_ size: NSSize, keepingPetTopLeftScreenPoint petTopLeft: NSPoint) {
        let currentFrame = window.frame
        let measuringFrame = NSRect(origin: currentFrame.origin, size: size)
        if currentFrame.size != size {
            window.setFrame(measuringFrame, display: true)
        }
        guard let containerView else {
            currentPreferences.frame = CodableRect(window.frame)
            return
        }
        containerView.layoutSubtreeIfNeeded()
        let local = containerView.petTopLeftInWindow
        let nextFrame = NSRect(
            x: petTopLeft.x - local.x,
            y: petTopLeft.y - local.y,
            width: size.width,
            height: size.height
        )
        guard window.frame != nextFrame else {
            currentPreferences.frame = CodableRect(nextFrame)
            return
        }
        window.setFrame(nextFrame, display: true)
        currentPreferences.frame = CodableRect(nextFrame)
    }

    private func taskPanelLayout(for preferences: OverlayPreferences) -> TaskPanelOverlayLayout {
        TaskPanelOverlayLayout(
            petContentWidth: preferences.petContentWidth,
            taskPanelScale: preferences.taskPanelScale
        )
    }

    private func windowSize(for preferences: OverlayPreferences, placement: StatusBubblePlacement? = nil) -> NSSize {
        taskPanelLayout(for: preferences).estimatedWindowSize(
            placement: placement ?? preferences.statusBubblePlacement,
            isCollapsed: preferences.isTaskPanelCollapsed,
            isTaskPanelVisible: preferences.showStatusBubble,
            cards: currentTaskPanelCards,
            visibleCardCount: max(1, currentTaskPanelCards.count)
        )
    }

    private static func adjusted(_ preferences: OverlayPreferences) -> OverlayPreferences {
        var adjusted = preferences
        let size = TaskPanelOverlayLayout(
            petContentWidth: preferences.petContentWidth,
            taskPanelScale: preferences.taskPanelScale
        ).estimatedWindowSize(
            placement: preferences.statusBubblePlacement,
            isCollapsed: preferences.isTaskPanelCollapsed,
            isTaskPanelVisible: preferences.showStatusBubble
        )
        let expandedFrame = NSRect(origin: preferences.frame.nsRect.origin, size: size)
        guard let constrainedFrame = constrainedFrame(expandedFrame) else {
            let defaultSize = TaskPanelOverlayLayout.default.estimatedWindowSize(
                placement: preferences.statusBubblePlacement,
                isCollapsed: preferences.isTaskPanelCollapsed,
                isTaskPanelVisible: preferences.showStatusBubble
            )
            adjusted.frame = CodableRect(NSRect(origin: OverlayPreferences.defaultFrame.nsRect.origin, size: defaultSize))
            return adjusted
        }
        adjusted.frame = CodableRect(constrainedFrame)
        return adjusted
    }

    private static func constrainedFrame(_ frame: NSRect) -> NSRect? {
        guard let targetScreen = NSScreen.screens.first(where: { $0.visibleFrame.intersects(frame) }),
              targetScreen.visibleFrame.width > 0,
              targetScreen.visibleFrame.height > 0
        else {
            return nil
        }

        let visibleFrame = targetScreen.visibleFrame
        let clampedWidth = min(frame.width, visibleFrame.width)
        let clampedHeight = min(frame.height, visibleFrame.height)
        guard clampedWidth > 0, clampedHeight > 0 else {
            return nil
        }

        let clampedX = frame.minX.clamped(to: visibleFrame.minX...(visibleFrame.maxX - clampedWidth))
        let clampedY = frame.minY.clamped(to: visibleFrame.minY...(visibleFrame.maxY - clampedHeight))
        return NSRect(
            x: clampedX,
            y: clampedY,
            width: clampedWidth,
            height: clampedHeight
        )
    }
}

private enum WindowResizeAnchor {
    case topEdge
    case bottomLeft
    case petTopLeft
    case fixedPetTopLeft(NSPoint)
}

private extension Comparable {
    func clamped(to limits: ClosedRange<Self>) -> Self {
        if self < limits.lowerBound { return limits.lowerBound }
        if self > limits.upperBound { return limits.upperBound }
        return self
    }
}

private enum InteractionMode {
    case drag
    case resize
}

private final class DraggableContainerView: NSView {
    private var language: AppLanguage
    private let onOpenSettings: () -> Void
    private let onCollapseToggled: (Bool) -> Void
    private let onTaskCardDismissed: (String) -> Void
    private let onResizeReset: () -> Void
    private let onLayoutReset: () -> Void
    private let onInteractionStart: (NSEvent, InteractionMode) -> Void
    private let onDragMove: (NSEvent) -> Void
    private let onResizeMove: (NSEvent) -> Void
    private let onInteractionEnd: (NSEvent, InteractionMode) -> Void
    private var interactionMode: InteractionMode = .drag
    private let resizeHotspot: CGFloat = 18
    private let taskPanelView = TaskPanelOverlayView()
    private var isTaskPanelCollapsed = false

    fileprivate init(
        content: NSView,
        layout: TaskPanelOverlayLayout,
        showResizeHandle: Bool,
        statusBubblePlacement: StatusBubblePlacement,
        petHorizontalAlignment: PetHorizontalAlignment,
        isStatusBubbleVisible: Bool,
        language: AppLanguage,
        onOpenSettings: @escaping () -> Void,
        onCollapseToggled: @escaping (Bool) -> Void,
        onTaskCardDismissed: @escaping (String) -> Void,
        onResizeReset: @escaping () -> Void,
        onLayoutReset: @escaping () -> Void,
        onInteractionStart: @escaping (NSEvent, InteractionMode) -> Void,
        onDragMove: @escaping (NSEvent) -> Void,
        onResizeMove: @escaping (NSEvent) -> Void,
        onInteractionEnd: @escaping (NSEvent, InteractionMode) -> Void
    ) {
        self.language = language
        self.onOpenSettings = onOpenSettings
        self.onCollapseToggled = onCollapseToggled
        self.onTaskCardDismissed = onTaskCardDismissed
        self.onResizeReset = onResizeReset
        self.onLayoutReset = onLayoutReset
        self.onInteractionStart = onInteractionStart
        self.onDragMove = onDragMove
        self.onResizeMove = onResizeMove
        self.onInteractionEnd = onInteractionEnd
        super.init(frame: content.frame)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
        addSubview(taskPanelView)
        taskPanelView.translatesAutoresizingMaskIntoConstraints = false
        taskPanelView.installPetContent(content)
        taskPanelView.setLayout(layout)
        taskPanelView.setPlacement(statusBubblePlacement)
        taskPanelView.setPetHorizontalAlignment(petHorizontalAlignment)
        taskPanelView.setStatusPanelVisible(isStatusBubbleVisible, animated: false)
        taskPanelView.resizeButton.isHidden = !showResizeHandle
        taskPanelView.collapseButton.onAccessibilityPress = { [weak self] in
            self?.toggleTaskPanelCollapsed()
        }
        taskPanelView.onDismissCard = { [weak self] id in
            self?.onTaskCardDismissed(id)
        }
        taskPanelView.resizeButton.onAccessibilityPress = { [weak self] in
            self?.onResizeReset()
        }
        NSLayoutConstraint.activate([
            taskPanelView.leadingAnchor.constraint(equalTo: leadingAnchor),
            taskPanelView.trailingAnchor.constraint(equalTo: trailingAnchor),
            taskPanelView.topAnchor.constraint(equalTo: topAnchor),
            taskPanelView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        if isCollapsePoint(point) {
            toggleTaskPanelCollapsed()
            return
        }
        interactionMode = isResizePoint(point) ? .resize : .drag
        onInteractionStart(event, interactionMode)
    }

    override func mouseDragged(with event: NSEvent) {
        switch interactionMode {
        case .drag:
            onDragMove(event)
        case .resize:
            onResizeMove(event)
        }
    }

    override func mouseUp(with event: NSEvent) {
        onInteractionEnd(event, interactionMode)
    }

    override func rightMouseDown(with event: NSEvent) {
        NSMenu.popUpContextMenu(
            Self.makeContextMenu(language: language, target: self),
            with: event,
            for: self
        )
    }

    override func resetCursorRects() {
        super.resetCursorRects()
        addCursorRect(resizeRect, cursor: .resizeLeftRight)
    }

    fileprivate func updateStatusBubble(
        title: String,
        detail: String?,
        isLoading: Bool,
        severity: PetStatusSeverity,
        isVisible: Bool
    ) {
        let card = TaskPanelCardModel(
            id: "legacy-status-bubble",
            title: title,
            detail: detail,
            statusKind: isLoading ? .loading : .idle,
            severity: severity
        )
        updateTaskPanel(
            model: TaskPanelOverlayModel(cards: [card], isCollapsed: false, visualState: .running),
            isVisible: isVisible
        )
    }

    fileprivate func updateTaskPanel(model: TaskPanelOverlayModel, isVisible: Bool) {
        isTaskPanelCollapsed = model.isCollapsed
        taskPanelView.update(model: model)
        taskPanelView.setStatusPanelVisible(isVisible)
    }

    fileprivate func setStatusBubbleVisible(_ visible: Bool) {
        taskPanelView.setStatusPanelVisible(visible, animated: true)
    }

    fileprivate func performTaskCardDismissAccessibilityPress() -> Bool {
        taskPanelView.debugPerformDismissFirstCard()
    }

    fileprivate func setResizeHandleVisible(_ visible: Bool) {
        taskPanelView.resizeButton.isHidden = !visible
    }

    fileprivate func setStatusBubblePlacement(_ placement: StatusBubblePlacement) {
        taskPanelView.setPlacement(placement)
        invalidateIntrinsicContentSize()
        needsLayout = true
    }

    fileprivate func setPetHorizontalAlignment(_ alignment: PetHorizontalAlignment) {
        taskPanelView.setPetHorizontalAlignment(alignment)
        invalidateIntrinsicContentSize()
        needsLayout = true
    }

    fileprivate func setLayout(_ layout: TaskPanelOverlayLayout) {
        taskPanelView.setLayout(layout)
        invalidateIntrinsicContentSize()
        needsLayout = true
    }

    fileprivate func setLanguage(_ language: AppLanguage) {
        self.language = language
    }

    fileprivate var petTopLeftInWindow: NSPoint {
        taskPanelView.layoutSubtreeIfNeeded()
        return taskPanelView.debugPetTopLeftInWindow
    }

    fileprivate var resizeHandleCenterInWindow: NSPoint {
        taskPanelView.layoutSubtreeIfNeeded()
        return taskPanelView.debugResizeHandleCenterInWindow
    }

    fileprivate func performResizeHandleAccessibilityPress() -> Bool {
        guard !taskPanelView.resizeButton.isHidden else {
            return false
        }
        return taskPanelView.resizeButton.accessibilityPerformPress()
    }

    private var resizeRect: NSRect {
        let convertedButtonFrame = convert(taskPanelView.resizeButton.bounds, from: taskPanelView.resizeButton)
        return convertedButtonFrame.insetBy(dx: -resizeHotspot, dy: -resizeHotspot)
    }

    private func isResizePoint(_ point: NSPoint) -> Bool {
        resizeRect.contains(point)
    }

    private func isCollapsePoint(_ point: NSPoint) -> Bool {
        guard !taskPanelView.collapseButton.isHidden else { return false }
        let convertedButtonFrame = convert(taskPanelView.collapseButton.bounds, from: taskPanelView.collapseButton)
        return convertedButtonFrame.insetBy(dx: -8, dy: -8).contains(point)
    }

    private func toggleTaskPanelCollapsed() {
        isTaskPanelCollapsed.toggle()
        onCollapseToggled(isTaskPanelCollapsed)
    }

    fileprivate static func makeContextMenu(language: AppLanguage, target: AnyObject) -> NSMenu {
        OverlayWindowController.makeContextMenu(language: language, target: target)
    }

    @objc fileprivate func openSettingsFromContextMenu(_ sender: Any?) {
        onOpenSettings()
    }

    @objc fileprivate func resetPetSizeFromContextMenu(_ sender: Any?) {
        onResizeReset()
    }

    @objc fileprivate func resetWindowLayoutFromContextMenu(_ sender: Any?) {
        onLayoutReset()
    }
}

private final class StatusBubbleView: NSView {
    private let titleLabel = NSTextField(labelWithString: "")
    private let detailLabel = NSTextField(labelWithString: "")
    private let spinner = NSProgressIndicator()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.windowBackgroundColor.withAlphaComponent(0.92).cgColor
        layer?.cornerRadius = 10
        layer?.borderColor = NSColor.separatorColor.withAlphaComponent(0.50).cgColor
        layer?.borderWidth = 1
        layer?.shadowColor = NSColor.black.cgColor
        layer?.shadowOpacity = 0.22
        layer?.shadowRadius = 10
        layer?.shadowOffset = CGSize(width: 0, height: -2)

        let titleRow = NSStackView()
        titleRow.orientation = .horizontal
        titleRow.alignment = .centerY
        titleRow.spacing = 6
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.spacing = 3
        stack.edgeInsets = NSEdgeInsets(top: 7, left: 9, bottom: 7, right: 9)
        titleLabel.font = .systemFont(ofSize: 12, weight: .bold)
        titleLabel.lineBreakMode = .byTruncatingTail
        detailLabel.font = .monospacedSystemFont(ofSize: 10, weight: .medium)
        detailLabel.textColor = .secondaryLabelColor
        detailLabel.lineBreakMode = .byTruncatingTail
        spinner.style = .spinning
        spinner.controlSize = .small
        spinner.isDisplayedWhenStopped = false
        titleRow.addArrangedSubview(titleLabel)
        titleRow.addArrangedSubview(spinner)
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        spinner.setContentCompressionResistancePriority(.required, for: .horizontal)
        stack.addArrangedSubview(titleRow)
        stack.addArrangedSubview(detailLabel)
        addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        spinner.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            spinner.widthAnchor.constraint(equalToConstant: 12),
            spinner.heightAnchor.constraint(equalToConstant: 12),
            widthAnchor.constraint(greaterThanOrEqualToConstant: 112),
            widthAnchor.constraint(lessThanOrEqualToConstant: 240)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    fileprivate func update(title: String, detail: String?, isLoading: Bool, severity: PetStatusSeverity) {
        titleLabel.stringValue = title
        detailLabel.stringValue = detail ?? ""
        detailLabel.isHidden = detail?.isEmpty ?? true
        if isLoading {
            spinner.startAnimation(nil)
        } else {
            spinner.stopAnimation(nil)
        }
        apply(style: severity.bubbleStyle)
    }

    private func apply(style: PetStatusBubbleStyle) {
        layer?.backgroundColor = NSColor(hex: style.backgroundHex)?.withAlphaComponent(0.9).cgColor
        layer?.borderColor = NSColor(hex: style.borderHex)?.withAlphaComponent(0.76).cgColor
        titleLabel.textColor = NSColor(hex: style.titleHex) ?? .labelColor
        detailLabel.textColor = NSColor(hex: style.detailHex) ?? .secondaryLabelColor
    }
}

private extension NSColor {
    convenience init?(hex: String) {
        let raw = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        guard raw.count == 6, let value = Int(raw, radix: 16) else {
            return nil
        }
        self.init(
            red: CGFloat((value >> 16) & 0xFF) / 255.0,
            green: CGFloat((value >> 8) & 0xFF) / 255.0,
            blue: CGFloat(value & 0xFF) / 255.0,
            alpha: 1
        )
    }
}

private final class ResizeHandleView: NSView {
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.labelColor.withAlphaComponent(0.42).setStroke()
        for offset in [4.0, 8.0, 12.0] {
            let path = NSBezierPath()
            path.move(to: NSPoint(x: bounds.maxX - CGFloat(offset), y: bounds.minY + 2))
            path.line(to: NSPoint(x: bounds.maxX - 2, y: bounds.minY + CGFloat(offset)))
            path.lineWidth = 1.2
            path.stroke()
        }
    }
}
