import AppKit

@MainActor
public final class OverlayWindowController: NSObject {
    private let window: NSPanel
    private let onPreferencesChanged: (OverlayPreferences) -> Void
    private var currentPreferences: OverlayPreferences
    private var initialMouseLocation: NSPoint?
    private var initialWindowFrame: NSRect?

    public init(
        preferences: OverlayPreferences,
        onInteractionEnd: @escaping (OverlayPreferences) -> Void = { _ in }
    ) {
        let adjustedPreferences = Self.adjusted(preferences)
        self.currentPreferences = adjustedPreferences
        self.onPreferencesChanged = onInteractionEnd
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
        window.contentView = DraggableContainerView(
            content: animationView,
            onInteractionStart: { [weak self] event, mode in self?.beginInteraction(event, mode: mode) },
            onDragMove: { [weak self] event in self?.continueDrag(event) },
            onResizeMove: { [weak self] event in self?.continueResize(event) },
            onInteractionEnd: { [weak self] event, _ in self?.endInteraction(event) }
        )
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
    }

    private func continueResize(_ event: NSEvent) {
        guard let initialMouseLocation, let initialWindowFrame else { return }
        let current = NSEvent.mouseLocation
        let delta = NSPoint(
            x: current.x - initialMouseLocation.x,
            y: current.y - initialMouseLocation.y
        )
        let minimumSize = NSSize(width: 72, height: 78)
        var width = max(minimumSize.width, initialWindowFrame.width + delta.x)
        var height = max(minimumSize.height, initialWindowFrame.height - delta.y)

        if currentPreferences.lockAspectRatio {
            (width, height) = constrainWindowSize(
                width: width,
                height: height,
                minimumSize: minimumSize
            )
        }

        let consumedYDelta = initialWindowFrame.height - height
        let frame = NSRect(
            x: initialWindowFrame.minX,
            y: initialWindowFrame.minY + consumedYDelta,
            width: width,
            height: height
        )
        window.setFrame(frame, display: true)
    }

    private func endInteraction(_ event: NSEvent) {
        guard initialMouseLocation != nil else { return }
        _ = event
        initialMouseLocation = nil
        initialWindowFrame = nil
        persistCurrentWindowFrame()
    }

    private func constrainWindowSize(width: CGFloat, height: CGFloat, minimumSize: NSSize) -> (CGFloat, CGFloat) {
        let widthChange = width - (initialWindowFrame?.width ?? width)
        let heightChange = height - (initialWindowFrame?.height ?? height)

        if abs(widthChange) >= abs(heightChange) {
            let constrainedHeight = width / OverlayPreferences.codexWindowAspectRatio
            if constrainedHeight >= minimumSize.height {
                return (width, constrainedHeight)
            }
            return (minimumSize.width, minimumSize.height)
        }

        let constrainedWidth = height * OverlayPreferences.codexWindowAspectRatio
        if constrainedWidth >= minimumSize.width {
            return (constrainedWidth, height)
        }
        return (minimumSize.width, minimumSize.height)
    }

    private func persistCurrentWindowFrame() {
        currentPreferences.frame = CodableRect(window.frame)
        onPreferencesChanged(currentPreferences)
    }

    private static func adjusted(_ preferences: OverlayPreferences) -> OverlayPreferences {
        var adjusted = preferences
        guard let constrainedFrame = constrainedFrame(preferences.frame.nsRect) else {
            adjusted.frame = OverlayPreferences.defaultFrame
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
    private let onInteractionStart: (NSEvent, InteractionMode) -> Void
    private let onDragMove: (NSEvent) -> Void
    private let onResizeMove: (NSEvent) -> Void
    private let onInteractionEnd: (NSEvent, InteractionMode) -> Void
    private var interactionMode: InteractionMode = .drag
    private let resizeHotspot: CGFloat = 18

    fileprivate init(
        content: NSView,
        onInteractionStart: @escaping (NSEvent, InteractionMode) -> Void,
        onDragMove: @escaping (NSEvent) -> Void,
        onResizeMove: @escaping (NSEvent) -> Void,
        onInteractionEnd: @escaping (NSEvent, InteractionMode) -> Void
    ) {
        self.onInteractionStart = onInteractionStart
        self.onDragMove = onDragMove
        self.onResizeMove = onResizeMove
        self.onInteractionEnd = onInteractionEnd
        super.init(frame: content.frame)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
        addSubview(content)
        content.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            content.leadingAnchor.constraint(equalTo: leadingAnchor),
            content.trailingAnchor.constraint(equalTo: trailingAnchor),
            content.topAnchor.constraint(equalTo: topAnchor),
            content.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func mouseDown(with event: NSEvent) {
        interactionMode = isResizePoint(convert(event.locationInWindow, from: nil)) ? .resize : .drag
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

    override func resetCursorRects() {
        super.resetCursorRects()
        addCursorRect(resizeRect, cursor: .resizeLeftRight)
    }

    private var resizeRect: NSRect {
        NSRect(
            x: bounds.maxX - resizeHotspot,
            y: bounds.minY,
            width: resizeHotspot,
            height: resizeHotspot
        )
    }

    private func isResizePoint(_ point: NSPoint) -> Bool {
        resizeRect.contains(point)
    }
}
