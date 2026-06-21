import Foundation
import OpenCodingDesktopPetCore

do {
    let arguments = Array(CommandLine.arguments.dropFirst())
    guard let command = arguments.first else {
        print("Usage: petctl validate <package> | list-pets --pets-root <pets-root> | import-package --input <package-or-pet.json> --pets-root <pets-root> | import-video --state running --input video.mp4 --package <package> | recipe --pet-id meru | prompts --pet-id meru")
        exit(2)
    }

    switch command {
    case "validate":
        try ValidatePackageCommand(arguments: Array(arguments.dropFirst())).run()
    case "list-pets":
        try ListPetsCommand(arguments: Array(arguments.dropFirst())).run()
    case "import-video":
        try ImportVideoCommand(arguments: Array(arguments.dropFirst())).run()
    case "import-package":
        try ImportPackageCommand(arguments: Array(arguments.dropFirst())).run()
    case "recipe":
        try PrintRecipeCommand(arguments: Array(arguments.dropFirst())).run()
    case "prompts":
        try PrintPromptsCommand(arguments: Array(arguments.dropFirst())).run()
    default:
        print("Unknown command: \(command)")
        exit(2)
    }
} catch {
    fputs("petctl: \(error)\n", stderr)
    exit(1)
}
