import Foundation

public struct PetRegistryEntry: Equatable, Sendable {
    public var id: String
    public var displayName: String
    public var description: String
    public var rootURL: URL
}

public final class PetRegistry {
    private let petsRoot: URL
    private let fileManager: FileManager

    public init(petsRoot: URL, fileManager: FileManager = .default) {
        self.petsRoot = petsRoot
        self.fileManager = fileManager
    }

    public func availablePets() throws -> [PetRegistryEntry] {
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
        guard let data = try? Data(contentsOf: petJSON),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else {
            return nil
        }

        let spritesheetPath = object["spritesheetPath"] as? String
        let hasSpritesheet = spritesheetPath.map {
            fileManager.fileExists(atPath: rootURL.appendingPathComponent($0).path)
        } ?? false
        if !hasSpritesheet && !hasAnimationManifest(rootURL: rootURL) {
            return nil
        }

        let id = (object["id"] as? String) ?? rootURL.lastPathComponent
        return PetRegistryEntry(
            id: id,
            displayName: (object["displayName"] as? String) ?? id,
            description: (object["description"] as? String) ?? "",
            rootURL: rootURL
        )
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
