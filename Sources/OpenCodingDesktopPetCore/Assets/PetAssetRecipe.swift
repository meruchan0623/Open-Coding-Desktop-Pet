import Foundation

public struct PetAssetRecipe: Codable, Equatable, Sendable {
    public var petId: String
    public var states: [PetAssetStateRecipe]

    public init(petId: String, states: [PetAssetStateRecipe]) {
        self.petId = petId
        self.states = states
    }
}

public struct PetAssetStateRecipe: Codable, Equatable, Sendable {
    public var name: String
    public var motion: String
    public var durationSeconds: Int
    public var loop: Bool
    public var backgroundColor: String
    public var firstFrameEqualsLastFrame: Bool

    public init(
        name: String,
        motion: String,
        durationSeconds: Int,
        loop: Bool,
        backgroundColor: String,
        firstFrameEqualsLastFrame: Bool
    ) {
        self.name = name
        self.motion = motion
        self.durationSeconds = durationSeconds
        self.loop = loop
        self.backgroundColor = backgroundColor
        self.firstFrameEqualsLastFrame = firstFrameEqualsLastFrame
    }
}
