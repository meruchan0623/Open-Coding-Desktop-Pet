import Foundation

public struct FFmpegCommand: Equatable, Sendable {
    public var executable: URL
    public var arguments: [String]

    public init(executable: URL, arguments: [String]) {
        self.executable = executable
        self.arguments = arguments
    }
}

public enum FFmpegVideoImporterError: Error, Equatable {
    case ffmpegFailed(String)
}

public struct FFmpegVideoImporter {
    public init() {}

    public func makeExtractionCommand(
        inputURL: URL,
        outputDirectory: URL,
        keyColor: String,
        similarity: Double,
        blend: Double,
        fps: Double
    ) -> FFmpegCommand {
        let outputPattern = outputDirectory.appendingPathComponent("%04d.png").path
        return FFmpegCommand(
            executable: URL(fileURLWithPath: "/usr/bin/env"),
            arguments: [
                "ffmpeg",
                "-y",
                "-i", inputURL.path,
                "-vf", "fps=\(Int(fps)),colorkey=0x\(keyColor):\(similarity):\(blend),format=rgba",
                outputPattern
            ]
        )
    }

    public func extractFrames(
        inputURL: URL,
        outputDirectory: URL,
        keyColor: String,
        similarity: Double = 0.28,
        blend: Double = 0.12,
        fps: Double = 30
    ) throws {
        try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
        let command = makeExtractionCommand(
            inputURL: inputURL,
            outputDirectory: outputDirectory,
            keyColor: keyColor,
            similarity: similarity,
            blend: blend,
            fps: fps
        )

        let process = Process()
        process.executableURL = command.executable
        process.arguments = command.arguments
        let stderr = Pipe()
        process.standardError = stderr
        try process.run()
        process.waitUntilExit()

        guard process.terminationStatus == 0 else {
            let errorText = String(
                data: stderr.fileHandleForReading.readDataToEndOfFile(),
                encoding: .utf8
            ) ?? ""
            throw FFmpegVideoImporterError.ffmpegFailed(errorText)
        }
    }
}
