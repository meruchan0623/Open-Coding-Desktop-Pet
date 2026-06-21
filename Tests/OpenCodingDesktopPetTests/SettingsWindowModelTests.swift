import Foundation
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("SettingsWindowModel")
struct SettingsWindowModelTests {
    @Test("selected pet summary is stable when no pet is selected")
    func selectedPetSummaryForAutomaticSelection() {
        let model = SettingsWindowModel(
            preferences: .default,
            pets: [],
            activityText: "",
            workflowText: "",
            promptPreviewText: "",
            diagnosticText: ""
        )

        #expect(model.selectedPetEntry == nil)
        #expect(model.selectedPetName == "自动选择")
        #expect(model.petHealthSummary == "未手动选择宠物，将使用可用的默认宠物。")
    }

    @Test("automatic selection shows the active imported pet when one is available")
    func automaticSelectionShowsImportedPet() {
        let model = SettingsWindowModel(
            preferences: .default,
            pets: [
                PetRegistryEntry(
                    id: "meru-photo-companion",
                    displayName: "Meru",
                    description: "",
                    rootURL: URL(fileURLWithPath: "/tmp/meru-photo-companion"),
                    validationStatus: .compatible,
                    diagnostic: PetPackageDiagnostic(
                        status: .compatible,
                        message: "spritesheetPath missing; using spritesheet.png read-only",
                        resolvedSpritesheetPath: "spritesheet.png"
                    )
                )
            ],
            activityText: "",
            workflowText: "",
            promptPreviewText: "",
            diagnosticText: ""
        )

        #expect(model.selectedPetEntry == nil)
        #expect(model.automaticPetEntry?.id == "meru-photo-companion")
        #expect(model.selectedPetName == "自动选择：Meru")
        #expect(model.petHealthSummary == "spritesheetPath missing; using spritesheet.png read-only")
    }

    @Test("diagnostic summary extracts readable status fields")
    func diagnosticSummaryExtractsReadableFields() {
        let model = SettingsWindowModel(
            preferences: .default,
            pets: [],
            activityText: "正在跑测试",
            workflowText: "Repository: /repo\nPrompt template: /repo/prompts.md",
            promptPreviewText: "",
            diagnosticText: """
            Open Coding Desktop Pet Diagnostic Snapshot
            -----------------------------------------
            Codex Home: /Users/example/.codex
            Package: Built In
            Snapshot Count: 2
            Resolved State: running
            Latest Diagnostic:
            status: ok
            database: /Users/example/.codex/state_5.sqlite
            rollout: /Users/example/.codex/rollout.jsonl
            """
        )

        let summary = model.diagnosticsSummary

        #expect(summary.codexHome == "/Users/example/.codex")
        #expect(summary.packageName == "Built In")
        #expect(summary.snapshotCount == "2")
        #expect(summary.resolvedState == "running")
        #expect(summary.databasePath == "/Users/example/.codex/state_5.sqlite")
        #expect(summary.rolloutPath == "/Users/example/.codex/rollout.jsonl")
        #expect(summary.repositoryPath == "/repo")
        #expect(summary.promptTemplatePath == "/repo/prompts.md")
    }

    @Test("overview activity summary hides raw debug status lines")
    func overviewActivitySummaryHidesDebugLines() {
        let model = SettingsWindowModel(
            preferences: OverlayPreferences(language: .en),
            pets: [],
            activityText: """
            Running tests
            - [normal] 修复拖拽手柄与浮窗缩放 / running
              codex · Swift · Running tests
            """,
            workflowText: "",
            promptPreviewText: "",
            diagnosticText: ""
        )

        #expect(model.activityHeadline == "Running tests")
        #expect(model.activityDetail == "修复拖拽手柄与浮窗缩放")
        #expect(model.activityDetail.contains("[normal]") == false)
        #expect(model.activityDetail.contains("/ running") == false)
    }

    @Test("idle overview activity has a useful empty state")
    func idleOverviewActivityHasUsefulEmptyState() {
        let model = SettingsWindowModel(
            preferences: .default,
            pets: [],
            activityText: "空闲",
            workflowText: "",
            promptPreviewText: "",
            diagnosticText: ""
        )

        #expect(model.activityHeadline == "空闲")
        #expect(model.activityDetail == "没有正在运行的任务")
        #expect(model.recentActivityText == "暂无近期任务。开始使用 Codex 后，这里会显示最近活动。")
    }

    @Test("settings model builds separate atlas and video prompt previews")
    func settingsModelBuildsSeparatePromptPreviews() {
        var preferences = OverlayPreferences.default
        preferences.selectedPetID = "meru"
        preferences.assetPromptPreferences.characterDescription = "Meru with a tiny laptop"
        preferences.assetPromptPreferences.styleGuide = "soft 3D"
        preferences.assetPromptPreferences.selectedKind = .atlasImageSequence

        let model = SettingsWindowModel(
            preferences: preferences,
            pets: [],
            currentPetPackage: PetPackage(id: "meru", displayName: "Meru", description: ""),
            activityText: "",
            workflowText: "",
            promptPreviewText: "",
            diagnosticText: ""
        )

        #expect(model.selectedPromptPreviewText.contains("Meru with a tiny laptop"))
        #expect(model.atlasPromptPreviewText.contains("Atlas"))
        #expect(model.videoPromptPreviewText.contains("Video target"))
        #expect(model.selectedPromptPreviewText.contains("## idle"))
        #expect(!model.selectedPromptPreviewText.contains("## running"))
    }

    @Test("settings model exposes prompt field guide rows")
    func settingsModelExposesPromptFieldGuideRows() {
        var preferences = OverlayPreferences.default
        preferences.assetPromptPreferences.promptDraft = .zhHansMock

        let model = SettingsWindowModel(
            preferences: preferences,
            pets: [],
            currentPetPackage: PetPackage(id: "meru", displayName: "Meru", description: ""),
            activityText: "",
            workflowText: "",
            promptPreviewText: "",
            diagnosticText: ""
        )

        #expect(model.assetPromptControlRows.map(\.id) == [.promptTarget, .promptLanguage, .promptState])
        #expect(model.assetPromptFieldRows.map(\.id) == [
            .characterDescription,
            .styleGuide,
            .backgroundColor,
            .outputCanvas,
            .negativePrompt
        ])
        #expect(model.assetPromptFieldRows.allSatisfy { !$0.title.isEmpty })
        #expect(model.assetPromptFieldRows.allSatisfy { !$0.detail.isEmpty })
        #expect(model.assetPromptFieldRows.first { $0.id == .styleGuide }?.mockValue.contains("3D") == true)
    }

    @Test("settings model exposes per-state prompt rows")
    func settingsModelExposesPerStatePromptRows() {
        var preferences = OverlayPreferences.default
        preferences.assetPromptPreferences.promptDraft = .zhHansMock

        let model = SettingsWindowModel(
            preferences: preferences,
            pets: [],
            currentPetPackage: PetPackage(id: "meru", displayName: "Meru", description: ""),
            activityText: "",
            workflowText: "",
            promptPreviewText: "",
            diagnosticText: ""
        )

        #expect(model.assetPromptStateRows.first?.stateName == "idle")
        #expect(model.assetPromptStateRows.contains { $0.stateName == "running" })
        #expect(model.assetPromptStateRows.contains { $0.stateName == "failed" })
        #expect(model.selectedPromptPreviewText.contains("## idle"))
        #expect(model.selectedPromptPreviewText.contains("通用设定"))
        #expect(!model.selectedPromptPreviewText.contains("## running"))
    }
}
