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
        onPreferencesChanged: @escaping (OverlayPreferences) -> Void = { _ in }
    ) {
        self.currentPreferences = preferences
        self.window = NSPanel(
            contentRect: preferences.frame.nsRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        self.onPreferencesChanged = onPreferencesChanged
        super.init()
        configureWindow()
    }

    public func show(animationView: NSView) {
        window.contentView = DraggableContainerView(
            content: animationView,
            onInteractionStart: { [weak self] event, _ in self?.beginInteraction(event) },
            onDragMove: { [weak self] event in self?.continueDrag(event) },
            onResizeMove: { [weak self] event in self?.continueResize(event) }
        )
        window.orderFrontRegardless()
    }

    private func configureWindow() {
        window.isOpaque = false
        window.backgroundColor = .clear
        window.level = currentPreferences.alwaysOnTop ? .floating : .normal
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        window.hasShadow = false
        window.ignoresMouseEvents = currentPreferences.isClickThrough
    }

    private func beginInteraction(_ event: NSEvent) {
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
        persistCurrentWindowFrame()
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
}

private enum InteractionMode {
    case drag
    case resize
}

private final class DraggableContainerView: NSView {
    private let onInteractionStart: (NSEvent, InteractionMode) -> Void
    private let onDragMove: (NSEvent) -> Void
    private let onResizeMove: (NSEvent) -> Void
    private var interactionMode: InteractionMode = .drag
    private let resizeHotspot: CGFloat = 18

    fileprivate init(
        content: NSView,
        onInteractionStart: @escaping (NSEvent, InteractionMode) -> Void,
        onDragMove: @escaping (NSEvent) -> Void,
        onResizeMove: @escaping (NSEvent) -> Void
    ) {
        self.onInteractionStart = onInteractionStart
        self.onDragMove = onDragMove
        self.onResizeMove = onResizeMove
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
