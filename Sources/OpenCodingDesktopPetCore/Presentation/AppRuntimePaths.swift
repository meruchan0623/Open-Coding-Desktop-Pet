import Foundation

public struct AppRuntimePaths: Equatable, Sendable {
    public var repositoryRoot: String?
    public var bundledResourceRoot: String?

    public init(
        repositoryRoot: String? = AppRuntimePaths.resolveRepositoryRoot(),
        bundledResourceRoot: String? = Bundle.main.resourceURL?.path
    ) {
        self.repositoryRoot = repositoryRoot
        self.bundledResourceRoot = bundledResourceRoot
    }

    public static func resolveRepositoryRoot(
        fileManager: FileManager = .default,
        bundleURL: URL = Bundle.main.bundleURL,
        homeDirectory: URL = URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true)
    ) -> String? {
        if let override = ProcessInfo.processInfo.environment["OPEN_CODING_DESKTOP_PET_REPOSITORY_ROOT"],
           isRepositoryRoot(URL(fileURLWithPath: override, isDirectory: true), fileManager: fileManager) {
            return URL(fileURLWithPath: override, isDirectory: true).standardizedFileURL.path
        }

        for candidate in bundleDerivedCandidates(bundleURL: bundleURL) + commonDeveloperCandidates(homeDirectory: homeDirectory) {
            if isRepositoryRoot(candidate, fileManager: fileManager) {
                return candidate.standardizedFileURL.path
            }
        }

        return nil
    }

    public static func promptTemplateURL(
        repositoryRoot: String?,
        bundledResourceRoot: String?,
        fileManager: FileManager = .default
    ) -> URL? {
        let relativePath = "skills/pet-asset-factory/templates/prompts.md"
        if let repositoryRoot {
            let url = URL(fileURLWithPath: repositoryRoot, isDirectory: true)
                .appendingPathComponent(relativePath)
            if fileManager.fileExists(atPath: url.path) {
                return url
            }
        }

        if let bundledResourceRoot {
            let url = URL(fileURLWithPath: bundledResourceRoot, isDirectory: true)
                .appendingPathComponent(relativePath)
            if fileManager.fileExists(atPath: url.path) {
                return url
            }
        }

        return nil
    }

    private static func bundleDerivedCandidates(bundleURL: URL) -> [URL] {
        let buildDirectory = bundleURL.deletingLastPathComponent()
        return [
            buildDirectory.deletingLastPathComponent(),
            buildDirectory,
            bundleURL.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        ]
    }

    private static func commonDeveloperCandidates(homeDirectory: URL) -> [URL] {
        [
            homeDirectory.appendingPathComponent("Develop/Open-Coding-Desktop-Pet", isDirectory: true),
            homeDirectory.appendingPathComponent("Developer/Open-Coding-Desktop-Pet", isDirectory: true),
            homeDirectory.appendingPathComponent("Code/Open-Coding-Desktop-Pet", isDirectory: true)
        ]
    }

    private static func isRepositoryRoot(_ url: URL, fileManager: FileManager) -> Bool {
        fileManager.fileExists(atPath: url.appendingPathComponent("Package.swift").path)
            && fileManager.fileExists(atPath: url.appendingPathComponent("Sources/PetCtl/main.swift").path)
            && fileManager.fileExists(atPath: url.appendingPathComponent("skills/pet-asset-factory/templates/prompts.md").path)
    }
}
