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
        #expect(preferences.lockAspectRatio == true)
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
            frame: CodableRect(x: 12, y: 34, width: 192, height: 208),
            alwaysOnTop: false,
            isClickThrough: true,
            lockAspectRatio: false
        )

        try store.save(savedPreferences)
        let loaded = try store.load()

        #expect(loaded == savedPreferences)
    }
}

private func makeStore() -> (PreferencesStore, UserDefaults, String) {
    let suiteName = "OverlayPreferencesTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    return (PreferencesStore(defaults: defaults), defaults, suiteName)
}
