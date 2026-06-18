import Foundation
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("SpritesheetParity")
struct SpritesheetParityTests {
    @Test("Codex expressive rows match known atlas")
    func expressiveRows() {
        let waving = SpritesheetAnimator.codexFrames(for: .waving)
        let jumping = SpritesheetAnimator.codexFrames(for: .jumping)

        #expect(waving.count == 4)
        #expect(waving.allSatisfy { $0.row == 3 })
        #expect(jumping.count == 5)
        #expect(jumping.allSatisfy { $0.row == 4 })
    }

    @Test("contents rect can use CSS top-origin atlas coordinates")
    func topOriginContentsRect() {
        let rect = SpritesheetAnimator.contentsRect(
            frame: SpritesheetFrame(row: 0, column: 0, duration: 0.1),
            geometry: .init(columns: 8, rows: 9, cellWidth: 192, cellHeight: 208),
            origin: .topLeft
        )

        #expect(abs(rect.origin.y - (8.0 / 9.0)) < 0.0001)
    }
}
