import AppKit
import Foundation

public enum PetPackageLoaderError: Error, Equatable {
    case missingPetJSON
    case invalidPetJSON
}

public final class PetPackageLoader {
    private let fileManager: FileManager
    private let registry: PetRegistry
    private let selectedPetStore: SelectedPetStore

    public init(
        fileManager: FileManager = .default,
        petsRoot: URL? = nil,
        selectedPetStore: SelectedPetStore = .init()
    ) {
        self.fileManager = fileManager
        let petsRoot = petsRoot ?? CodexPaths.defaultCodexHome()
            .appendingPathComponent("pets", isDirectory: true)
        self.registry = PetRegistry(petsRoot: petsRoot, fileManager: fileManager)
        self.selectedPetStore = selectedPetStore
    }

    public func loadBestAvailablePackage() -> PetPackage {
        if let override = ProcessInfo.processInfo.environment["OPEN_CODING_DESKTOP_PET_PACKAGE"], !override.isEmpty {
            if let package = try? loadPackage(at: URL(fileURLWithPath: override, isDirectory: true)) {
                return package
            }
        }

        let registryPets = (try? registry.availablePets()) ?? []

        if let selectedPetID = selectedPetStore.selectedPetID(),
           let selectedPet = registryPets.first(where: { $0.id == selectedPetID }),
           let package = try? loadPackage(at: selectedPet.rootURL) {
            return package
        }

        if let first = registryPets.first,
           let package = try? loadPackage(at: first.rootURL) {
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
        let diagnostic = registry.diagnosePackage(rootURL: rootURL)
        let spritesheetPath = diagnostic.resolvedSpritesheetPath
            ?? object["spritesheetPath"] as? String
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

        if let fallbackSpritesheetURL {
            let geometry = fallbackSpritesheetGeometry(for: fallbackSpritesheetURL)
            for state in NormalizedPetState.allCases {
                result[state] = AnimationManifest(
                    type: .spritesheet,
                    file: fallbackSpritesheetURL.lastPathComponent,
                    columns: geometry.columns,
                    rows: geometry.rows,
                    cellWidth: geometry.cellWidth,
                    cellHeight: geometry.cellHeight,
                    state: state
                )
            }
        }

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

        return result
    }

    private func fallbackSpritesheetGeometry(for url: URL) -> SpritesheetGeometry {
        let defaultGeometry = SpritesheetAnimator.codexGeometry
        guard let data = try? Data(contentsOf: url),
              let rep = NSBitmapImageRep(data: data) else {
            return defaultGeometry
        }

        let columns = rep.pixelsWide / defaultGeometry.cellWidth
        let rows = rep.pixelsHigh / defaultGeometry.cellHeight
        guard columns > 0, rows > 0 else {
            return defaultGeometry
        }

        return SpritesheetGeometry(
            columns: columns,
            rows: rows,
            cellWidth: defaultGeometry.cellWidth,
            cellHeight: defaultGeometry.cellHeight
        )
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
