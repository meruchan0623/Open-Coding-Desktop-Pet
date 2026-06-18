import AppKit

public struct CodableRect: Codable, Equatable, Sendable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    public init(_ rect: NSRect) {
        self.x = rect.origin.x
        self.y = rect.origin.y
        self.width = rect.size.width
        self.height = rect.size.height
    }

    public var nsRect: NSRect {
        NSRect(x: x, y: y, width: width, height: height)
    }
}

public struct OverlayPreferences: Codable, Equatable, Sendable {
    public var frame: CodableRect
    public var alwaysOnTop: Bool
    public var isClickThrough: Bool
    public var lockAspectRatio: Bool

    public static let codexWindowAspectRatio: Double = 192.0 / 208.0
    public static let defaultFrame = CodableRect(
        x: 240,
        y: 240,
        width: 128,
        height: 138.66666666666666
    )
    public static let `default` = OverlayPreferences(
        frame: defaultFrame,
        alwaysOnTop: true,
        isClickThrough: false,
        lockAspectRatio: true
    )

    public init(
        frame: CodableRect = OverlayPreferences.defaultFrame,
        alwaysOnTop: Bool = true,
        isClickThrough: Bool = false,
        lockAspectRatio: Bool = true
    ) {
        self.frame = frame
        self.alwaysOnTop = alwaysOnTop
        self.isClickThrough = isClickThrough
        self.lockAspectRatio = lockAspectRatio
    }
}
