import Foundation
import OpenCodingDesktopPetCore

struct ValidatePackageCommand {
    var arguments: [String]

    func run() throws {
        guard let path = arguments.first else {
            print("Usage: petctl validate <package>")
            exit(2)
        }
        let package = try PetPackageLoader().loadPackage(
            at: URL(fileURLWithPath: path, isDirectory: true)
        )
        print("valid package: \(package.displayName)")
    }
}
