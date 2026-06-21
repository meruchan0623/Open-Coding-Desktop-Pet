import Foundation

public struct WorkflowHintProvider: Equatable, Sendable {
    public var repositoryRoot: String?
    public var bundledResourceRoot: String?

    public init(
        repositoryRoot: String? = AppRuntimePaths.resolveRepositoryRoot(),
        bundledResourceRoot: String? = Bundle.main.resourceURL?.path
    ) {
        self.repositoryRoot = repositoryRoot
        self.bundledResourceRoot = bundledResourceRoot
    }

    public var shellHookCommand: String {
        guard let repositoryRoot else {
            return "Set OPEN_CODING_DESKTOP_PET_REPOSITORY_ROOT to the project folder, then run ./scripts/install-shell-hook.sh"
        }
        return "cd \(shellEscaped(repositoryRoot)) && ./scripts/install-shell-hook.sh && source ~/.zshrc"
    }

    public func assetRecipeCommand(petId: String = "coding-agent-pet") -> String {
        guard let repositoryRoot else {
            return "Repository not found. Set OPEN_CODING_DESKTOP_PET_REPOSITORY_ROOT before running petctl recipe."
        }
        return "cd \(shellEscaped(repositoryRoot)) && swift run petctl recipe --pet-id \(shellEscaped(petId)) > asset-recipe.json"
    }

    public func promptPackMarkdown(
        petId: String = "coding-agent-pet",
        character: String = "small coding desktop pet with expressive ears",
        style: String = "clean pixel-art app companion"
    ) -> String {
        PetAssetPromptPack(
            recipe: .codingAgentDefault(petId: petId),
            characterDescription: character,
            style: style,
            packagePath: defaultPackagePath(petId: petId)
        ).markdown()
    }

    public func promptPackMarkdown(
        petId: String,
        draft: PetAssetPromptDraft,
        kind: PetAssetPromptKind
    ) -> String {
        let recipe = PetAssetRecipe.codingAgentDefault(
            petId: petId,
            backgroundColor: draft.backgroundColor
        )
        let studio = PetAssetPromptStudio(
            recipe: recipe,
            draft: draft
        )
        return studio.copyText(for: kind)
    }

    public func composedPromptText(
        petId: String,
        draft: PetAssetPromptDraft,
        kind: PetAssetPromptKind,
        stateName: String?
    ) -> String {
        let recipe = PetAssetRecipe.codingAgentDefault(
            petId: petId,
            backgroundColor: draft.backgroundColor
        )
        let studio = PetAssetPromptStudio(
            recipe: recipe,
            draft: draft
        )
        return studio.composedPromptText(for: stateName, kind: kind)
    }

    public func importVideoCommand(
        state: String = "running",
        inputPath: String = "/absolute/path/to/running.mp4",
        packagePath: String = "/absolute/path/to/pet-package"
    ) -> String {
        guard let repositoryRoot else {
            return "Repository not found. Set OPEN_CODING_DESKTOP_PET_REPOSITORY_ROOT before running petctl import-video."
        }
        return """
        cd \(shellEscaped(repositoryRoot)) && swift run petctl import-video \\
          --state \(shellEscaped(state)) \\
          --input \(shellEscaped(inputPath)) \\
          --package \(shellEscaped(packagePath)) \\
          --key-color 00FF00 \\
          --fps 30
        """
    }

    public var promptTemplatePath: String {
        promptTemplateURL?.path ?? "Prompt template not found"
    }

    public var promptTemplateURL: URL? {
        AppRuntimePaths.promptTemplateURL(
            repositoryRoot: repositoryRoot,
            bundledResourceRoot: bundledResourceRoot
        )
    }

    public var promptTemplateMarkdown: String {
        if let promptTemplateURL,
           let text = try? String(contentsOf: promptTemplateURL, encoding: .utf8),
           !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return text
        }

        return Self.fallbackPromptTemplateMarkdown
    }

    public func assetRecipeJSON(petId: String = "coding-agent-pet") -> String {
        let recipe = PetAssetRecipe.codingAgentDefault(petId: petId)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(recipe),
              let text = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return text
    }

    public func workflowSummary(petId: String = "coding-agent-pet") -> String {
        """
        Repository: \(repositoryRoot ?? "not found")
        Prompt template: \(promptTemplatePath)

        Shell hook:
        \(shellHookCommand)

        Asset recipe command:
        \(assetRecipeCommand(petId: petId))

        Prompt pack command:
        \(promptPackCommand(petId: petId))

        Import video example:
        \(importVideoCommand(packagePath: defaultPackagePath(petId: petId)))
        """
    }

    private func defaultPackagePath(petId: String) -> String {
        if let repositoryRoot {
            return "\(repositoryRoot)/.codex/pets/\(petId)"
        }
        return "\(NSHomeDirectory())/.codex/pets/\(petId)"
    }

    private func promptPackCommand(
        petId: String,
        character: String = "small coding desktop pet with expressive ears",
        style: String = "clean pixel-art app companion"
    ) -> String {
        guard let repositoryRoot else {
            return "Repository not found. Set OPEN_CODING_DESKTOP_PET_REPOSITORY_ROOT before running petctl prompts."
        }
        return """
        cd \(shellEscaped(repositoryRoot)) && swift run petctl prompts \\
          --pet-id \(shellEscaped(petId)) \\
          --character \(shellEscaped(character)) \\
          --style \(shellEscaped(style)) \\
          --package \(shellEscaped(defaultPackagePath(petId: petId))) \\
          --kind all
        """
    }

    private func shellEscaped(_ value: String) -> String {
        "'\(value.replacingOccurrences(of: "'", with: "'\\''"))'"
    }

    private static let fallbackPromptTemplateMarkdown = """
    # Coding Agent Pet Prompt Template

    Use this when the bundled template file cannot be located.

    ## First / Last Frame Prompt

    A small expressive coding desktop pet, clean silhouette, pure green background #00FF00, no text, no logo, no shadow, centered full body, same pose for first and last frame, loop-ready.

    ## Video Prompt

    Create a seamless 2-4 second loop of the pet reacting to a coding agent status. Keep the background pure #00FF00 for chroma key extraction. The motion must return to the starting pose exactly.

    ## Required States

    idle, running, testing, building, waiting, failed, review, remote-risk, success, writing-swift, writing-typescript, writing-python, writing-markdown, writing-yaml, writing-json, writing-shell.
    """
}
