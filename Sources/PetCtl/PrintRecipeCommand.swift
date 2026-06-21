import Foundation
import OpenCodingDesktopPetCore

enum PrintRecipeCommandError: Error, Equatable, CustomStringConvertible {
    case missingValue(String)

    var description: String {
        switch self {
        case .missingValue(let option):
            return "missing value for \(option)"
        }
    }
}

struct PrintRecipeCommand {
    var arguments: [String]

    func run() throws {
        let options = try parseOptions(arguments)
        let recipe = PetAssetRecipe.codingAgentDefault(
            petId: options.petId,
            backgroundColor: options.backgroundColor
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(recipe)
        FileHandle.standardOutput.write(data)
        FileHandle.standardOutput.write(Data("\n".utf8))
    }

    func parseOptions(_ arguments: [String]) throws -> PrintRecipeOptions {
        var petId = "coding-agent-pet"
        var backgroundColor = "00FF00"

        var index = 0
        while index < arguments.count {
            let key = arguments[index]
            guard index + 1 < arguments.count else {
                throw PrintRecipeCommandError.missingValue(key)
            }
            let value = arguments[index + 1]
            switch key {
            case "--pet-id":
                petId = value
            case "--background-color":
                backgroundColor = value
            default:
                break
            }
            index += 2
        }

        return PrintRecipeOptions(
            petId: petId,
            backgroundColor: backgroundColor
        )
    }
}

struct PrintRecipeOptions: Equatable {
    var petId: String
    var backgroundColor: String
}
