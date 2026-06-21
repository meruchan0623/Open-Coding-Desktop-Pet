import AppKit
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("AnimationEngine")
@MainActor
struct AnimationEngineTests {
    @Test("placeholder keeps a neutral body color for failed state")
    func placeholderDoesNotUseRedBodyForFailedState() {
        let engine = AnimationEngine(package: .placeholder)

        engine.apply(state: .failed)

        let placeholderLayer = engine.view.layer?.sublayers?.compactMap { $0 as? CAShapeLayer }.last
        #expect(placeholderLayer?.fillColor != NSColor.systemRed.cgColor)
    }

    @Test("placeholder renders as a multi-layer pet silhouette")
    func placeholderUsesMultipleShapeLayers() {
        let engine = AnimationEngine(package: .placeholder)

        engine.apply(state: .running)

        let shapeLayerCount = engine.view.layer?.sublayers?.recursiveShapeLayerCount() ?? 0
        #expect(shapeLayerCount >= 5)
    }

    @Test("content scale expands animation layers around the view center")
    func contentScaleExpandsAnimationLayersAroundCenter() {
        let engine = AnimationEngine(package: .placeholder)
        engine.view.frame = NSRect(x: 0, y: 0, width: 200, height: 100)

        engine.applyContentScale(1.20)
        engine.layout()

        let animationFrames = engine.view.layer?.sublayers?.prefix(3).map(\.frame) ?? []
        #expect(animationFrames.count == 3)
        for frame in animationFrames {
            #expect(abs(frame.origin.x - -20) < 0.001)
            #expect(abs(frame.origin.y - -10) < 0.001)
            #expect(abs(frame.width - 240) < 0.001)
            #expect(abs(frame.height - 120) < 0.001)
        }
    }

    @Test("content scale one keeps animation layers at view bounds")
    func contentScaleOneKeepsAnimationLayersAtBounds() {
        let engine = AnimationEngine(package: .placeholder)
        engine.view.frame = NSRect(x: 0, y: 0, width: 200, height: 100)

        engine.applyContentScale(1.20)
        engine.layout()
        engine.applyContentScale(1.0)
        engine.layout()

        let animationFrames = engine.view.layer?.sublayers?.prefix(3).map(\.frame) ?? []
        #expect(animationFrames.count == 3)
        for frame in animationFrames {
            #expect(abs(frame.origin.x) < 0.001)
            #expect(abs(frame.origin.y) < 0.001)
            #expect(abs(frame.width - 200) < 0.001)
            #expect(abs(frame.height - 100) < 0.001)
        }
    }

    @Test("spritesheet packages render cropped frames through the engine")
    func spritesheetPackageRendersCroppedFrames() throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let spritesheetURL = root.appendingPathComponent("spritesheet.png")
        try writePNG(width: 192 * 8, height: 208 * 9, to: spritesheetURL)
        let package = PetPackage(
            id: "sprite-pet",
            displayName: "Sprite Pet",
            description: "Test pet",
            rootURL: root,
            codexSpritesheetURL: spritesheetURL,
            animations: [
                .idle: AnimationManifest(
                    type: .spritesheet,
                    file: "spritesheet.png",
                    columns: 8,
                    rows: 9,
                    cellWidth: 192,
                    cellHeight: 208
                )
            ]
        )
        let engine = AnimationEngine(package: package)

        engine.apply(state: .idle)

        let spriteLayer = try #require(engine.view.layer?.sublayers?.first)
        let spriteContents = spriteLayer.contents as! CGImage
        #expect(spriteContents.width == 192)
        #expect(spriteContents.height == 208)
        #expect(spriteLayer.contentsRect == CGRect(x: 0, y: 0, width: 1, height: 1))
    }

    private func temporaryDirectory() throws -> URL {
        let url = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func writePNG(width: Int, height: Int, to url: URL) throws {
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
        let data = rep.representation(using: .png, properties: [:])!
        try data.write(to: url)
    }
}

private extension Array where Element == CALayer {
    func recursiveShapeLayerCount() -> Int {
        reduce(0) { count, layer in
            let ownCount = layer is CAShapeLayer ? 1 : 0
            return count + ownCount + (layer.sublayers?.recursiveShapeLayerCount() ?? 0)
        }
    }
}
