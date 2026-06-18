import Foundation
import OpenCodingDesktopPetCore

enum ImportVideoCommandError: Error, Equatable, CustomStringConvertible {
    case missingValue(String)

    var description: String {
        switch self {
        case .missingValue(let option):
            return "missing value for \(option)"
        }
    }
}

struct ImportVideoCommand {
    var arguments: [String]

    func run() throws {
        let options = try parseOptions(arguments)
        guard let state = NormalizedPetState(rawValue: options.stateRawValue) else {
            print("Unknown state: \(options.stateRawValue)")
            exit(2)
        }

        let packageURL = URL(fileURLWithPath: options.packagePath, isDirectory: true)
        let frameDirectoryName = "animations/\(options.stateRawValue)/frames"
        let frameDirectoryURL = packageURL.appendingPathComponent(frameDirectoryName, isDirectory: true)

        try FFmpegVideoImporter().extractFrames(
            inputURL: URL(fileURLWithPath: options.inputPath),
            outputDirectory: frameDirectoryURL,
            keyColor: options.keyColor,
            fps: options.fps
        )

        try AssetPackageWriter().writeAnimationManifest(
            packageURL: packageURL,
            state: state,
            frameDirectory: frameDirectoryName,
            fps: options.fps
        )

        let report = AssetQualityReport(
            state: options.stateRawValue,
            loopSeamScore: 0,
            alphaCoverage: 0,
            greenSpillScore: 0,
            frameCount: try FrameSequenceLayerAnimator.frameURLs(in: frameDirectoryURL).count,
            fps: options.fps,
            warnings: [
                "Frame count was recorded. Alpha coverage and green spill are intentionally reported as 0 in this first CLI slice."
            ]
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(report)
        try data.write(
            to: packageURL.appendingPathComponent("animations/\(options.stateRawValue)/asset-report.json"),
            options: .atomic
        )
        print("imported \(report.frameCount) frames for \(options.stateRawValue)")
    }

    func parseOptions(_ arguments: [String]) throws -> ImportVideoOptions {
        var state: String?
        var input: String?
        var package: String?
        var keyColor = "00FF00"
        var fps = 30.0

        var index = 0
        while index < arguments.count {
            let key = arguments[index]
            guard index + 1 < arguments.count else {
                throw ImportVideoCommandError.missingValue(key)
            }
            let value = arguments[index + 1]
            switch key {
            case "--state":
                state = value
            case "--input":
                input = value
            case "--package":
                package = value
            case "--key-color":
                keyColor = value
            case "--fps":
                fps = Double(value) ?? 30
            default:
                break
            }
            index += 2
        }

        guard let state else { throw ImportVideoCommandError.missingValue("--state") }
        guard let input else { throw ImportVideoCommandError.missingValue("--input") }
        guard let package else { throw ImportVideoCommandError.missingValue("--package") }

        return ImportVideoOptions(
            stateRawValue: state,
            inputPath: input,
            packagePath: package,
            keyColor: keyColor,
            fps: fps
        )
    }
}

struct ImportVideoOptions: Equatable {
    var stateRawValue: String
    var inputPath: String
    var packagePath: String
    var keyColor: String
    var fps: Double
}
