import Foundation

public enum PreferencesStoreError: Error {
    case decodeFailed
    case encodeFailed
}

public final class PreferencesStore {
    public static let storageKey = "openCodingDesktopPet.overlayPreferences"
    private let defaults: UserDefaults
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func save(_ preferences: OverlayPreferences) throws {
        do {
            let data = try encoder.encode(preferences)
            defaults.set(data, forKey: Self.storageKey)
        } catch {
            throw PreferencesStoreError.encodeFailed
        }
    }

    public func load() throws -> OverlayPreferences {
        guard let data = defaults.data(forKey: Self.storageKey) else {
            return .default
        }
        do {
            return try decoder.decode(OverlayPreferences.self, from: data)
        } catch {
            throw PreferencesStoreError.decodeFailed
        }
    }
}
