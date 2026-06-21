import Foundation
import OpenCodingDesktopPetCore

enum ImportPackageCommandError: Error, Equatable, CustomStringConvertible {
    case missingValue(String)
    case missingSource
    case missingDestination

    var description: String {
        switch self {
        case .missingValue(let option):
            return "missing value for \(option)"
        case .missingSource:
            return "missing package path; pass --input /path/to/package-or-pet.json"
        case .missingDestination:
            return "missing pets root; pass --pets-root /path/to/pets"
        }
    }
}

struct ImportPackageCommand {
    var arguments: [String]

    func run() throws {
        let options = try parseOptions(arguments)
        let result = try PetPackageImporter().importPackage(
            from: options.inputURL,
            into: options.petsRootURL
        )
        print("imported package: \(result.displayName)")
        print("id: \(result.id)")
        print("destination: \(result.destinationURL.path)")
    }

    func parseOptions(_ arguments: [String]) throws -> ImportPackageOptions {
        var inputPath: String?
        var petsRootPath: String?

        var index = 0
        while index < arguments.count {
            let key = arguments[index]
            guard index + 1 < arguments.count else {
                throw ImportPackageCommandError.missingValue(key)
            }
            let value = arguments[index + 1]
            switch key {
            case "--input":
                inputPath = value
            case "--pets-root":
                petsRootPath = value
            default:
                break
            }
            index += 2
        }

        guard let inputPath else {
            throw ImportPackageCommandError.missingSource
        }
        guard let petsRootPath else {
            throw ImportPackageCommandError.missingDestination
        }

        return ImportPackageOptions(
            inputURL: URL(fileURLWithPath: inputPath),
            petsRootURL: URL(fileURLWithPath: petsRootPath, isDirectory: true)
        )
    }
}

struct ImportPackageOptions: Equatable {
    var inputURL: URL
    var petsRootURL: URL
}
