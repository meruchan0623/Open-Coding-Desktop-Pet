import Foundation
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("OverlayPreferences")
struct OverlayPreferencesTests {
    @Test("defaults preserve codex aspect ratio and interaction flags")
    func defaults() {
        let preferences = OverlayPreferences.default

        #expect(abs(preferences.frame.width / preferences.frame.height - OverlayPreferences.codexWindowAspectRatio) < 0.001)
        #expect(preferences.alwaysOnTop == true)
        #expect(preferences.isClickThrough == false)
        #expect(preferences.lockAspectRatio == false)
        #expect(preferences.language == .zhHans)
        #expect(preferences.codexHomePath == nil)
        #expect(preferences.selectedPetID == nil)
        #expect(preferences.showStatusBubble == true)
        #expect(preferences.statusBubblePlacement == .top)
        #expect(preferences.petHorizontalAlignment == .right)
        #expect(preferences.showResizeHandle == true)
        #expect(preferences.isTaskPanelCollapsed == false)
        #expect(preferences.enableShellIntegration == true)
        #expect(preferences.pollIntervalSeconds == 0.5)
        #expect(preferences.petContentWidth == 212)
        #expect(preferences.taskPanelScale == 0.82)
        #expect(preferences.animationContentScale == 1.20)
        #expect(OverlayPreferences.minimumTaskPanelScale == 0.60)
        #expect(OverlayPreferences.maximumTaskPanelScale == 1.40)
        #expect(OverlayPreferences.minimumAnimationContentScale == 0.75)
        #expect(OverlayPreferences.maximumAnimationContentScale == 2.50)
    }

    @Test
    func defaultsUseTaskPanelWindowGeometry() {
        let preferences = OverlayPreferences.default

        #expect(preferences.frame.width == 586)
        #expect(preferences.frame.height == 630)
        #expect(preferences.lockAspectRatio == false)
        #expect(preferences.isTaskPanelCollapsed == false)
    }

    @Test("resetting window layout preserves data source and pet choices")
    func resettingWindowLayoutPreservesDataSourceAndPetChoices() {
        let preferences = OverlayPreferences(
            frame: CodableRect(x: 44, y: 55, width: 820, height: 700),
            alwaysOnTop: false,
            isClickThrough: true,
            lockAspectRatio: true,
            language: .en,
            codexHomePath: "/tmp/codex-home",
            selectedPetID: "meru",
            showStatusBubble: false,
            statusBubblePlacement: .left,
            petHorizontalAlignment: .left,
            showResizeHandle: false,
            isTaskPanelCollapsed: true,
            petContentWidth: 340,
            taskPanelScale: 1.2,
            animationContentScale: 2.0,
            enableShellIntegration: false,
            pollIntervalSeconds: 3
        )

        let reset = preferences.resettingWindowLayout()

        #expect(reset.frame == OverlayPreferences.defaultFrame)
        #expect(reset.showStatusBubble == true)
        #expect(reset.statusBubblePlacement == .top)
        #expect(reset.petHorizontalAlignment == .right)
        #expect(reset.showResizeHandle == true)
        #expect(reset.isTaskPanelCollapsed == false)
        #expect(reset.petContentWidth == OverlayPreferences.defaultPetContentWidth)
        #expect(reset.taskPanelScale == OverlayPreferences.defaultTaskPanelScale)
        #expect(reset.animationContentScale == OverlayPreferences.defaultAnimationContentScale)
        #expect(reset.language == .en)
        #expect(reset.codexHomePath == "/tmp/codex-home")
        #expect(reset.selectedPetID == "meru")
        #expect(reset.enableShellIntegration == false)
        #expect(reset.pollIntervalSeconds == 3)
    }

    @Test("applies Chinese mock prompt fields without replacing target or package path")
    func appliesChineseMockPromptFieldsWithoutReplacingTargetOrPackagePath() {
        var preferences = OverlayPreferences.AssetPromptPreferences(
            selectedKind: .loopingVideo,
            language: .en,
            characterDescription: "old character",
            styleGuide: "old style",
            backgroundColor: "112233",
            outputCanvas: "old canvas",
            negativePrompt: "old negative",
            packagePath: "/tmp/real-pet"
        )

        preferences.applyChineseMockPromptFields()

        #expect(preferences.selectedKind == .loopingVideo)
        #expect(preferences.packagePath == "/tmp/real-pet")
        #expect(preferences.language == .zhHans)
        #expect(preferences.characterDescription.contains("桌面编程伙伴"))
        #expect(preferences.styleGuide.contains("3D"))
        #expect(preferences.backgroundColor == "00FF00")
        #expect(preferences.outputCanvas.contains("角色完整居中"))
        #expect(preferences.negativePrompt.contains("不要文字"))
    }

