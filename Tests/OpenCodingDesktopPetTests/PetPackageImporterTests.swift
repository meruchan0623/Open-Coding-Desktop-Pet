import Foundation
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("PetPackageImporter")
struct PetPackageImporterTests {
    @Test("imports a Codex pet package directory into pets root")
    func importsPackageDirectory() throws {
        let sourceRoot = try temporaryDirectory()
        let destinationRoot = try temporaryDirectory()
        defer {
            try? FileManager.default.removeItem(at: sourceRoot)
            try? FileManager.default.removeItem(at: destinationRoot)
        }
        try makePet(sourceRoot, id: "codex-pat", displayName: "Codex Pat")

        let result = try PetPackageImporter().importPackage(from: sourceRoot, into: destinationRoot)

        #expect(result.id == "codex-pat")
        #expect(result.displayName == "Codex Pat")
        #expect(FileManager.default.fileExists(atPath: destinationRoot.appendingPathComponent("codex-pat/pet.json").path))
        #expect(FileManager.default.fileExists(atPath: destinationRoot.appendingPathComponent("codex-pat/spritesheet.png").path))
    }

    @Test("imports when user chooses pet json file")
    func importsPetJSONSelection() throws {
        let sourceRoot = try temporaryDirectory()
        let destinationRoot = try temporaryDirectory()
        defer {
            try? FileManager.default.removeItem(at: sourceRoot)
            try? FileManager.default.removeItem(at: destinationRoot)
        }
        try makePet(sourceRoot, id: "json-selected", displayName: "JSON Selected")

        let result = try PetPackageImporter().importPackage(
            from: sourceRoot.appendingPathComponent("pet.json"),
            into: destinationRoot
        )

        #expect(result.id == "json-selected")
        #expect(FileManager.default.fileExists(atPath: result.destinationURL.appendingPathComponent("pet.json").path))
    }

    @Test("imports from backup folder into symlinked pets root")
    func importsIntoSymlinkedPetsRoot() throws {
        let sourceRoot = try temporaryDirectory()
        let realPetsRoot = try temporaryDirectory()
        let symlinkParent = try temporaryDirectory()
        let symlinkPetsRoot = symlinkParent.appendingPathComponent("pets", isDirectory: true)
        defer {
            try? FileManager.default.removeItem(at: sourceRoot)
            try? FileManager.default.removeItem(at: realPetsRoot)
            try? FileManager.default.removeItem(at: symlinkParent)
        }
        try makePet(sourceRoot, id: "meru-photo-companion", displayName: "Meru Photo Companion")
        try FileManager.default.createSymbolicLink(at: symlinkPetsRoot, withDestinationURL: realPetsRoot)

        let result = try PetPackageImporter().importPackage(from: sourceRoot, into: symlinkPetsRoot)

        #expect(result.id == "meru-photo-companion")
        #expect(FileManager.default.fileExists(atPath: realPetsRoot.appendingPathComponent("meru-photo-companion/pet.json").path))
        #expect(FileManager.default.fileExists(atPath: realPetsRoot.appendingPathComponent("meru-photo-companion/spritesheet.png").path))
    }

    private func makePet(_ root: URL, id: String, displayName: String) throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try """
        {"id":"\(id)","displayName":"\(displayName)","spritesheetPath":"spritesheet.png"}
        """.write(to: root.appendingPathComponent("pet.json"), atomically: true, encoding: .utf8)
        FileManager.default.createFile(atPath: root.appendingPathComponent("spritesheet.png").path, contents: Data())
    }

    private func temporaryDirectory() throws -> URL {
        let url = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
