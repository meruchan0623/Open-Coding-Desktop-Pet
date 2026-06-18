import Foundation
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("FrameSequenceAnimator")
struct FrameSequenceAnimatorTests {
    @Test("frame URLs are filtered and naturally sorted")
    func frameURLSorting() throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        for name in ["frame-10.png", "notes.txt", "frame-2.png", "frame-1.webp"] {
            FileManager.default.createFile(
                atPath: root.appendingPathComponent(name).path,
                contents: Data()
            )
        }

        let names = try FrameSequenceLayerAnimator.frameURLs(in: root).map(\.lastPathComponent)

        #expect(names == ["frame-1.webp", "frame-2.png", "frame-10.png"])
    }

    private func temporaryDirectory() throws -> URL {
        let url = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
