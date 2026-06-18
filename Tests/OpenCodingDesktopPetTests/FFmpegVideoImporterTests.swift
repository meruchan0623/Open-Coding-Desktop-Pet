import Foundation
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("FFmpegVideoImporter")
struct FFmpegVideoImporterTests {
    @Test("builds colorkey extraction command")
    func buildsCommand() {
        let importer = FFmpegVideoImporter()
        let command = importer.makeExtractionCommand(
            inputURL: URL(fileURLWithPath: "/tmp/input.mp4"),
            outputDirectory: URL(fileURLWithPath: "/tmp/frames", isDirectory: true),
            keyColor: "00FF00",
            similarity: 0.28,
            blend: 0.12,
            fps: 30
        )

        #expect(command.executable.path == "/usr/bin/env")
        #expect(command.arguments.contains("ffmpeg"))
        #expect(command.arguments.contains("-i"))
        #expect(command.arguments.contains("/tmp/input.mp4"))
        #expect(command.arguments.contains { $0.contains("colorkey=0x00FF00:0.28:0.12") })
        #expect(command.arguments.contains { $0.contains("fps=30") })
    }
}
