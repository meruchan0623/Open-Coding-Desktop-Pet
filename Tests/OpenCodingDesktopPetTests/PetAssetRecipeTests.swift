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

    @Test("default coding agent recipe includes user-facing states")
    func defaultRecipeIncludesUserFacingStates() {
        let recipe = PetAssetRecipe.codingAgentDefault(petId: "meru")
        let stateNames = Set(recipe.states.map(\.name))

        #expect(stateNames.contains("idle"))
        #expect(stateNames.contains("running"))
        #expect(stateNames.contains("testing"))
        #expect(stateNames.contains("building"))
        #expect(stateNames.contains("waiting"))
        #expect(stateNames.contains("failed"))
        #expect(stateNames.contains("review"))
        #expect(stateNames.contains("remote-risk"))
        #expect(stateNames.contains("success"))
        #expect(stateNames.contains("writing-swift"))
        #expect(stateNames.contains("writing-typescript"))
        #expect(stateNames.contains("writing-python"))
        #expect(stateNames.contains("writing-markdown"))
        #expect(recipe.states.allSatisfy { $0.backgroundColor == "00FF00" })
        #expect(recipe.states.allSatisfy { $0.firstFrameEqualsLastFrame })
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

    @Test("package writer creates generic video loop manifest")
    func packageWriterCreatesGenericVideoLoopManifest() throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        try AssetPackageWriter().writeAnimationManifest(
            packageURL: root,
            state: .running,
            manifest: AnimationManifest(
                type: .videoLoop,
                file: "animations/running/running.mp4",
                fps: 30,
                loopMode: .crossfade,
                crossfadeDurationMs: 240,
                scaleMode: .fit,
                state: .running
            )
        )

        let manifestURL = root.appendingPathComponent("animations/running/animation.json")
        let data = try Data(contentsOf: manifestURL)
        let manifest = try JSONDecoder().decode(AnimationManifest.self, from: data)

        #expect(manifest.type == .videoLoop)
        #expect(manifest.state == .running)
        #expect(manifest.loopMode == .crossfade)
    }

    private func temporaryDirectory() throws -> URL {
        let url = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
