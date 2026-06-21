import Foundation

public enum PetAssetPromptKind: String, Codable, CaseIterable, Sendable {
    case atlasImageSequence
    case loopingVideo
}

public enum PetAssetPromptLanguage: String, Codable, CaseIterable, Sendable {
    case zhHans
    case en
}

public struct PetAssetComposedStatePrompt: Equatable, Identifiable, Sendable {
    public var stateName: String
    public var kind: PetAssetPromptKind
    public var language: PetAssetPromptLanguage
    public var commonSection: String
    public var stateSection: String
    public var targetSection: String
    public var negativeSection: String
    public var finalPrompt: String

    public init(
        stateName: String,
        kind: PetAssetPromptKind,
        language: PetAssetPromptLanguage,
        commonSection: String,
        stateSection: String,
        targetSection: String,
        negativeSection: String
    ) {
        self.stateName = stateName
        self.kind = kind
        self.language = language
        self.commonSection = commonSection
        self.stateSection = stateSection
        self.targetSection = targetSection
        self.negativeSection = negativeSection
        self.finalPrompt = [
            "## \(stateName)",
            commonSection,
            stateSection,
            targetSection,
            negativeSection
        ].joined(separator: "\n\n")
    }

    public var id: String {
        "\(kind.rawValue)-\(stateName)"
    }
}

public struct PetAssetStatePromptRow: Equatable, Identifiable, Sendable {
    public var stateName: String
    public var motion: String
    public var durationSeconds: Int
    public var loop: Bool

    public init(
        stateName: String,
        motion: String,
        durationSeconds: Int,
        loop: Bool
    ) {
        self.stateName = stateName
        self.motion = motion
        self.durationSeconds = durationSeconds
        self.loop = loop
    }

    public var id: String { stateName }
}

public struct PetAssetPromptDraft: Codable, Equatable, Sendable {
    public var selectedKind: PetAssetPromptKind
    public var language: PetAssetPromptLanguage
    public var characterDescription: String
    public var styleGuide: String
    public var backgroundColor: String
    public var outputCanvas: String
    public var negativePrompt: String
    public var packagePath: String

    public init(
        selectedKind: PetAssetPromptKind = .atlasImageSequence,
        language: PetAssetPromptLanguage = .en,
        characterDescription: String = "a compact coding desktop pet companion with a tiny laptop",
        styleGuide: String = "cute 3D chibi, clean silhouette, readable at small size",
        backgroundColor: String = "00FF00",
        outputCanvas: String = "square or portrait, centered full body",
        negativePrompt: String = "no text, no logos, no shadows, no reflections, no extra limbs, no cropped body",
        packagePath: String = "/absolute/path/to/pet-package"
    ) {
        self.selectedKind = selectedKind
        self.language = language
        self.characterDescription = characterDescription
        self.styleGuide = styleGuide
        self.backgroundColor = backgroundColor
        self.outputCanvas = outputCanvas
        self.negativePrompt = negativePrompt
        self.packagePath = packagePath
    }

    public static let zhHansMock = PetAssetPromptDraft(
        selectedKind: .atlasImageSequence,
        language: .zhHans,
        characterDescription: "一个迷你桌面编程伙伴，圆润 Q 版比例，抱着小笔记本电脑，表情机灵但不夸张",
        styleGuide: "温暖的 3D 黏土质感，干净轮廓，适合 192x208 小尺寸显示，动作清晰，边缘利落",
        backgroundColor: "00FF00",
        outputCanvas: "竖版或正方形画布，角色完整居中，头顶和脚底留出安全边距，纯绿色背景便于抠像",
        negativePrompt: "不要文字、logo、水印、字幕、复杂背景、阴影、反光、额外肢体、身体裁切、镜头推拉、画面漂移",
        packagePath: "/absolute/path/to/pet-package"
    )

    public mutating func applyPromptFieldValues(from mock: PetAssetPromptDraft) {
        language = mock.language
        characterDescription = mock.characterDescription
        styleGuide = mock.styleGuide
        backgroundColor = mock.backgroundColor
        outputCanvas = mock.outputCanvas
        negativePrompt = mock.negativePrompt
    }
}

public struct PetAssetPromptStudio: Sendable {
    public var recipe: PetAssetRecipe
    public var draft: PetAssetPromptDraft

    public init(recipe: PetAssetRecipe, draft: PetAssetPromptDraft) {
        self.recipe = recipe
        self.draft = draft
    }

    public func pack() -> PetAssetPromptPack {
        PetAssetPromptPack(
            recipe: recipe,
            characterDescription: draft.characterDescription,
            style: draft.styleGuide,
            packagePath: draft.packagePath,
            language: draft.language,
            outputCanvas: draft.outputCanvas,
            negativePrompt: draft.negativePrompt
        )
    }

    public func previewText() -> String {
        composedPromptText(for: recipe.states.first?.name, kind: draft.selectedKind)
    }

    public func copyText(for kind: PetAssetPromptKind) -> String {
        pack().markdown(kind: kind)
    }

    public func statePromptRows() -> [PetAssetStatePromptRow] {
        recipe.states.map { state in
            PetAssetStatePromptRow(
                stateName: state.name,
                motion: state.motion,
                durationSeconds: state.durationSeconds,
                loop: state.loop
            )
        }
    }

    public func composedPrompt(
        for stateName: String?,
        kind: PetAssetPromptKind
    ) -> PetAssetComposedStatePrompt? {
        pack().composedPrompt(for: stateName, kind: kind)
    }

    public func composedPromptText(
        for stateName: String?,
        kind: PetAssetPromptKind
    ) -> String {
        composedPrompt(for: stateName, kind: kind)?.finalPrompt ?? ""
    }
}