    @Test
    func decodeMigratesMissingPanelSizingPreferences() throws {
        let data = """
        {
          "frame": { "x": 100, "y": 200, "width": 586, "height": 630 },
          "alwaysOnTop": true,
          "isClickThrough": false,
          "lockAspectRatio": false,
          "language": "zhHans"
        }
        """.data(using: .utf8)!

        let preferences = try JSONDecoder().decode(OverlayPreferences.self, from: data)

        #expect(preferences.petContentWidth == 212)
        #expect(preferences.taskPanelScale == 0.82)
        #expect(preferences.animationContentScale == 1.20)
        #expect(preferences.petHorizontalAlignment == .right)
    }

    @Test
    func decodeClampsPanelSizingPreferences() throws {
        let data = """
        {
          "frame": { "x": 100, "y": 200, "width": 586, "height": 630 },
          "alwaysOnTop": true,
          "isClickThrough": false,
          "lockAspectRatio": false,
          "language": "zhHans",
          "petContentWidth": 999,
          "taskPanelScale": 9.0,
          "animationContentScale": 9.0
        }
        """.data(using: .utf8)!

        let preferences = try JSONDecoder().decode(OverlayPreferences.self, from: data)

        #expect(preferences.petContentWidth == OverlayPreferences.maximumPetContentWidth)
        #expect(preferences.taskPanelScale == OverlayPreferences.maximumTaskPanelScale)
        #expect(preferences.animationContentScale == OverlayPreferences.maximumAnimationContentScale)
    }

    @Test("decode clamps low scale preferences")
    func decodeClampsLowScalePreferences() throws {
        let data = """
        {
          "frame": { "x": 100, "y": 200, "width": 586, "height": 630 },
          "alwaysOnTop": true,
          "isClickThrough": false,
          "lockAspectRatio": false,
          "language": "zhHans",
          "taskPanelScale": 0.2,
          "animationContentScale": 0.2
        }
        """.data(using: .utf8)!

        let preferences = try JSONDecoder().decode(OverlayPreferences.self, from: data)

        #expect(preferences.taskPanelScale == OverlayPreferences.minimumTaskPanelScale)
        #expect(preferences.animationContentScale == OverlayPreferences.minimumAnimationContentScale)
    }

    @Test
    func decodeMigratesMissingTaskPanelCollapseFlag() throws {
        let data = """
        {
          "frame": { "x": 100, "y": 200, "width": 128, "height": 138.6666666667 },
          "alwaysOnTop": true,
          "isClickThrough": false,
          "lockAspectRatio": true,
          "language": "zhHans"
        }
        """.data(using: .utf8)!

        let preferences = try JSONDecoder().decode(OverlayPreferences.self, from: data)

        #expect(preferences.isTaskPanelCollapsed == false)
    }

    @Test
    func decodeMigratesRunawayTaskPanelFrameToDefaultGeometry() throws {
        let data = """
        {
          "frame": { "x": 10, "y": 20, "width": 2048, "height": 640 },
          "alwaysOnTop": true,
          "isClickThrough": false,
          "lockAspectRatio": false,
          "language": "zhHans"
        }
        """.data(using: .utf8)!

        let preferences = try JSONDecoder().decode(OverlayPreferences.self, from: data)

        #expect(preferences.frame.width == OverlayPreferences.defaultFrame.width)
        #expect(preferences.frame.height == OverlayPreferences.defaultFrame.height)
    }

    @Test
    func decodeMigratesNarrowLeftPlacementToTopPanel() throws {
        let data = """
        {
          "frame": { "x": 10, "y": 20, "width": 586, "height": 630 },
          "alwaysOnTop": true,
          "isClickThrough": false,
          "lockAspectRatio": false,
          "language": "zhHans",
          "statusBubblePlacement": "left"
        }
        """.data(using: .utf8)!

        let preferences = try JSONDecoder().decode(OverlayPreferences.self, from: data)

        #expect(preferences.statusBubblePlacement == .top)
        #expect(preferences.frame.width == OverlayPreferences.defaultFrame.width)
        #expect(preferences.frame.height == OverlayPreferences.defaultFrame.height)
    }

    @Test
    func decodeMigratesNarrowBottomPlacementToTopPanel() throws {
        let data = """
        {
          "frame": { "x": 10, "y": 20, "width": 440, "height": 421 },
          "alwaysOnTop": true,
          "isClickThrough": false,
          "lockAspectRatio": false,
          "language": "zhHans",
          "statusBubblePlacement": "bottom",
          "petContentWidth": 120,
          "taskPanelScale": 0.6
        }
        """.data(using: .utf8)!

        let preferences = try JSONDecoder().decode(OverlayPreferences.self, from: data)

        #expect(preferences.statusBubblePlacement == .top)
        #expect(preferences.petContentWidth == OverlayPreferences.defaultPetContentWidth)
        #expect(preferences.taskPanelScale == OverlayPreferences.defaultTaskPanelScale)
    }

