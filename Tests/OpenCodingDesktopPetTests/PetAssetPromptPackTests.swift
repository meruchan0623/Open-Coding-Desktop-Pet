import Foundation
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("PetAssetPromptPack")
struct PetAssetPromptPackTests {
    @Test("renders atlas prompt without video-only instructions")
    func rendersAtlasPromptWithoutVideoInstructions() {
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
        let pack = PetAssetPromptPack(
            recipe: recipe,
            characterDescription: "a coding companion",
            style: "chibi 3D",
            packagePath: "/tmp/pet",
            language: .en
        )
        let markdown = pack.atlasMarkdown()

        #expect(markdown.contains("Atlas Image Sequence Prompt Pack"))
        #expect(markdown.contains("## running"))
        #expect(markdown.contains("Motion: typing quickly"))
        #expect(markdown.contains("Atlas target"))
        #expect(markdown.contains("Frame count guidance"))
        #expect(!markdown.contains("Video prompt"))
        #expect(!markdown.contains("swift run petctl import-video"))
    }

    @Test("renders video prompt without atlas-only instructions")
    func rendersVideoPromptWithoutAtlasInstructions() {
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
        let pack = PetAssetPromptPack(
            recipe: recipe,
            characterDescription: "a coding companion",
            style: "chibi 3D",
            packagePath: "/tmp/pet",
            language: .en
        )
        let markdown = pack.videoMarkdown()

        #expect(markdown.contains("Looping Video Prompt Pack"))
        #expect(markdown.contains("Create a seamless looping green-screen character animation."))
        #expect(markdown.contains("Duration: 5 seconds"))
        #expect(!markdown.contains("Atlas target"))
        #expect(!markdown.contains("Frame count guidance"))
    }

    @Test("supports Chinese prompt labels")
    func supportsChinesePromptLabels() {
        let pack = PetAssetPromptPack(
            recipe: .codingAgentDefault(petId: "meru"),
            characterDescription: "a coding companion",
            style: "chibi 3D",
            packagePath: "/tmp/pet",
            language: .zhHans
        )
        #expect(pack.atlasMarkdown().contains("Atlas 图片串提示词包"))
        #expect(pack.videoMarkdown().contains("循环视频提示词包"))
    }

    @Test("default recipe prompt pack includes language states")
    func defaultPromptPackIncludesLanguageStates() {
        let pack = PetAssetPromptPack(
            recipe: .codingAgentDefault(petId: "meru"),
            characterDescription: "a coding companion",
            style: "chibi 3D",
            packagePath: "/tmp/pet"
        )
        let markdown = pack.markdown()

        #expect(markdown.contains("## writing-swift"))
        #expect(markdown.contains("## writing-typescript"))
        #expect(markdown.contains("## remote-risk"))
        #expect(markdown.contains("## success"))
    }

    @Test("renders composed prompt for one selected state")
    func rendersComposedPromptForOneSelectedState() throws {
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
                ),
                PetAssetStateRecipe(
                    name: "failed",
                    motion: "reading an error panel",
                    durationSeconds: 4,
                    loop: true,
                    backgroundColor: "00FF00",
                    firstFrameEqualsLastFrame: true
                )
            ]
        )
        let pack = PetAssetPromptPack(
            recipe: recipe,
            characterDescription: "a coding companion",
            style: "chibi 3D",
            packagePath: "/tmp/pet",
            language: .en
        )

        let prompt = try #require(pack.composedPrompt(for: "failed", kind: .loopingVideo))

        #expect(prompt.stateName == "failed")
        #expect(prompt.finalPrompt.contains("## failed"))
        #expect(prompt.finalPrompt.contains("Common setup"))
        #expect(prompt.finalPrompt.contains("Character: a coding companion"))
        #expect(prompt.finalPrompt.contains("Motion: reading an error panel"))
        #expect(prompt.finalPrompt.contains("Video target"))
        #expect(prompt.finalPrompt.contains("Negative prompt"))
        #expect(!prompt.finalPrompt.contains("typing quickly"))
        #expect(!prompt.finalPrompt.contains("## running"))
    }

    @Test("renders Chinese composed atlas prompt sections")
    func rendersChineseComposedAtlasPromptSections() throws {
        let pack = PetAssetPromptPack(
            recipe: .codingAgentDefault(petId: "meru"),
            characterDescription: "一个桌面编程伙伴",
            style: "温暖 3D 风格",
            packagePath: "/tmp/pet",
            language: .zhHans
        )

        let prompt = try #require(pack.composedPrompt(for: "running", kind: .atlasImageSequence))

        #expect(prompt.finalPrompt.contains("## running"))
        #expect(prompt.finalPrompt.contains("通用设定"))
        #expect(prompt.finalPrompt.contains("当前状态需求"))
        #expect(prompt.finalPrompt.contains("Atlas 目标约束"))
        #expect(prompt.finalPrompt.contains("负面约束"))
        #expect(prompt.finalPrompt.contains("一个桌面编程伙伴"))
    }
}
