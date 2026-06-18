import Foundation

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
        print("ready to import \(options.inputPath) as \(options.stateRawValue) into \(options.packagePath)")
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
