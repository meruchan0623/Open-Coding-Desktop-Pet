import AppKit
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("StatusMenuController")
@MainActor
struct StatusMenuControllerTests {
    @Test("callbacks fire once when status menu actions are invoked")
    func callbacks() {
        var toggleCalls = 0
        var toggleTaskPanelCalls = 0
        var openSettingsCalls = 0
        var reloadCalls = 0
        var resetPetSizeCalls = 0
        var resetWindowLayoutCalls = 0
        var restoreHiddenCardsCalls = 0
        var copyCurrentStatusCalls = 0
        var copyDiagnosticsCalls = 0
        var copyShellHookCalls = 0
        let controller = StatusMenuController(
            onTogglePet: { toggleCalls += 1 },
            onToggleTaskPanel: { toggleTaskPanelCalls += 1 },
            onOpenSettings: { openSettingsCalls += 1 },
            onReload: { reloadCalls += 1 },
            onResetPetSize: { resetPetSizeCalls += 1 },
            onResetWindowLayout: { resetWindowLayoutCalls += 1 },
            onRestoreHiddenStatusCards: { restoreHiddenCardsCalls += 1 },
            onCopyCurrentStatus: { copyCurrentStatusCalls += 1 },
            onCopyDiagnostics: { copyDiagnosticsCalls += 1 },
            onCopyShellHookCommand: { copyShellHookCalls += 1 }
        )
        defer { controller.cleanup() }

        controller.installMenu(language: .zhHans)
        #expect(controller.statusSummaryMenuTitle() == "当前状态：空闲")
        controller.invokeToggle()
        controller.invokeToggleTaskPanel()
        controller.invokeOpenSettings()
        controller.invokeReload()
        controller.invokeResetPetSize()
        controller.invokeResetWindowLayout()
        controller.invokeRestoreHiddenStatusCards()
        controller.invokeCopyCurrentStatus()
        controller.invokeCopyDiagnostics()
        controller.invokeCopyShellHookCommand()

        #expect(toggleCalls == 1)
        #expect(toggleTaskPanelCalls == 1)
        #expect(openSettingsCalls == 1)
        #expect(reloadCalls == 1)
        #expect(resetPetSizeCalls == 1)
        #expect(resetWindowLayoutCalls == 1)
        #expect(restoreHiddenCardsCalls == 1)
        #expect(copyCurrentStatusCalls == 1)
        #expect(copyDiagnosticsCalls == 1)
        #expect(copyShellHookCalls == 1)
    }

    @Test("toggle title tracks visible state updates")
    func titleTracking() {
        let controller = StatusMenuController(
            onTogglePet: {},
            onOpenSettings: {},
            onReload: {}
        )
        defer { controller.cleanup() }

        controller.installMenu(language: .zhHans)
        #expect(controller.visibleMenuTitle() == "隐藏桌宠")
        #expect(controller.taskPanelMenuTitle() == "隐藏任务面板")
        #expect(controller.statusButtonToolTip() == "当前状态：空闲")
        #expect(controller.statusButtonAccessibilityLabel() == "当前状态：空闲")

        controller.setPetVisible(false)
        #expect(controller.visibleMenuTitle() == "显示桌宠")
        controller.setTaskPanelVisible(false)
        #expect(controller.taskPanelMenuTitle() == "显示任务面板")
        #expect(controller.statusButtonToolTip()?.contains("显示桌宠") == true)
        #expect(controller.statusButtonToolTip()?.contains("显示任务面板") == true)

        controller.invokeToggle()
        #expect(controller.visibleMenuTitle() == "隐藏桌宠")
        controller.invokeToggleTaskPanel()
        #expect(controller.taskPanelMenuTitle() == "隐藏任务面板")
        #expect(controller.statusButtonToolTip() == "当前状态：空闲")
    }

