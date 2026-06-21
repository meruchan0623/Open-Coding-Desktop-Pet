import Foundation

public enum PetPackageImporterError: Error, Equatable, Sendable {
    case missingPetJSON
    case invalidPetJSON
    case missingPackageID
    case copyFailed(String)
}

public struct PetPackageImportResult: Equatable, Sendable {
    public var id: String
    public var displayName: String
    public var destinationURL: URL

    public init(id: String, displayName: String, destinationURL: URL) {
        self.id = id
        self.displayName = displayName
        self.destinationURL = destinationURL
    }
}

public struct PetPackageImporter {
    private let fileManager: FileManager

    public init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
    }

    public func importPackage(from selectedURL: URL, into petsRoot: URL) throws -> PetPackageImportResult {
        let sourceRoot = packageRoot(from: selectedURL)
        let petJSON = sourceRoot.appendingPathComponent("pet.json")
        guard fileManager.fileExists(atPath: petJSON.path) else {
            throw PetPackageImporterError.missingPetJSON
        }

        let data = try Data(contentsOf: petJSON)
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw PetPackageImporterError.invalidPetJSON
        }
        let id = ((object["id"] as? String) ?? sourceRoot.lastPathComponent)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !id.isEmpty else {
            throw PetPackageImporterError.missingPackageID
        }
        let displayName = ((object["displayName"] as? String) ?? id)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        try fileManager.createDirectory(at: petsRoot, withIntermediateDirectories: true)
        let destination = petsRoot.appendingPathComponent(safePathComponent(id), isDirectory: true)
        if resolvedPath(sourceRoot) != resolvedPath(destination) {
            try copyPackageDirectory(from: sourceRoot, to: destination, petsRoot: petsRoot)
        }

        return PetPackageImportResult(
            id: id,
            displayName: displayName.isEmpty ? id : displayName,
            destinationURL: destination
        )
    }

    private func packageRoot(from selectedURL: URL) -> URL {
        selectedURL.lastPathComponent == "pet.json"
            ? selectedURL.deletingLastPathComponent()
            : selectedURL
    }

    private func copyPackageDirectory(from sourceRoot: URL, to destination: URL, petsRoot: URL) throws {
        let temporaryDestination = petsRoot
            .appendingPathComponent(".import-\(UUID().uuidString)", isDirectory: true)

        do {
            if fileManager.fileExists(atPath: temporaryDestination.path) {
                try fileManager.removeItem(at: temporaryDestination)
            }
            try copyDirectoryContents(from: sourceRoot, to: temporaryDestination)
            if fileManager.fileExists(atPath: destination.path) {
                try fileManager.removeItem(at: destination)
            }
            try fileManager.moveItem(at: temporaryDestination, to: destination)
        } catch {
            try? fileManager.removeItem(at: temporaryDestination)
            throw PetPackageImporterError.copyFailed(
                "\(error.localizedDescription) (source: \(sourceRoot.path), destination: \(destination.path))"
            )
        }
    }

    private func copyDirectoryContents(from sourceRoot: URL, to destination: URL) throws {
        try fileManager.createDirectory(at: destination, withIntermediateDirectories: true)
        let children = try fileManager.contentsOfDirectory(
            at: sourceRoot,
            includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey],
            options: [.skipsHiddenFiles]
        )
        for child in children {
            let target = destination.appendingPathComponent(child.lastPathComponent)
            let values = try child.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
            if values.isDirectory == true, values.isSymbolicLink != true {
                try copyDirectoryContents(from: child, to: target)
            } else {
                try fileManager.copyItem(at: child, to: target)
            }
        }
    }

    private func resolvedPath(_ url: URL) -> String {
        url
            .resolvingSymlinksInPath()
            .standardizedFileURL
            .path
    }

    private func safePathComponent(_ value: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_."))
        let scalars = value.unicodeScalars.map { allowed.contains($0) ? Character($0) : "-" }
        let sanitized = String(scalars).trimmingCharacters(in: CharacterSet(charactersIn: ".-"))
        return sanitized.isEmpty ? "imported-pet" : sanitized
    }
}
