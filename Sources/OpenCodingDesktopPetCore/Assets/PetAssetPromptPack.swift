import Foundation

public struct PetAssetPromptPack: Equatable, Sendable {
    public var recipe: PetAssetRecipe
    public var characterDescription: String
    public var style: String
    public var packagePath: String
    public var language: PetAssetPromptLanguage
    public var outputCanvas: String
    public var negativePrompt: String

    public init(
        recipe: PetAssetRecipe,
        characterDescription: String,
        style: String,
        packagePath: String,
        language: PetAssetPromptLanguage = .en,
        outputCanvas: String = "square or portrait, centered full body",
        negativePrompt: String = "no text, no logos, no shadows, no reflections, no extra limbs, no cropped body"
    ) {
        self.recipe = recipe
        self.characterDescription = characterDescription
        self.style = style
        self.packagePath = packagePath
        self.language = language
        self.outputCanvas = outputCanvas
        self.negativePrompt = negativePrompt
    }

    public func markdown() -> String {
        [
            "# Open Coding Desktop Pet Prompt Pack",
            atlasMarkdown(),
            videoMarkdown(),
            importNotes()
        ]
            .joined(separator: "\n\n") + "\n"
    }

    public func markdown(kind: PetAssetPromptKind) -> String {
        kind == .atlasImageSequence ? atlasMarkdown() : videoMarkdown()
    }

    public func composedPrompt(
        for stateName: String?,
        kind: PetAssetPromptKind
    ) -> PetAssetComposedStatePrompt? {
        let resolvedStateName = stateName ?? recipe.states.first?.name
        guard let resolvedStateName else {
            return nil
        }
        guard let state = recipe.states.first(where: { $0.name == resolvedStateName }) else {
            return nil
        }

        let commonTitle = language == .zhHans ? "通用设定" : "Common setup"
        let stateTitle = language == .zhHans ? "当前状态需求" : "Current state requirements"
        let targetTitle: String
        switch kind {
        case .atlasImageSequence:
            targetTitle = language == .zhHans ? "Atlas 目标约束" : "Atlas target"
        case .loopingVideo:
            targetTitle = language == .zhHans ? "视频目标约束" : "Video target"
        }
        let negativeTitle = language == .zhHans ? "负面约束" : "Negative prompt"
        let targetDetail: String
        switch kind {
        case .atlasImageSequence:
            targetDetail = language == .zhHans
                ? "生成该状态的干净图片序列或 sprite atlas；循环状态首尾帧保持一致。"
                : "Generate one clean image sequence or sprite atlas for this state; keep first and final frames identical for loops."
        case .loopingVideo:
            targetDetail = language == .zhHans
                ? "生成无缝循环绿幕角色动画，推荐 24 或 30 fps。"
                : "Generate a seamless looping green-screen character animation, preferably 24 or 30 fps."
        }

        let commonSection = if language == .zhHans {
            [
                "### \(commonTitle)",
                "Pet ID: \(recipe.petId)",
                "角色: \(characterDescription)",
                "风格: \(style)",
                "背景: #\(normalizedBackgroundColor())",
                "输出画布: \(outputCanvas)"
            ].joined(separator: "\n")
        } else {
            [
                "### \(commonTitle)",
                "Pet ID: \(recipe.petId)",
                "Character: \(characterDescription)",
                "Style: \(style)",
                "Background: #\(normalizedBackgroundColor())",
                "Output: \(outputCanvas)"
            ].joined(separator: "\n")
        }
        let stateSection = if language == .zhHans {
            [
                "### \(stateTitle)",
                "动作: \(state.motion)",
                "时长: \(state.durationSeconds) 秒",
                "循环: \(state.loop ? "是" : "否")"
            ].joined(separator: "\n")
        } else {
            [
                "### \(stateTitle)",
                "Motion: \(state.motion)",
                "Duration: \(state.durationSeconds) seconds",
                "Loop: \(state.loop ? "true" : "false")"
            ].joined(separator: "\n")
        }
        let targetSection = [
            "### \(targetTitle)",
            targetDetail
        ].joined(separator: "\n")
        let negativeSection = [
            "### \(negativeTitle)",
            language == .zhHans ? "负面提示词: \(negativePrompt)" : negativePrompt
        ].joined(separator: "\n")

        return PetAssetComposedStatePrompt(
            stateName: state.name,
            kind: kind,
            language: language,
            commonSection: commonSection,
            stateSection: stateSection,
            targetSection: targetSection,
            negativeSection: negativeSection
        )
    }

