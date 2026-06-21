import Foundation

public struct PreferencesChangeImpact: Equatable, Sendable {
    public var requiresPetPackageReload: Bool
    public var requiresCodexAdapterRestart: Bool
    public var requiresShellStreamRestart: Bool
    public var requiresMenuRefresh: Bool

    public init(old: OverlayPreferences, new: OverlayPreferences) {
        let codexHomeChanged = Self.normalizedPath(old.codexHomePath) != Self.normalizedPath(new.codexHomePath)
        let pollIntervalChanged = old.pollIntervalSeconds != new.pollIntervalSeconds

        self.requiresPetPackageReload = old.selectedPetID != new.selectedPetID || codexHomeChanged
        self.requiresCodexAdapterRestart = codexHomeChanged || pollIntervalChanged
        self.requiresShellStreamRestart = old.enableShellIntegration != new.enableShellIntegration || pollIntervalChanged
        self.requiresMenuRefresh = old.language != new.language
    }

    private static func normalizedPath(_ path: String?) -> String? {
        guard let path, !path.isEmpty else { return nil }
        return URL(fileURLWithPath: path, isDirectory: true).standardizedFileURL.path
    }
}
