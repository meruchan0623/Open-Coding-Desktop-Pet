import Testing
@testable import OpenCodingDesktopPetCore

@Suite("Localizer")
struct LocalizerTests {
    @Test("settings UI keys have Chinese and English copy")
    func settingsUIKeysHaveCopy() {
        let keys: [Localizer.Key] = [
            .settingsOverview,
            .settingsAppearance,
            .settingsCodexConnection,
            .settingsPetsAndAssets,
            .settingsDiagnostics,
            .connectionHealthy,
            .connectionNeedsAttention,
            .showTaskPanel,
            .hideTaskPanel,
            .copyCurrentStatus,
            .copyDiagnostics,
            .chooseFolder,
            .automaticPetDescription,
            .clickThroughWarning,
            .invalidPollInterval,
            .animationContentScale,
            .animationContentScaleDetail,
            .petHorizontalAlignment,
            .petAlignLeft,
            .petAlignRight,
            .statusMenuCurrentStatus,
            .resetWindowLayout,
            .restoreHiddenStatusCards
        ]

        for key in keys {
            #expect(!Localizer.text(key, language: .zhHans).isEmpty)
            #expect(!Localizer.text(key, language: .en).isEmpty)
            #expect(Localizer.text(key, language: .zhHans) != key.rawValue)
            #expect(Localizer.text(key, language: .en) != key.rawValue)
        }
    }

    @Test("appearance copy matches task panel terminology")
    func appearanceCopyMatchesTaskPanelTerminology() {
        #expect(Localizer.text(.lockAspectRatio, language: .zhHans).contains("586:630"))
        #expect(Localizer.text(.lockAspectRatio, language: .en).contains("586:630"))
        #expect(Localizer.text(.showStatusBubble, language: .zhHans).contains("任务面板"))
        #expect(Localizer.text(.showStatusBubble, language: .en).contains("Task Panel"))
        #expect(Localizer.text(.statusBubblePlacement, language: .zhHans).contains("面板位置"))
        #expect(Localizer.text(.statusBubblePlacement, language: .en).contains("Panel Position"))
        #expect(Localizer.text(.animationContentScale, language: .zhHans).contains("动画内容缩放"))
        #expect(Localizer.text(.animationContentScale, language: .en).contains("Animation Content Scale"))
        #expect(Localizer.text(.petHorizontalAlignment, language: .zhHans).contains("人物对齐"))
        #expect(Localizer.text(.petHorizontalAlignment, language: .en).contains("Character Alignment"))
    }

    @Test("asset prompt field guide copy is localized")
    func assetPromptFieldGuideCopyIsLocalized() {
        let keys: [Localizer.Key] = [
            .promptState,
            .promptTargetDetail,
            .promptLanguageDetail,
            .promptStateDetail,
            .characterDescriptionDetail,
            .styleGuideDetail,
            .backgroundColorDetail,
            .outputCanvasDetail,
            .negativePromptDetail,
            .fillChineseMockPrompt
        ]

        for key in keys {
            #expect(!Localizer.text(key, language: .zhHans).isEmpty)
            #expect(!Localizer.text(key, language: .en).isEmpty)
            #expect(Localizer.text(key, language: .zhHans) != key.rawValue)
            #expect(Localizer.text(key, language: .en) != key.rawValue)
        }
    }
}
