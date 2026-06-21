import Testing
@testable import OpenCodingDesktopPetCore

@Suite("PetAssetPromptStudio")
struct PetAssetPromptStudioTests {
    @Test("Chinese mock draft is ready for prompt preview")
    func chineseMockDraftIsReadyForPromptPreview() {
        let draft = PetAssetPromptDraft.zhHansMock

        #expect(draft.language == .zhHans)
        #expect(draft.backgroundColor == "00FF00")
        #expect(draft.characterDescription.contains("桌面编程伙伴"))
        #expect(draft.styleGuide.contains("3D"))
        #expect(draft.outputCanvas.contains("角色完整居中"))
        #expect(draft.negativePrompt.contains("不要文字"))
        #expect(draft.packagePath == "/absolute/path/to/pet-package")
    }

    @Test("Chinese mock draft renders into atlas and video previews")
    func chineseMockDraftRendersIntoPreviews() {
        let studio = PetAssetPromptStudio(
            recipe: .codingAgentDefault(petId: "meru", backgroundColor: "00FF00"),
            draft: .zhHansMock
        )

        let atlas = studio.copyText(for: .atlasImageSequence)
        let video = studio.copyText(for: .loopingVideo)

        #expect(atlas.contains("Atlas 图片串提示词包"))
        #expect(atlas.contains("桌面编程伙伴"))
        #expect(atlas.contains("角色完整居中"))
        #expect(video.contains("循环视频提示词包"))
        #expect(video.contains("不要文字"))
    }

    @Test("studio exposes state rows and selected state composed prompt")
    func studioExposesStateRowsAndSelectedStateComposedPrompt() {
        let studio = PetAssetPromptStudio(
            recipe: .codingAgentDefault(petId: "meru", backgroundColor: "00FF00"),
            draft: .zhHansMock
        )

        let rows = studio.statePromptRows()
        let runningPrompt = studio.composedPromptText(for: "running", kind: .atlasImageSequence)

        #expect(rows.first?.stateName == "idle")
        #expect(rows.contains { $0.stateName == "running" })
        #expect(runningPrompt.contains("## running"))
        #expect(runningPrompt.contains("Atlas 目标约束"))
        #expect(!runningPrompt.contains("## idle"))
    }
}