    @Test("menu can switch to English and uses template image")
    func menuLocalizationAndTemplateIcon() {
        let controller = StatusMenuController(
            onTogglePet: {},
            onOpenSettings: {},
            onReload: {}
        )
        defer { controller.cleanup() }

        controller.installMenu(language: .en)

        #expect(controller.visibleMenuTitle() == "Hide Pet")
        #expect(controller.taskPanelMenuTitle() == "Hide Task Panel")
        #expect(controller.statusSummaryMenuTitle().contains("Current Status"))
        controller.setStatusSummary("Running tests")
        #expect(controller.statusSummaryMenuTitle().contains("Running tests"))
        #expect(controller.statusButtonToolTip()?.contains("Running tests") == true)
        #expect(controller.statusButtonAccessibilityLabel()?.contains("Running tests") == true)
        #expect(controller.installedMenuTitles().contains("Open Settings"))
        #expect(controller.installedMenuTitles().contains("Hide Task Panel"))
        #expect(controller.installedMenuTitles().contains("Reset Pet Size"))
        #expect(controller.installedMenuTitles().contains("Reset Window Layout"))
        #expect(controller.installedMenuTitles().contains("Restore Hidden Status Cards"))
        #expect(controller.isRestoreHiddenStatusCardsEnabled() == false)
        #expect(controller.restoreHiddenStatusCardsMenuTitle() == "Restore Hidden Status Cards")
        controller.setHiddenStatusCardCount(2)
        #expect(controller.isRestoreHiddenStatusCardsEnabled() == true)
        #expect(controller.restoreHiddenStatusCardsMenuTitle() == "Restore Hidden Status Cards (2)")
        controller.setHiddenStatusCardCount(-1)
        #expect(controller.isRestoreHiddenStatusCardsEnabled() == false)
        #expect(controller.restoreHiddenStatusCardsMenuTitle() == "Restore Hidden Status Cards")
        #expect(controller.installedMenuTitles().contains("Copy Current Status"))
        #expect(controller.installedMenuTitles().contains("Copy Diagnostics"))
        #expect(controller.installedMenuTitles().contains("Copy Shell Hook Command"))
        #expect(!controller.installedMenuTitles().contains("Copy Asset Recipe Command"))
        #expect(!controller.installedMenuTitles().contains("Copy Asset Recipe JSON"))
        #expect(!controller.installedMenuTitles().contains("Copy Prompt Template"))
        #expect(!controller.installedMenuTitles().contains("Copy Prompt Pack"))
        #expect(!controller.installedMenuTitles().contains("Open Prompt Templates"))
        #expect(controller.hasTemplateStatusImage() == true)
    }

    @Test("menu hides asset prompt actions")
    func menuHidesAssetPromptActions() {
        let controller = StatusMenuController(
            onTogglePet: {},
            onOpenSettings: {},
            onReload: {}
        )
        defer { controller.cleanup() }

        controller.installMenu(language: .zhHans)

        #expect(controller.installedMenuTitles().contains("复制素材配方命令") == false)
        #expect(controller.installedMenuTitles().contains("Copy Asset Recipe Command") == false)
        #expect(controller.installedMenuTitles().contains("复制素材配置 JSON") == false)
        #expect(controller.installedMenuTitles().contains("打开素材提示词模板") == false)
    }

    @Test("cleanup is idempotent")
    func cleanupIdempotent() {
        var openSettingsCalls = 0
        let controller = StatusMenuController(
            onTogglePet: {},
            onOpenSettings: { openSettingsCalls += 1 },
            onReload: {}
        )
        controller.installMenu(language: .zhHans)
        controller.setPetVisible(false)

        controller.cleanup()
        controller.cleanup()

        #expect(controller.visibleMenuTitle() == "显示桌宠")
        controller.invokeOpenSettings()
        #expect(openSettingsCalls == 1)
    }

    @Test("status item menu exposes settings and invokes the settings callback")
    func statusItemMenuOpensSettings() {
        var openSettingsCalls = 0
        let controller = StatusMenuController(
            onTogglePet: {},
            onOpenSettings: { openSettingsCalls += 1 },
            onReload: {}
        )
        defer { controller.cleanup() }

        controller.installMenu(language: .zhHans)

        #expect(controller.installedMenuTitles().contains("设置"))
        controller.invokeOpenSettings()
        #expect(openSettingsCalls == 1)
    }

    @Test("restore hidden cards menu shows localized count")
    func restoreHiddenCardsMenuShowsLocalizedCount() {
        let controller = StatusMenuController(
            onTogglePet: {},
            onOpenSettings: {},
            onReload: {}
        )
        defer { controller.cleanup() }

        controller.installMenu(language: .zhHans)
        #expect(controller.restoreHiddenStatusCardsMenuTitle() == "恢复隐藏的状态卡片")

        controller.setHiddenStatusCardCount(3)

        #expect(controller.restoreHiddenStatusCardsMenuTitle() == "恢复隐藏的状态卡片（3）")
        #expect(controller.isRestoreHiddenStatusCardsEnabled() == true)
    }
}
