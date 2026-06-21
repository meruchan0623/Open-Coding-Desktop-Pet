import Foundation
import AppKit
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("PetPackageLoader")
struct PetPackageLoaderTests {
    @Test("loads Codex-compatible pet package")
    func loadCodexPackage() throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        try """
        {
          "displayName": "Meru",
          "description": "Test pet",
          "spritesheetPath": "spritesheet.png"
        }
        """.write(to: root.appendingPathComponent("pet.json"), atomically: true, encoding: .utf8)
        FileManager.default.createFile(atPath: root.appendingPathComponent("spritesheet.png").path, contents: Data())

        let package = try PetPackageLoader().loadPackage(at: root)

        #expect(package.id == root.lastPathComponent)
        #expect(package.displayName == "Meru")
        #expect(package.codexSpritesheetURL?.lastPathComponent == "spritesheet.png")
        #expect(package.animations[.running]?.type == .spritesheet)
    }

    @Test("loads new animation manifest package")
    func loadManifestPackage() throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        try """
        {
          "id": "video-pet",
          "displayName": "Video Pet",
          "description": "Test pet"
        }
        """.write(to: root.appendingPathComponent("pet.json"), atomically: true, encoding: .utf8)

        let idle = root.appendingPathComponent("animations/idle", isDirectory: true)
        try FileManager.default.createDirectory(at: idle, withIntermediateDirectories: true)
        try """
        {
          "type": "video-loop",
          "file": "loop.mov",
          "fps": 30,
          "loopMode": "crossfade",
          "crossfadeDurationMs": 240,
          "scaleMode": "fit"
        }
        """.write(to: idle.appendingPathComponent("animation.json"), atomically: true, encoding: .utf8)

        let package = try PetPackageLoader().loadPackage(at: root)

        #expect(package.id == "video-pet")
        #expect(package.animations[.idle]?.type == .videoLoop)
        #expect(package.animations[.idle]?.crossfadeDurationMs == 240)
    }

    @Test("fills missing manifest states from spritesheet fallback")
    func fillsMissingManifestStatesFromSpritesheet() throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        try """
        {
          "displayName": "Hybrid Pet",
          "description": "Test pet",
          "spritesheetPath": "spritesheet.png"
        }
        """.write(to: root.appendingPathComponent("pet.json"), atomically: true, encoding: .utf8)
        FileManager.default.createFile(atPath: root.appendingPathComponent("spritesheet.png").path, contents: Data())

        let idle = root.appendingPathComponent("animations/idle", isDirectory: true)
        try FileManager.default.createDirectory(at: idle, withIntermediateDirectories: true)
        try """
        {
          "type": "video-loop",
          "file": "loop.mov",
          "fps": 30,
          "loopMode": "loop",
          "scaleMode": "fit"
        }
        """.write(to: idle.appendingPathComponent("animation.json"), atomically: true, encoding: .utf8)

        let package = try PetPackageLoader().loadPackage(at: root)

        #expect(package.animations[.idle]?.type == .videoLoop)
        #expect(package.animations[.waving]?.type == .spritesheet)
        #expect(package.animations[.jumping]?.type == .spritesheet)
    }

    @Test("spritesheet fallback infers atlas columns from image dimensions")
    func fallbackSpritesheetInfersAtlasColumns() throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        try """
        {
          "displayName": "Photo Pet",
          "description": "Test pet",
          "spritesheetPath": "spritesheet.png"
        }
        """.write(to: root.appendingPathComponent("pet.json"), atomically: true, encoding: .utf8)
        try writePNG(
            width: 192 * 8,
            height: 208 * 9,
            to: root.appendingPathComponent("spritesheet.png")
        )

        let package = try PetPackageLoader().loadPackage(at: root)

        #expect(package.animations[.failed]?.columns == 8)
        #expect(package.animations[.failed]?.rows == 9)
        #expect(package.animations[.failed]?.cellWidth == 192)
        #expect(package.animations[.failed]?.cellHeight == 208)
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
        )
        guard let data = rep?.representation(using: .png, properties: [:]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        try data.write(to: url)
    }
}
