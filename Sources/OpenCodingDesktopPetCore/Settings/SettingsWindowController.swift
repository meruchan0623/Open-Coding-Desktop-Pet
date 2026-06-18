import AppKit

@MainActor
public final class SettingsWindowController {
    private let window: NSWindow
    private let textView: NSTextView

    public init() {
        self.window = NSWindow(
            contentRect: NSRect(x: 240, y: 240, width: 620, height: 420),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Open Coding Desktop Pet Settings"
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false

        self.textView = NSTextView(frame: .zero)
        textView.isEditable = false
        textView.isSelectable = true
        textView.string = ""
        textView.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        textView.backgroundColor = .textBackgroundColor
        textView.drawsBackground = true

        let scrollView = NSScrollView(frame: NSRect(x: 0, y: 0, width: 620, height: 420))
        scrollView.documentView = textView
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.borderType = .bezelBorder

        window.contentView = scrollView
        window.center()
    }

    public func update(text: String) {
        textView.string = text
    }

    public func show() {
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
