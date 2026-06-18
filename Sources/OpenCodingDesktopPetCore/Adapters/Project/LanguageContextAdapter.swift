import Foundation

public enum CodingLanguage: String, Codable, Equatable, Sendable {
    case typescript
    case python
    case go
    case java
    case swift
    case unknown
}

public struct ProjectContext: Codable, Equatable, Sendable {
    public var primaryLanguage: CodingLanguage
    public var framework: String?
    public var packageManager: String?
    public var testRunner: String?
    public var buildTool: String?

    public init(
        primaryLanguage: CodingLanguage,
        framework: String? = nil,
        packageManager: String? = nil,
        testRunner: String? = nil,
        buildTool: String? = nil
    ) {
        self.primaryLanguage = primaryLanguage
        self.framework = framework
        self.packageManager = packageManager
        self.testRunner = testRunner
        self.buildTool = buildTool
    }
}

public struct LanguageContextAdapter {
    private let fileManager: FileManager

    public init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
    }

    public func detect(projectURL: URL) -> ProjectContext {
        if exists("package.json", in: projectURL) {
            return ProjectContext(
                primaryLanguage: .typescript,
                packageManager: packageManager(in: projectURL),
                testRunner: "vitest",
                buildTool: "npm"
            )
        }
        if exists("pyproject.toml", in: projectURL) {
            return ProjectContext(
                primaryLanguage: .python,
                packageManager: "pip",
                testRunner: "pytest"
            )
        }
        if exists("go.mod", in: projectURL) {
            return ProjectContext(
                primaryLanguage: .go,
                packageManager: "go",
                testRunner: "go test",
                buildTool: "go build"
            )
        }
        if exists("pom.xml", in: projectURL) {
            return ProjectContext(primaryLanguage: .java, buildTool: "maven")
        }
        if exists("build.gradle", in: projectURL) || exists("build.gradle.kts", in: projectURL) {
            return ProjectContext(primaryLanguage: .java, buildTool: "gradle")
        }
        if exists("Package.swift", in: projectURL) {
            return ProjectContext(
                primaryLanguage: .swift,
                packageManager: "swiftpm",
                testRunner: "swift test",
                buildTool: "swift build"
            )
        }
        return ProjectContext(primaryLanguage: .unknown)
    }

    private func packageManager(in root: URL) -> String {
        if exists("pnpm-lock.yaml", in: root) { return "pnpm" }
        if exists("yarn.lock", in: root) { return "yarn" }
        return "npm"
    }

    private func exists(_ name: String, in root: URL) -> Bool {
        fileManager.fileExists(atPath: root.appendingPathComponent(name).path)
    }
}
