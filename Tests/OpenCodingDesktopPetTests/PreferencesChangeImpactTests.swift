import Testing
@testable import OpenCodingDesktopPetCore

@Suite("PreferencesChangeImpact")
struct PreferencesChangeImpactTests {
    @Test("appearance changes do not require pet package reload")
    func appearanceChangesDoNotReloadPetPackage() {
        var next = OverlayPreferences.default
        next.alwaysOnTop = false
        next.showStatusBubble = false
        next.statusBubblePlacement = .left
        next.petContentWidth = 260
        next.taskPanelScale = 0.9

        let impact = PreferencesChangeImpact(old: .default, new: next)

        #expect(impact.requiresPetPackageReload == false)
        #expect(impact.requiresCodexAdapterRestart == false)
        #expect(impact.requiresShellStreamRestart == false)
    }

    @Test("pet and codex home changes require pet package reload")
    func petAndCodexHomeChangesReloadPetPackage() {
        var selectedPet = OverlayPreferences.default
        selectedPet.selectedPetID = "custom-pet"
        #expect(PreferencesChangeImpact(old: .default, new: selectedPet).requiresPetPackageReload == true)

        var codexHome = OverlayPreferences.default
        codexHome.codexHomePath = "/tmp/alternate-codex"
        let impact = PreferencesChangeImpact(old: .default, new: codexHome)

        #expect(impact.requiresPetPackageReload == true)
        #expect(impact.requiresCodexAdapterRestart == true)
    }

    @Test("polling and shell settings restart only their data streams")
    func streamChangesAreScoped() {
        var polling = OverlayPreferences.default
        polling.pollIntervalSeconds = 5
        #expect(PreferencesChangeImpact(old: .default, new: polling).requiresCodexAdapterRestart == true)
        #expect(PreferencesChangeImpact(old: .default, new: polling).requiresPetPackageReload == false)

        var shell = OverlayPreferences.default
        shell.enableShellIntegration = false
        #expect(PreferencesChangeImpact(old: .default, new: shell).requiresShellStreamRestart == true)
        #expect(PreferencesChangeImpact(old: .default, new: shell).requiresPetPackageReload == false)
    }
}
