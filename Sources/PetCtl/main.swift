import Foundation
import OpenCodingDesktopPetCore

do {
    let arguments = Array(CommandLine.arguments.dropFirst())
    guard let command = arguments.first else {
        print("Usage: petctl validate <package> | import-video --state running --input video.mp4 --package <package>")
        exit(2)
    }

    switch command {
    case "validate":
        try ValidatePackageCommand(arguments: Array(arguments.dropFirst())).run()
    case "import-video":
        try ImportVideoCommand(arguments: Array(arguments.dropFirst())).run()
    default:
        print("Unknown command: \(command)")
        exit(2)
    }
} catch {
    fputs("petctl: \(error)\n", stderr)
    exit(1)
}
