import Foundation

public struct PetAssetRecipe: Codable, Equatable, Sendable {
    public var petId: String
    public var states: [PetAssetStateRecipe]

    public init(petId: String, states: [PetAssetStateRecipe]) {
        self.petId = petId
        self.states = states
    }

    public static func codingAgentDefault(
        petId: String,
        backgroundColor: String = "00FF00"
    ) -> PetAssetRecipe {
        PetAssetRecipe(
            petId: petId,
            states: [
                PetAssetStateRecipe(
                    name: "idle",
                    motion: "breathing gently while watching the desktop",
                    durationSeconds: 4,
                    loop: true,
                    backgroundColor: backgroundColor,
                    firstFrameEqualsLastFrame: true
                ),
                PetAssetStateRecipe(
                    name: "running",
                    motion: "typing quickly on a tiny laptop",
                    durationSeconds: 5,
                    loop: true,
                    backgroundColor: backgroundColor,
                    firstFrameEqualsLastFrame: true
                ),
                PetAssetStateRecipe(
                    name: "testing",
                    motion: "checking a list and tapping enter with focused energy",
                    durationSeconds: 5,
                    loop: true,
                    backgroundColor: backgroundColor,
                    firstFrameEqualsLastFrame: true
                ),
                PetAssetStateRecipe(
                    name: "building",
                    motion: "assembling small glowing code blocks into a stack",
                    durationSeconds: 5,
                    loop: true,
                    backgroundColor: backgroundColor,
                    firstFrameEqualsLastFrame: true
                ),
                PetAssetStateRecipe(
                    name: "waiting",
                    motion: "looking up and raising one hand politely for confirmation",
                    durationSeconds: 4,
                    loop: true,
                    backgroundColor: backgroundColor,
                    firstFrameEqualsLastFrame: true
                ),
                PetAssetStateRecipe(
                    name: "failed",
                    motion: "reading an error panel with a worried but determined expression",
                    durationSeconds: 4,
                    loop: true,
                    backgroundColor: backgroundColor,
                    firstFrameEqualsLastFrame: true
                ),
                PetAssetStateRecipe(
                    name: "review",
                    motion: "holding a checklist and nodding toward a diff screen",
                    durationSeconds: 5,
                    loop: true,
                    backgroundColor: backgroundColor,
                    firstFrameEqualsLastFrame: true
                ),
                PetAssetStateRecipe(
                    name: "remote-risk",
                    motion: "holding a warning sign and pointing at a terminal prompt",
                    durationSeconds: 4,
                    loop: true,
                    backgroundColor: backgroundColor,
                    firstFrameEqualsLastFrame: true
                ),
                PetAssetStateRecipe(
                    name: "success",
                    motion: "small celebratory hop, then returning to the same standing pose",
                    durationSeconds: 3,
                    loop: true,
                    backgroundColor: backgroundColor,
                    firstFrameEqualsLastFrame: true
                )
            ] + Self.languageWritingRecipes(backgroundColor: backgroundColor)
        )
    }

    public static func languageWritingRecipes(backgroundColor: String = "00FF00") -> [PetAssetStateRecipe] {
        [
            CodingLanguage.swift,
            .typescript,
            .javascript,
            .python,
            .go,
            .java,
            .rust,
            .markdown,
            .json,
            .yaml,
            .shell
        ].map { language in
            PetAssetStateRecipe(
                name: language.writingAssetStateName,
                motion: "writing \(language.displayName(language: .en)) files with focused typing and a tiny language-colored code panel",
                durationSeconds: 5,
                loop: true,
                backgroundColor: backgroundColor,
                firstFrameEqualsLastFrame: true
            )
        }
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
