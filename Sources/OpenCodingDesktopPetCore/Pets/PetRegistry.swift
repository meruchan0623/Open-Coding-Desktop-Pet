import Foundation

public enum PetPackageValidationStatus: String, Codable, Equatable, Sendable {
    case loadable
    case compatible
    case broken
}

public struct PetPackageDiagnostic: Equatable, Sendable {
    public var status: PetPackageValidationStatus
    public var message: String
    public var resolvedSpritesheetPath: String?

    public init(
        status: PetPackageValidationStatus,
        message: String,
        resolvedSpritesheetPath: String? = nil
    ) {
        self.status = status
        self.message = message
        self.resolvedSpritesheetPath = resolvedSpritesheetPath
    }
}

public struct PetRegistryEntry: Equatable, Sendable {
    public var id: String
    public var displayName: String
    public var description: String
    public var rootURL: URL
    public var validationStatus: PetPackageValidationStatus
    public var diagnostic: PetPackageDiagnostic?
}

public final class PetRegistry {
    private let petsRoot: URL
    private let fileManager: FileManager

    public init(petsRoot: URL, fileManager: FileManager = .default) {
        self.petsRoot = petsRoot.resolvingSymlinksInPath()
        self.fileManager = fileManager
    }

    public func availablePets() throws -> [PetRegistryEntry] {
        guard (try? fileManager.contentsOfDirectory(
            at: petsRoot,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        )) != nil else {
            return []
        }

        return try allPetEntries()
            .filter { $0.validationStatus != .broken }
            .sorted { $0.id < $1.id }
    }

    public func allPetEntries() throws -> [PetRegistryEntry] {
        guard let entries = try? fileManager.contentsOfDirectory(
            at: petsRoot,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        return entries.compactMap(loadEntry).sorted { $0.id < $1.id }
    }

    private func loadEntry(_ rootURL: URL) -> PetRegistryEntry? {
        guard (try? rootURL.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else {
            return nil
        }

        let petJSON = rootURL.appendingPathComponent("pet.json")
        guard let data = try? Data(contentsOf: petJSON) else {
            return brokenEntry(
                rootURL: rootURL,
                message: "missing pet.json"
            )
        }
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return brokenEntry(
                rootURL: rootURL,
                message: "invalid pet.json"
            )
        }

        let id = (object["id"] as? String) ?? rootURL.lastPathComponent
        let displayName = (object["displayName"] as? String) ?? id
        let description = (object["description"] as? String) ?? ""
        let diagnostic = diagnosePackage(rootURL: rootURL, object: object)
        return PetRegistryEntry(
            id: id,
            displayName: displayName,
            description: description,
            rootURL: rootURL,
            validationStatus: diagnostic.status,
            diagnostic: diagnostic
        )
    }

    public func diagnosePackage(rootURL: URL) -> PetPackageDiagnostic {
        let petJSON = rootURL.appendingPathComponent("pet.json")
        guard let data = try? Data(contentsOf: petJSON) else {
            return PetPackageDiagnostic(status: .broken, message: "missing pet.json")
        }
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return PetPackageDiagnostic(status: .broken, message: "invalid pet.json")
        }
        return diagnosePackage(rootURL: rootURL, object: object)
    }

    private func diagnosePackage(rootURL: URL, object: [String: Any]) -> PetPackageDiagnostic {
        if let spritesheetPath = object["spritesheetPath"] as? String, !spritesheetPath.isEmpty {
            if fileManager.fileExists(atPath: rootURL.appendingPathComponent(spritesheetPath).path) {
                return PetPackageDiagnostic(
                    status: .loadable,
                    message: "spritesheetPath is valid",
                    resolvedSpritesheetPath: spritesheetPath
                )
            }

            if let fallback = defaultSpritesheetPath(rootURL: rootURL) {
                return PetPackageDiagnostic(
                    status: .compatible,
                    message: "spritesheetPath is missing; using \(fallback) read-only",
                    resolvedSpritesheetPath: fallback
                )
            }

            if hasAnimationManifest(rootURL: rootURL) {
                return PetPackageDiagnostic(status: .loadable, message: "manifest-only package")
            }

            return PetPackageDiagnostic(
                status: .broken,
                message: "spritesheetPath references missing spritesheet: \(spritesheetPath)"
            )
        }

        if let fallback = defaultSpritesheetPath(rootURL: rootURL) {
            return PetPackageDiagnostic(
                status: .compatible,
                message: "spritesheetPath missing; using \(fallback) read-only",
                resolvedSpritesheetPath: fallback
            )
        }

        if hasAnimationManifest(rootURL: rootURL) {
            return PetPackageDiagnostic(status: .loadable, message: "manifest-only package")
        }

        return PetPackageDiagnostic(status: .broken, message: "missing spritesheetPath or animations")
    }

    private func brokenEntry(rootURL: URL, message: String) -> PetRegistryEntry {
        PetRegistryEntry(
            id: rootURL.lastPathComponent,
            displayName: rootURL.lastPathComponent,
            description: "",
            rootURL: rootURL,
            validationStatus: .broken,
            diagnostic: PetPackageDiagnostic(status: .broken, message: message)
        )
    }

    private func defaultSpritesheetPath(rootURL: URL) -> String? {
        ["spritesheet.webp", "spritesheet.png"].first {
            fileManager.fileExists(atPath: rootURL.appendingPathComponent($0).path)
        }
    }

    private func hasAnimationManifest(rootURL: URL) -> Bool {
        let animationsRoot = rootURL.appendingPathComponent("animations", isDirectory: true)
        guard let stateDirectories = try? fileManager.contentsOfDirectory(
            at: animationsRoot,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            return false
        }

        return stateDirectories.contains { stateDirectory in
            guard (try? stateDirectory.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else {
                return false
            }
            return fileManager.fileExists(
                atPath: stateDirectory.appendingPathComponent("animation.json").path
            )
        }
    }
}