    @Test
    func decodeKeepsWideBottomPlacement() throws {
        let data = """
        {
          "frame": { "x": 10, "y": 20, "width": 720, "height": 680 },
          "alwaysOnTop": true,
          "isClickThrough": false,
          "lockAspectRatio": false,
          "language": "zhHans",
          "statusBubblePlacement": "bottom"
        }
        """.data(using: .utf8)!

        let preferences = try JSONDecoder().decode(OverlayPreferences.self, from: data)

        #expect(preferences.statusBubblePlacement == .bottom)
    }

    @Test("load returns defaults when no preference data exists")
    func loadReturnsDefaultsWhenEmpty() throws {
        let (store, defaults, suiteName) = makeStore()
        defer { defaults.removePersistentDomain(forName: suiteName) }
        #expect(try store.load() == OverlayPreferences.default)
    }

    @Test("load throws decodeFailed for invalid persistence payload")
    func loadThrowsOnDecodeFailure() throws {
        let (store, defaults, suiteName) = makeStore()
        defer { defaults.removePersistentDomain(forName: suiteName) }
        defaults.set(Data([0x00]), forKey: PreferencesStore.storageKey)

        #expect(throws: PreferencesStoreError.decodeFailed) {
            try store.load()
        }
    }

    @Test("save writes and load reads preferences consistently")
    func saveAndLoadRoundTrip() throws {
        let (store, defaults, suiteName) = makeStore()
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let savedPreferences = OverlayPreferences(
            frame: CodableRect(x: 12, y: 34, width: 820, height: 630),
            alwaysOnTop: false,
            isClickThrough: true,
            lockAspectRatio: false,
            language: .en,
            codexHomePath: "/tmp/codex-home",
            selectedPetID: "meru",
            showStatusBubble: false,
            statusBubblePlacement: .left,
            petHorizontalAlignment: .left,
            showResizeHandle: false,
            petContentWidth: 260,
            taskPanelScale: 0.9,
            animationContentScale: 1.34,
            enableShellIntegration: false,
            pollIntervalSeconds: 2.5
        )

        try store.save(savedPreferences)
        let loaded = try store.load()

        #expect(loaded == savedPreferences)
        #expect(loaded.petHorizontalAlignment == .left)
    }

    @Test("load migrates legacy overlay-only preference payload")
    func loadMigratesLegacyPayload() throws {
        let (store, defaults, suiteName) = makeStore()
        defer { defaults.removePersistentDomain(forName: suiteName) }
        defaults.set(
            """
            {
              "frame": {"x": 44, "y": 55, "width": 192, "height": 208},
              "alwaysOnTop": false,
              "isClickThrough": true,
              "lockAspectRatio": false
            }
            """.data(using: .utf8)!,
            forKey: PreferencesStore.storageKey
        )

        let loaded = try store.load()

        #expect(loaded.frame == CodableRect(x: 44, y: 55, width: 192, height: 208))
        #expect(loaded.alwaysOnTop == false)
        #expect(loaded.isClickThrough == true)
        #expect(loaded.lockAspectRatio == false)
        #expect(loaded.language == .zhHans)
        #expect(loaded.showStatusBubble == true)
        #expect(loaded.statusBubblePlacement == .top)
        #expect(loaded.petHorizontalAlignment == .right)
        #expect(loaded.showResizeHandle == true)
        #expect(loaded.enableShellIntegration == true)
        #expect(loaded.pollIntervalSeconds == 0.5)
        #expect(loaded.animationContentScale == 1.20)
    }

    @Test("decodes asset prompt preferences with defaults from old payload")
    func decodesAssetPromptPreferencesWithDefaultsFromOldPayload() throws {
        let data = """
        {
          "language": "zhHans",
          "showStatusBubble": true
        }
        """.data(using: .utf8)!

        let preferences = try JSONDecoder().decode(OverlayPreferences.self, from: data)

        #expect(preferences.assetPromptPreferences.selectedKind == .atlasImageSequence)
        #expect(preferences.assetPromptPreferences.language == .en)
        #expect(preferences.assetPromptPreferences.normalizedBackgroundColor == "00FF00")
    }

    @Test("normalizes asset prompt background color")
    func normalizesAssetPromptBackgroundColor() {
        var preferences = OverlayPreferences.AssetPromptPreferences.default
        preferences.backgroundColor = "#00ff00"
        #expect(preferences.normalizedBackgroundColor == "00FF00")
        preferences.backgroundColor = "bad"
        #expect(preferences.normalizedBackgroundColor == "00FF00")
    }
}

private func makeStore() -> (PreferencesStore, UserDefaults, String) {
    let suiteName = "OverlayPreferencesTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    return (PreferencesStore(defaults: defaults), defaults, suiteName)
}
