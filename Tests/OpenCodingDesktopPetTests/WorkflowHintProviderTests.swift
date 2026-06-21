import Foundation
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("WorkflowHintProvider")
struct WorkflowHintProviderTests {
    @Test("builds copyable shell hook and asset recipe commands")
    func buildsCopyableCommands() {
        let hints = WorkflowHintProvider(repositoryRoot: "/tmp/Open Coding Desktop Pet")

        #expect(hints.shellHookCommand.contains("./scripts/install-shell-hook.sh"))
        #expect(hints.shellHookCommand.contains("'/tmp/Open Coding Desktop Pet'"))
        #expect(hints.assetRecipeCommand(petId: "meru").contains("swift run petctl recipe --pet-id 'meru'"))
        #expect(hints.assetRecipeCommand(petId: "meru").contains("> asset-recipe.json"))
    }

    @Test("builds atlas and video prompt pack text for draft kind")
    func buildsPromptPackMarkdownForKind() {
        let hints = WorkflowHintProvider(repositoryRoot: "/tmp/Open Coding Desktop Pet")
        let draft = PetAssetPromptDraft(
            selectedKind: .atlasImageSequence,
            language: .en,
            characterDescription: "tiny laptop coding pet",
            styleGuide: "clean chibi style",
            backgroundColor: "00FF00",
            outputCanvas: "square",
            negativePrompt: "no text",
            packagePath: "/tmp/meru"
        )

        #expect(hints.promptPackMarkdown(
            petId: "meru",
            draft: draft,
            kind: .atlasImageSequence
        ).contains("Atlas Image Sequence Prompt Pack"))
        #expect(hints.promptPackMarkdown(
            petId: "meru",
            draft: draft,
            kind: .loopingVideo
        ).contains("Looping Video Prompt Pack"))
    }

    @Test("builds single state composed prompt text")
    func buildsSingleStateComposedPromptText() {
        let hints = WorkflowHintProvider(repositoryRoot: "/tmp/Open Coding Desktop Pet")
        let draft = PetAssetPromptDraft(
            selectedKind: .loopingVideo,
            language: .en,
            characterDescription: "tiny laptop coding pet",
            styleGuide: "clean chibi style",
            backgroundColor: "00FF00",
            outputCanvas: "square",
            negativePrompt: "no text",
            packagePath: "/tmp/meru"
        )

        let text = hints.composedPromptText(
            petId: "meru",
            draft: draft,
            kind: .loopingVideo,
            stateName: "failed"
        )

        #expect(text.contains("## failed"))
        #expect(text.contains("Video target"))
        #expect(text.contains("tiny laptop coding pet"))
        #expect(!text.contains("## running"))
        #expect(!text.contains("typing quickly"))
    }

    @Test("builds import command and prompt template path")
    func buildsImportCommandAndPromptPath() {
        let root = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(
            at: root.appendingPathComponent("skills/pet-asset-factory/templates", isDirectory: true),
            withIntermediateDirectories: true
        )
        defer { try? FileManager.default.removeItem(at: root) }
        let templateURL = root.appendingPathComponent("skills/pet-asset-factory/templates/prompts.md")
        try? "# Prompt Template\n".write(to: templateURL, atomically: true, encoding: .utf8)

        let hints = WorkflowHintProvider(repositoryRoot: root.path, bundledResourceRoot: nil)
        let command = hints.importVideoCommand(
            state: "testing",
            inputPath: "/tmp/testing.mp4",
            packagePath: "/tmp/pet"
        )

        #expect(command.contains("--state 'testing'"))
        #expect(command.contains("--input '/tmp/testing.mp4'"))
        #expect(command.contains("--package '/tmp/pet'"))
        #expect(hints.promptTemplatePath == templateURL.path)
        #expect(hints.promptTemplateMarkdown.contains("# Prompt Template"))
    }

    @Test("fallback prompt and generated asset documents are never empty")
    func fallbackDocumentsAreNotEmpty() {
        let hints = WorkflowHintProvider(repositoryRoot: nil, bundledResourceRoot: nil)

        #expect(hints.promptTemplateMarkdown.contains("Coding Agent Pet Prompt Template"))
        #expect(hints.assetRecipeJSON(petId: "meru").contains("\"petId\""))
        #expect(hints.promptPackMarkdown(petId: "meru").contains("Atlas Image Sequence Prompt Pack"))
        #expect(hints.promptPackMarkdown(petId: "meru").contains("Looping Video Prompt Pack"))
        #expect(hints.promptPackMarkdown(petId: "meru").contains("## Import notes"))
        #expect(hints.workflowSummary(petId: "meru").contains("Prompt pack command"))
    }
}
