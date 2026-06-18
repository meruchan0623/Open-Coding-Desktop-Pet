import Foundation
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("PetRegistry", .serialized)
struct PetRegistryTests {
    @Test("registry lists only valid pet packages")
    func listsValidPackages() throws {
        let restoreEnv = preservePackageOverride()
        defer { restoreEnv() }

        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        try makePet(root.appendingPathComponent("valid", isDirectory: true), displayName: "Valid", id: "valid", hasSpritesheet: true)
        try makePet(root.appendingPathComponent("broken", isDirectory: true), displayName: "Broken", id: "broken", hasSpritesheet: false)

        let registry = PetRegistry(petsRoot: root)
        let pets = try registry.availablePets()

        #expect(pets.map { $0.id } == ["valid"])
        #expect(pets.first?.displayName == "Valid")
    }

    @Test("registry accepts manifest-only packages")
    func listsManifestOnlyPackages() throws {
        let restoreEnv = preservePackageOverride()
        defer { restoreEnv() }

        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let manifestRoot = root.appendingPathComponent("manifest", isDirectory: true)
        try makePet(manifestRoot, displayName: "Manifest", id: "manifest", hasSpritesheet: false)
        try makeAnimationManifest(manifestRoot, state: "idle")

        let registry = PetRegistry(petsRoot: root)
        let pets = try registry.availablePets()

        #expect(pets.map { $0.id } == ["manifest"])
    }

    @Test("load best package prefers selected pet id when valid")
    func loadBestAvailablePackagePrefersSelected() throws {
        let restoreEnv = preservePackageOverride()
        defer { restoreEnv() }

        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let alphaRoot = root.appendingPathComponent("alpha", isDirectory: true)
        let betaRoot = root.appendingPathComponent("beta", isDirectory: true)
        try makePet(alphaRoot, displayName: "Alpha", id: "alpha", hasSpritesheet: true)
        try makePet(betaRoot, displayName: "Beta", id: "beta", hasSpritesheet: true)

        let suiteName = "SelectedPetStoreTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        let selectedPetStore = SelectedPetStore(userDefaults: defaults)
        defer { defaults.removePersistentDomain(forName: suiteName) }
        selectedPetStore.save(selectedPetID: "beta")

        let package = PetPackageLoader(
            fileManager: .default,
            petsRoot: root,
            selectedPetStore: selectedPetStore
        ).loadBestAvailablePackage()

        #expect(package.id == "beta")
    }

    @Test("env override still takes precedence over selected store")
    func envOverrideWinsOverSelection() throws {
        let restoreEnv = preservePackageOverride()
        defer { restoreEnv() }

        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let overrideRoot = root.appendingPathComponent("override", isDirectory: true)
        let availableRoot = root.appendingPathComponent("pet", isDirectory: true)
        try makePet(overrideRoot, displayName: "Override", id: "override", hasSpritesheet: true)
        try makePet(availableRoot, displayName: "Available", id: "pet", hasSpritesheet: true)

        let suiteName = "SelectedPetStoreTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        let selectedPetStore = SelectedPetStore(userDefaults: defaults)
        defer { defaults.removePersistentDomain(forName: suiteName) }
        selectedPetStore.save(selectedPetID: "pet")
        setenv("OPEN_CODING_DESKTOP_PET_PACKAGE", overrideRoot.path, 1)

        let package = PetPackageLoader(
            fileManager: .default,
            petsRoot: root,
            selectedPetStore: selectedPetStore
        ).loadBestAvailablePackage()

        #expect(package.id == "override")
    }

    @Test("selected pet store clears selection explicitly")
    func selectedPetStoreClearsSelection() {
        let suiteName = "SelectedPetStoreTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        let selectedPetStore = SelectedPetStore(userDefaults: defaults)
        defer { defaults.removePersistentDomain(forName: suiteName) }

        selectedPetStore.save(selectedPetID: "pet")
        selectedPetStore.save(selectedPetID: nil)

        #expect(selectedPetStore.selectedPetID() == nil)
    }

    private func makePet(_ root: URL, displayName: String, id: String, hasSpritesheet: Bool) throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try """
        {"id":"\(id)","displayName":"\(displayName)","spritesheetPath":"spritesheet.png"}
        """.write(to: root.appendingPathComponent("pet.json"), atomically: true, encoding: .utf8)
        if hasSpritesheet {
            FileManager.default.createFile(
                atPath: root.appendingPathComponent("spritesheet.png").path,
                contents: Data()
            )
        }
    }

    private func makeAnimationManifest(_ root: URL, state: String) throws {
        let animationRoot = root.appendingPathComponent("animations/\(state)", isDirectory: true)
        try FileManager.default.createDirectory(at: animationRoot, withIntermediateDirectories: true)
        try """
        {
          "type": "frame-sequence",
          "directory": "frames",
          "fps": 12,
          "loopMode": "loop",
          "scaleMode": "fit"
        }
        """.write(to: animationRoot.appendingPathComponent("animation.json"), atomically: true, encoding: .utf8)
    }

    private func preservePackageOverride() -> () -> Void {
        let key = "OPEN_CODING_DESKTOP_PET_PACKAGE"
        let original = getenv(key).map { String(cString: $0) }
        unsetenv(key)
        return {
            if let original {
                setenv(key, original, 1)
            } else {
                unsetenv(key)
            }
        }
    }

    private func temporaryDirectory() throws -> URL {
        let url = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
