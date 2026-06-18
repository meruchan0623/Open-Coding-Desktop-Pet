import AppKit
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("StatusMenuController")
@MainActor
struct StatusMenuControllerTests {
    @Test("callbacks fire once when status menu actions are invoked")
    func callbacks() {
        var toggleCalls = 0
        var openSettingsCalls = 0
        var reloadCalls = 0
        let controller = StatusMenuController(
            onTogglePet: { toggleCalls += 1 },
            onOpenSettings: { openSettingsCalls += 1 },
            onReload: { reloadCalls += 1 }
        )
        defer { controller.cleanup() }

        controller.installMenu()
        controller.invokeToggle()
        controller.invokeOpenSettings()
        controller.invokeReload()

        #expect(toggleCalls == 1)
        #expect(openSettingsCalls == 1)
        #expect(reloadCalls == 1)
    }

    @Test("toggle title tracks visible state updates")
    func titleTracking() {
        let controller = StatusMenuController(
            onTogglePet: {},
            onOpenSettings: {},
            onReload: {}
        )
        defer { controller.cleanup() }

        controller.installMenu()
        #expect(controller.visibleMenuTitle() == "Hide Pet")

        controller.setPetVisible(false)
        #expect(controller.visibleMenuTitle() == "Show Pet")

        controller.invokeToggle()
        #expect(controller.visibleMenuTitle() == "Hide Pet")
    }

    @Test("cleanup is idempotent")
    func cleanupIdempotent() {
        var openSettingsCalls = 0
        let controller = StatusMenuController(
            onTogglePet: {},
            onOpenSettings: { openSettingsCalls += 1 },
            onReload: {}
        )
        controller.installMenu()
        controller.setPetVisible(false)

        controller.cleanup()
        controller.cleanup()

        #expect(controller.visibleMenuTitle() == "Show Pet")
        controller.invokeOpenSettings()
        #expect(openSettingsCalls == 1)
    }
}
