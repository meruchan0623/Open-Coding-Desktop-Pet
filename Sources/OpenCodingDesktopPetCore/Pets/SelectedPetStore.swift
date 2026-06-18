import Foundation

public final class SelectedPetStore {
    public static let storageKey = "OpenCodingDesktopPet.selectedPetID"
    private let userDefaults: UserDefaults

    public init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
    }

    public func selectedPetID() -> String? {
        userDefaults.string(forKey: Self.storageKey)
    }

    public func save(selectedPetID: String?) {
        guard let selectedPetID else {
            removeSelection()
            return
        }

        userDefaults.set(selectedPetID, forKey: Self.storageKey)
    }

    public func removeSelection() {
        userDefaults.removeObject(forKey: Self.storageKey)
    }
}
