import CoreGraphics
import Foundation

public struct SpritesheetFrame: Equatable, Sendable {
    public var row: Int
    public var column: Int
    public var duration: TimeInterval

    public init(row: Int, column: Int, duration: TimeInterval) {
        self.row = row
        self.column = column
        self.duration = duration
    }
}

public struct SpritesheetGeometry: Equatable, Sendable {
    public var columns: Int
    public var rows: Int
    public var cellWidth: Int
    public var cellHeight: Int

    public init(columns: Int = 12, rows: Int = 9, cellWidth: Int = 192, cellHeight: Int = 208) {
        self.columns = columns
        self.rows = rows
        self.cellWidth = cellWidth
        self.cellHeight = cellHeight
    }

    public var aspectRatio: CGFloat {
        CGFloat(cellWidth) / CGFloat(cellHeight)
    }
}
