import AppKit
import Foundation
import QuartzCore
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

    @Test("Codex geometry matches current 12 by 9 pet contract")
    func codexGeometryContract() {
        let geometry = SpritesheetAnimator.codexGeometry

        #expect(geometry.columns == 12)
        #expect(geometry.rows == 9)
        #expect(geometry.cellWidth == 192)
        #expect(geometry.cellHeight == 208)
    }

    @Test("Codex waiting state uses row 6")
    func waitingFrames() {
        let frames = SpritesheetAnimator.codexFrames(for: .waiting)

        #expect(frames.count == 6)
        #expect(frames.allSatisfy { $0.row == 6 })
    }

    @Test("Codex-compatible 8 by 9 spritesheets use state atlas rows")
    func eightByNineSpritesheetsUseStateRows() {
        let geometry = SpritesheetGeometry(columns: 8, rows: 9, cellWidth: 192, cellHeight: 208)
        let expectations: [(NormalizedPetState, Int, Int)] = [
            (.running, 7, 6),
            (.waiting, 6, 6),
            (.failed, 5, 8),
            (.review, 8, 6),
            (.waving, 3, 4),
            (.jumping, 4, 5),
            (.draggingLeft, 2, 8),
            (.draggingRight, 1, 8)
        ]

        for (state, row, count) in expectations {
            let frames = SpritesheetAnimator.frames(for: state, geometry: geometry)

            #expect(frames.count == count)
            #expect(frames.allSatisfy { $0.row == row })
        }
    }

    @Test("undersized spritesheets fall back to idle row")
    func undersizedSpritesheetsFallBackToIdleRow() {
        let geometry = SpritesheetGeometry(columns: 8, rows: 5, cellWidth: 192, cellHeight: 208)
        let failedFrames = SpritesheetAnimator.frames(for: .failed, geometry: geometry)
        let waitingFrames = SpritesheetAnimator.frames(for: .waiting, geometry: geometry)

        #expect(failedFrames.count == 6)
        #expect(failedFrames.allSatisfy { $0.row == 0 })
        #expect(waitingFrames.allSatisfy { $0.row == 0 })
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

        #expect(abs(rect.origin.x - (2.0 / 12.0)) < 0.0001)
        #expect(abs(rect.origin.y - (9.0 - 4.0 - 1.0) / 9.0) < 0.0001)
        #expect(abs(rect.width - (1.0 / 12.0)) < 0.0001)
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

    @MainActor
    @Test("spritesheet frame changes do not animate through neighboring cells")
    func contentsRectImplicitAnimationIsDisabled() {
        let layer = CALayer()
        _ = SpritesheetLayerAnimator(layer: layer)

        #expect(layer.actions?["contents"] is NSNull)
        #expect(layer.actions?["contentsRect"] is NSNull)
    }

    @MainActor
    @Test("spritesheet playback swaps cropped frame images instead of sliding the atlas")
    func playbackUsesCroppedFrameImages() {
        let layer = CALayer()
        let animator = SpritesheetLayerAnimator(layer: layer)
        let atlas = makeTestAtlas(width: 20, height: 10)

        animator.setImage(atlas)
        animator.play(
            state: .idle,
            geometry: SpritesheetGeometry(columns: 2, rows: 1, cellWidth: 10, cellHeight: 10)
        )

        let renderedFrame = layer.contents as! CGImage
        #expect(renderedFrame.width == 10)
        #expect(renderedFrame.height == 10)
        #expect(layer.contentsRect == CGRect(x: 0, y: 0, width: 1, height: 1))
    }

    @MainActor
    @Test("spritesheet loading does not expose the full atlas before playback")
    func setImageDoesNotExposeFullAtlas() {
        let layer = CALayer()
        let animator = SpritesheetLayerAnimator(layer: layer)
        let atlas = makeTestAtlas(width: 20, height: 10)

        animator.setImage(atlas)

        #expect(layer.contents == nil)
        #expect(layer.contentsRect == CGRect(x: 0, y: 0, width: 1, height: 1))
    }

    @MainActor
    @Test("spritesheet playback keeps contents rect static while timers advance")
    func playbackKeepsContentsRectStaticWhileTimersAdvance() {
        let layer = CALayer()
        let animator = SpritesheetLayerAnimator(layer: layer)
        let atlas = makeTestAtlas(width: 20, height: 10)

        animator.setImage(atlas)
        animator.play(
            state: .idle,
            geometry: SpritesheetGeometry(columns: 2, rows: 1, cellWidth: 10, cellHeight: 10)
        )

        RunLoop.main.run(until: Date().addingTimeInterval(0.32))
        let renderedFrame = layer.contents as! CGImage

        #expect(renderedFrame.width == 10)
        #expect(renderedFrame.height == 10)
        #expect(layer.contentsRect == CGRect(x: 0, y: 0, width: 1, height: 1))
    }

    @MainActor
    @Test("spritesheet playback infers frame size from atlas pixels")
    func playbackInfersFrameSizeFromAtlasPixels() {
        let layer = CALayer()
        let animator = SpritesheetLayerAnimator(layer: layer)
        let atlas = makeTestAtlas(width: 20, height: 10)

        animator.setImage(atlas)
        animator.play(
            state: .idle,
            geometry: SpritesheetGeometry(columns: 2, rows: 1, cellWidth: 100, cellHeight: 100)
        )

        let renderedFrame = layer.contents as! CGImage
        #expect(renderedFrame.width == 10)
        #expect(renderedFrame.height == 10)
        #expect(layer.contentsRect == CGRect(x: 0, y: 0, width: 1, height: 1))
    }

    @MainActor
    @Test("spritesheet playback does not expose the full atlas when frames cannot be cropped")
    func playbackClearsContentsWhenCroppingFails() {
        let layer = CALayer()
        let animator = SpritesheetLayerAnimator(layer: layer)
        let atlas = makeTestAtlas(width: 20, height: 10)

        animator.setImage(atlas)
        animator.play(
            state: .idle,
            geometry: SpritesheetGeometry(columns: 0, rows: 0, cellWidth: 100, cellHeight: 100)
        )

        #expect(layer.contents == nil)
        #expect(layer.contentsRect == CGRect(x: 0, y: 0, width: 1, height: 1))
    }

    private func makeTestAtlas(width: Int, height: Int) -> NSImage {
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: width,
            pixelsHigh: height,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        )!
        let image = NSImage(size: NSSize(width: width, height: height))
        image.addRepresentation(rep)
        return image
    }
}
