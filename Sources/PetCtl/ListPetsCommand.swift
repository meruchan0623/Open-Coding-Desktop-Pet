import Foundation
import OpenCodingDesktopPetCore

enum ListPetsCommandError: Error, Equatable, CustomStringConvertible {
    case missingValue(String)
    case missingPetsRoot

    var description: String {
        switch self {
        case .missingValue(let option):
            return "missing value for \(option)"
        case .missingPetsRoot:
            return "missing pets root; pass --pets-root /path/to/pets"
        }
    }
}

struct ListPetsCommand {
    var arguments: [String]

    func run() throws {
        let petsRoot = try parsePetsRoot(arguments)
        let entries = try PetRegistry(petsRoot: petsRoot).allPetEntries()
        for entry in entries {
            let diagnostic = entry.diagnostic?.message ?? "n/a"
            print("\(entry.id)\t\(entry.displayName)\t\(entry.validationStatus.rawValue)\t\(diagnostic)")
        }
    }

    func parsePetsRoot(_ arguments: [String]) throws -> URL {
        var index = 0
        while index < arguments.count {
            let key = arguments[index]
            guard index + 1 < arguments.count else {
                throw ListPetsCommandError.missingValue(key)
            }
            let value = arguments[index + 1]
            if key == "--pets-root" {
                return URL(fileURLWithPath: value, isDirectory: true)
            }
            index += 2
        }
        throw ListPetsCommandError.missingPetsRoot
    }
}