    public func atlasMarkdown() -> String {
        var sections = [
            atlasHeader(),
            "Pet ID: \(recipe.petId)",
            "Character: \(characterDescription)",
            "Style: \(style)",
            "Background: #\(normalizedBackgroundColor())",
            "Output: \(outputCanvas)"
        ]

        sections.append(
            language == .zhHans
                ? "以下是用于生成 Atlas / 图片序列的提示词。"
                : "Use the following prompts to generate Atlas image sequence assets."
        )

        for state in recipe.states {
            sections.append(atlasMarkdown(for: state))
        }

        return sections.joined(separator: "\n\n")
    }

    public func videoMarkdown() -> String {
        var sections = [
            videoHeader(),
            "Pet ID: \(recipe.petId)",
            "Character: \(characterDescription)",
            "Style: \(style)",
            "Background: #\(normalizedBackgroundColor())",
            "Output: \(outputCanvas)",
            "Negative prompt: \(negativePrompt)"
        ]

        sections.append(
            language == .zhHans
                ? "以下是用于生成循环绿幕视频的提示词。"
                : "Use these prompts to generate a seamless looping green-screen video."
        )

        for state in recipe.states {
            sections.append(videoMarkdown(for: state))
        }

        return sections.joined(separator: "\n\n")
    }

    private func atlasHeader() -> String {
        language == .zhHans ? "# Atlas 图片串提示词包" : "# Atlas Image Sequence Prompt Pack"
    }

    private func videoHeader() -> String {
        language == .zhHans ? "# 循环视频提示词包" : "# Looping Video Prompt Pack"
    }

    private func atlasMarkdown(for state: PetAssetStateRecipe) -> String {
        [
            "## \(state.name)",
            "",
            "Motion: \(state.motion)",
            "Duration: \(state.durationSeconds) seconds",
            "Atlas target: one clean frame sequence or sprite atlas for this state",
            "Frame requirements: first frame equals final frame when loop is true",
            "Frame count guidance: 8-16 clean frames unless the model supports more",
            "Canvas: \(outputCanvas)",
            "Background: #\(normalizedBackgroundColor())",
            "Negative prompt: \(negativePrompt)"
        ]
            .joined(separator: "\n")
    }

    private func videoMarkdown(for state: PetAssetStateRecipe) -> String {
        [
            "## \(state.name)",
            "",
            "Create a seamless looping green-screen character animation.",
            "Motion: \(state.motion)",
            "Duration: \(state.durationSeconds) seconds",
            "Frame rate target: 24 or 30 fps",
            "Loop requirement: keep first and last frame identical.",
            "Canvas: \(outputCanvas)",
            "Background: #\(normalizedBackgroundColor())",
            "Negative prompt: \(negativePrompt)"
        ]
            .joined(separator: "\n")
    }

    private func importNotes() -> String {
        [
            "## Import notes",
            "After rendering each state, import with:",
            "",
            "```bash",
            "swift run petctl import-video \\",
            "  --state \(shellEscaped(previewImportState())) \\",
            "  --input \(shellEscaped("\(packagePath)/\(previewImportState()).mp4")) \\",
            "  --package \(shellEscaped(packagePath)) \\",
            "  --key-color \(normalizedBackgroundColor()) \\",
            "  --fps 30",
            "```"
        ].joined(separator: "\n")
    }

    private func previewImportState() -> String {
        recipe.states.first?.name ?? "running"
    }

    private func normalizedBackgroundColor() -> String {
        let value = recipe.states.first?.backgroundColor
            .replacingOccurrences(of: "#", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased() ?? "00FF00"
        return isValidHexColor(value) ? value : "00FF00"
    }

    private func isValidHexColor(_ value: String) -> Bool {
        guard value.count == 6 else { return false }
        let allowed = CharacterSet(charactersIn: "0123456789ABCDEF")
        return value.unicodeScalars.allSatisfy { allowed.contains($0) }
    }

    private func shellEscaped(_ value: String) -> String {
        "'\(value.replacingOccurrences(of: "'", with: "'\\''"))'"
    }
}
