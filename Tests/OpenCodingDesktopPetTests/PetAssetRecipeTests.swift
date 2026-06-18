import Foundation
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("PetAssetRecipe")
struct PetAssetRecipeTests {
    @Test("recipe encodes looped green-screen state")
    func recipeEncoding() throws {
        let recipe = PetAssetRecipe(
            petId: "meru",
            states: [
                PetAssetStateRecipe(
                    name: "running",
                    motion: "typing quickly",
                    durationSeconds: 5,
                    loop: true,
                    backgroundColor: "00FF00",
                    firstFrameEqualsLastFrame: true
                )
            ]
        )

        let data = try JSONEncoder().encode(recipe)
        let decoded = try JSONDecoder().decode(PetAssetRecipe.self, from: data)

        #expect(decoded.petId == "meru")
        #expect(decoded.states.first?.loop == true)
    }

    @Test("package writer creates frame sequence manifest")
    func packageWriterCreatesManifest() throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        try AssetPackageWriter().writeAnimationManifest(
            packageURL: root,
            state: .running,
            frameDirectory: "frames/running",
            fps: 30
        )

        let manifestURL = root.appendingPathComponent("animations/running/animation.json")
        let data = try Data(contentsOf: manifestURL)
        let manifest = try JSONDecoder().decode(AnimationManifest.self, from: data)

        #expect(manifest.type == .frameSequence)
        #expect(manifest.file == "frames/running")
        #expect(manifest.fps == 30)
    }

    private func temporaryDirectory() throws -> URL {
        let url = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
