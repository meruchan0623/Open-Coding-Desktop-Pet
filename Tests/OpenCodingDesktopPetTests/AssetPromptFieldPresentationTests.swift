import Testing
@testable import OpenCodingDesktopPetCore

@Suite("AssetPromptFieldPresentation")
struct AssetPromptFieldPresentationTests {
    @Test("builds rows for every prompt draft fillable field")
    func buildsRowsForEveryPromptDraftFillableField() {
        let draft = PetAssetPromptDraft.zhHansMock
        let rows = AssetPromptFieldPresentation.rows(draft: draft, language: .zhHans)

        #expect(rows.map(\.id) == [
            .characterDescription,
            .styleGuide,
            .backgroundColor,
            .outputCanvas,
            .negativePrompt
        ])
        #expect(rows.allSatisfy { !$0.title.isEmpty })
        #expect(rows.allSatisfy { !$0.detail.isEmpty })
        #expect(rows.first { $0.id == .characterDescription }?.value.contains("桌面编程伙伴") == true)
        #expect(rows.first { $0.id == .negativePrompt }?.isMultiline == true)
    }

    @Test("control help explains prompt target language and state")
    func controlHelpExplainsPromptTargetLanguageAndState() {
        let rows = AssetPromptFieldPresentation.controlRows(language: .zhHans)

        #expect(rows.map(\.id) == [.promptTarget, .promptLanguage, .promptState])
        #expect(rows.allSatisfy { !$0.title.isEmpty })
        #expect(rows.allSatisfy { !$0.detail.isEmpty })
        #expect(rows.first?.detail.contains("模型") == true)
        #expect(rows.last?.detail.contains("单个动画状态") == true)
    }
}
