import Foundation
import OpenCodingDesktopPetCore

enum PrintPromptsCommandError: Error, Equatable, CustomStringConvertible {
    case missingValue(String)
    case invalidKind(String)

    var description: String {
        switch self {
        case .missingValue(let option):
            return "missing value for \(option)"
        case .invalidKind(let kind):
            return "invalid kind: \(kind)"
        }
    }
}

struct PrintPromptsCommand {
    var arguments: [String]

    func run() throws {
        let options = try parseOptions(arguments)
        let recipe = PetAssetRecipe.codingAgentDefault(
            petId: options.petId,
            backgroundColor: options.backgroundColor
        )
        let draft = PetAssetPromptDraft(
            selectedKind: options.kind.petAssetKind,
            language: options.language,
            characterDescription: options.characterDescription,
            styleGuide: options.style,
            backgroundColor: options.backgroundColor,
            outputCanvas: options.outputCanvas,
            negativePrompt: options.negativePrompt,
            packagePath: options.packagePath
        )
        let studio = PetAssetPromptStudio(recipe: recipe, draft: draft)

        let text: String
        switch options.kind {
        case .all:
            text = studio.pack().markdown()
        case .atlas:
            text = studio.copyText(for: .atlasImageSequence)
        case .video:
            text = studio.copyText(for: .loopingVideo)
        }

        FileHandle.standardOutput.write(Data(text.utf8))
    }

    func parseOptions(_ arguments: [String]) throws -> PrintPromptsOptions {
        var petId = "coding-agent-pet"
        var backgroundColor = "00FF00"
        var character = "a compact coding desktop pet companion with a tiny laptop"
        var style = "cute 3D chibi, clean silhouette, readable at small size"
        var packagePath = "/absolute/path/to/pet-package"
        var language: PetAssetPromptLanguage = .en
        var kind: PrintPromptsKind = .all
        var outputCanvas = "square or portrait, centered full body"
        var negativePrompt = "no text, no logos, no shadows, no reflections, no extra limbs, no cropped body"

        var index = 0
        while index < arguments.count {
            let key = arguments[index]
            guard index + 1 < arguments.count else {
                throw PrintPromptsCommandError.missingValue(key)
            }
            let value = arguments[index + 1]
            switch key {
            case "--pet-id":
                petId = value
            case "--background-color":
                backgroundColor = value
            case "--character":
                character = value
            case "--style":
                style = value
            case "--package":
                packagePath = value
            case "--language":
                if value == "zh-Hans" || value == "zhHans" {
                    language = .zhHans
                } else {
                    language = .en
                }
            case "--kind":
                if let resolved = PrintPromptsKind(rawValue: value) {
                    kind = resolved
                } else {
                    throw PrintPromptsCommandError.invalidKind(value)
                }
            case "--canvas":
                outputCanvas = value
            case "--negative":
                negativePrompt = value
            default:
                break
            }
            index += 2
        }

        return PrintPromptsOptions(
            petId: petId,
            backgroundColor: backgroundColor,
            characterDescription: character,
            style: style,
            packagePath: packagePath,
            language: language,
            kind: kind,
            outputCanvas: outputCanvas,
            negativePrompt: negativePrompt
        )
    }
}

enum PrintPromptsKind: String {
    case all
    case atlas
    case video

    var petAssetKind: PetAssetPromptKind {
        switch self {
        case .all, .atlas:
            return .atlasImageSequence
        case .video:
            return .loopingVideo
        }
    }
}

struct PrintPromptsOptions: Equatable {
    var petId: String
    var backgroundColor: String
    var characterDescription: String
    var style: String
    var packagePath: String
    var language: PetAssetPromptLanguage
    var kind: PrintPromptsKind
    var outputCanvas: String
    var negativePrompt: String
}
