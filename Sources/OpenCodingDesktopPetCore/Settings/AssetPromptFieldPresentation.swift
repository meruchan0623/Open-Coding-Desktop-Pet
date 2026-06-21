import Foundation

public enum AssetPromptControlID: String, Sendable {
    case promptTarget
    case promptLanguage
    case promptState
}

public enum AssetPromptDraftFieldID: String, CaseIterable, Sendable {
    case characterDescription
    case styleGuide
    case backgroundColor
    case outputCanvas
    case negativePrompt
}

public struct AssetPromptControlRow: Equatable, Identifiable, Sendable {
    public var id: AssetPromptControlID
    public var title: String
    public var detail: String
}

public struct AssetPromptFieldRow: Equatable, Identifiable, Sendable {
    public var id: AssetPromptDraftFieldID
    public var title: String
    public var detail: String
    public var value: String
    public var mockValue: String
    public var isMultiline: Bool
}

public enum AssetPromptFieldPresentation {
    public static func controlRows(language: AppLanguage) -> [AssetPromptControlRow] {
        [
            AssetPromptControlRow(
                id: .promptTarget,
                title: Localizer.text(.promptTarget, language: language),
                detail: Localizer.text(.promptTargetDetail, language: language)
            ),
            AssetPromptControlRow(
                id: .promptLanguage,
                title: Localizer.text(.promptLanguage, language: language),
                detail: Localizer.text(.promptLanguageDetail, language: language)
            ),
            AssetPromptControlRow(
                id: .promptState,
                title: Localizer.text(.promptState, language: language),
                detail: Localizer.text(.promptStateDetail, language: language)
            )
        ]
    }

    public static func rows(draft: PetAssetPromptDraft, language: AppLanguage) -> [AssetPromptFieldRow] {
        let mock = PetAssetPromptDraft.zhHansMock
        return [
            AssetPromptFieldRow(
                id: .characterDescription,
                title: Localizer.text(.characterDescription, language: language),
                detail: Localizer.text(.characterDescriptionDetail, language: language),
                value: draft.characterDescription,
                mockValue: mock.characterDescription,
                isMultiline: false
            ),
            AssetPromptFieldRow(
                id: .styleGuide,
                title: Localizer.text(.styleGuide, language: language),
                detail: Localizer.text(.styleGuideDetail, language: language),
                value: draft.styleGuide,
                mockValue: mock.styleGuide,
                isMultiline: false
            ),
            AssetPromptFieldRow(
                id: .backgroundColor,
                title: Localizer.text(.backgroundColor, language: language),
                detail: Localizer.text(.backgroundColorDetail, language: language),
                value: draft.backgroundColor,
                mockValue: mock.backgroundColor,
                isMultiline: false
            ),
            AssetPromptFieldRow(
                id: .outputCanvas,
                title: Localizer.text(.outputCanvas, language: language),
                detail: Localizer.text(.outputCanvasDetail, language: language),
                value: draft.outputCanvas,
                mockValue: mock.outputCanvas,
                isMultiline: false
            ),
            AssetPromptFieldRow(
                id: .negativePrompt,
                title: Localizer.text(.negativePrompt, language: language),
                detail: Localizer.text(.negativePromptDetail, language: language),
                value: draft.negativePrompt,
                mockValue: mock.negativePrompt,
                isMultiline: true
            )
        ]
    }
}
