import Foundation

public enum PetPackageLoaderError: Error, Equatable {
    case missingPetJSON
    case invalidPetJSON
}

public final class PetPackageLoader {
    private let fileManager: FileManager

    public init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
    }

    public func loadBestAvailablePackage() -> PetPackage {
        if let override = ProcessInfo.processInfo.environment["OPEN_CODING_DESKTOP_PET_PACKAGE"], !override.isEmpty {
            if let package = try? loadPackage(at: URL(fileURLWithPath: override, isDirectory: true)) {
                return package
            }
        }

        let codexPets = CodexPaths.defaultCodexHome().appendingPathComponent("pets", isDirectory: true)
        if let first = firstPetDirectory(in: codexPets),
           let package = try? loadPackage(at: first) {
            return package
        }

        return .placeholder
    }

    public func loadPackage(at rootURL: URL) throws -> PetPackage {
        let petJSON = rootURL.appendingPathComponent("pet.json")
        guard fileManager.fileExists(atPath: petJSON.path) else {
            throw PetPackageLoaderError.missingPetJSON
        }

        let data = try Data(contentsOf: petJSON)
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw PetPackageLoaderError.invalidPetJSON
        }

        let id = (object["id"] as? String) ?? rootURL.lastPathComponent
        let displayName = (object["displayName"] as? String) ?? id
        let description = (object["description"] as? String) ?? ""
        let spritesheetPath = object["spritesheetPath"] as? String
        let codexSpritesheetURL = spritesheetPath.map { rootURL.appendingPathComponent($0) }

        let animations = try loadAnimations(rootURL: rootURL, fallbackSpritesheetURL: codexSpritesheetURL)

        return PetPackage(
            id: id,
            displayName: displayName,
            description: description,
            rootURL: rootURL,
            codexSpritesheetURL: codexSpritesheetURL,
            animations: animations
        )
    }

    private func loadAnimations(
        rootURL: URL,
        fallbackSpritesheetURL: URL?
    ) throws -> [NormalizedPetState: AnimationManifest] {
        let animationsRoot = rootURL.appendingPathComponent("animations", isDirectory: true)
        var result: [NormalizedPetState: AnimationManifest] = [:]

        if fileManager.fileExists(atPath: animationsRoot.path) {
            for state in NormalizedPetState.allCases {
                let stateName = manifestDirectoryName(for: state)
                let manifestURL = animationsRoot
                    .appendingPathComponent(stateName, isDirectory: true)
                    .appendingPathComponent("animation.json")
                guard fileManager.fileExists(atPath: manifestURL.path) else { continue }
                let data = try Data(contentsOf: manifestURL)
                var manifest = try JSONDecoder().decode(AnimationManifest.self, from: data)
                manifest.state = state
                result[state] = manifest
            }
        }

        if result.isEmpty, fallbackSpritesheetURL != nil {
            for state in NormalizedPetState.allCases {
                result[state] = AnimationManifest(
                    type: .spritesheet,
                    file: fallbackSpritesheetURL?.lastPathComponent,
                    columns: 8,
                    rows: 9,
                    cellWidth: 192,
                    cellHeight: 208,
                    state: state
                )
            }
        }

        return result
    }

    private func firstPetDirectory(in root: URL) -> URL? {
        guard let entries = try? fileManager.contentsOfDirectory(
            at: root,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            return nil
        }

        return entries
            .filter { url in
                (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
                    && fileManager.fileExists(atPath: url.appendingPathComponent("pet.json").path)
            }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
            .first
    }

    private func manifestDirectoryName(for state: NormalizedPetState) -> String {
        switch state {
        case .draggingLeft:
            return "dragging-left"
        case .draggingRight:
            return "dragging-right"
        default:
            return state.rawValue
        }
    }
}
