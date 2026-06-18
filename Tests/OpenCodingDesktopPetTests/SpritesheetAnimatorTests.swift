import Foundation
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("SpritesheetAnimator")
struct SpritesheetAnimatorTests {
    @Test("Codex running state uses row 7 and 6 frames")
    func runningFrames() {
        let frames = SpritesheetAnimator.codexFrames(for: .running)

        #expect(frames.count == 6)
        #expect(frames.first?.row == 7)
        #expect(frames.first?.column == 0)
        #expect(frames.last?.column == 5)
    }

    @Test("Codex waiting state uses row 6")
    func waitingFrames() {
        let frames = SpritesheetAnimator.codexFrames(for: .waiting)

        #expect(frames.count == 6)
        #expect(frames.allSatisfy { $0.row == 6 })
    }

    @Test("Codex dragging states use directional running rows")
    func directionalDraggingFrames() {
        let left = SpritesheetAnimator.codexFrames(for: .draggingLeft)
        let right = SpritesheetAnimator.codexFrames(for: .draggingRight)

        #expect(left.count == 8)
        #expect(right.count == 8)
        #expect(left.allSatisfy { $0.row == 2 })
        #expect(right.allSatisfy { $0.row == 1 })
    }

    @Test("contents rect uses normalized atlas coordinates")
    func contentsRect() {
        let frame = SpritesheetFrame(row: 4, column: 2, duration: 0.1)
        let rect = SpritesheetAnimator.contentsRect(frame: frame)

        #expect(abs(rect.origin.x - 0.25) < 0.0001)
        #expect(abs(rect.origin.y - (9.0 - 4.0 - 1.0) / 9.0) < 0.0001)
        #expect(abs(rect.width - 0.125) < 0.0001)
        #expect(abs(rect.height - (1.0 / 9.0)) < 0.0001)
    }

    @Test("contents rect supports top-left and bottom-left origins")
    func contentsRectOrigins() {
        let geometry = SpritesheetGeometry(columns: 8, rows: 9, cellWidth: 192, cellHeight: 208)
        let firstRow = SpritesheetFrame(row: 0, column: 0, duration: 0.1)
        let lastRow = SpritesheetFrame(row: 8, column: 0, duration: 0.1)

        let topFirst = SpritesheetAnimator.contentsRect(frame: firstRow, geometry: geometry, origin: .topLeft)
        let bottomFirst = SpritesheetAnimator.contentsRect(frame: firstRow, geometry: geometry, origin: .bottomLeft)
        let topLast = SpritesheetAnimator.contentsRect(frame: lastRow, geometry: geometry, origin: .topLeft)

        #expect(abs(topFirst.origin.y - (8.0 / 9.0)) < 0.0001)
        #expect(abs(bottomFirst.origin.y) < 0.0001)
        #expect(abs(topLast.origin.y) < 0.0001)
    }
}
