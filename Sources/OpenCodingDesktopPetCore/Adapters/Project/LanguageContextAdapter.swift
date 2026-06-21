import Foundation

public enum CodingLanguage: String, Codable, Equatable, Sendable {
    case javascript
    case typescript
    case python
    case go
    case java
    case swift
    case rust
    case ruby
    case php
    case kotlin
    case csharp
    case cpp
    case markdown
    case json
    case yaml
    case shell
    case unknown

    public func displayName(language: AppLanguage) -> String {
        switch self {
        case .javascript:
            return "JavaScript"
        case .typescript:
            return "TypeScript"
        case .python:
            return "Python"
        case .go:
            return "Go"
        case .java:
            return "Java"
        case .swift:
            return "Swift"
        case .rust:
            return "Rust"
        case .ruby:
            return "Ruby"
        case .php:
            return "PHP"
        case .kotlin:
            return "Kotlin"
        case .csharp:
            return "C#"
        case .cpp:
            return "C++"
        case .markdown:
            return language == .zhHans ? "Markdown 文档" : "Markdown"
        case .json:
            return "JSON"
        case .yaml:
            return "YAML"
        case .shell:
            return language == .zhHans ? "Shell 脚本" : "Shell"
        case .unknown:
            return language == .zhHans ? "代码" : "code"
        }
    }

    public var writingAssetStateName: String {
        switch self {
        case .javascript:
            return "writing-javascript"
        case .typescript:
            return "writing-typescript"
        case .python:
            return "writing-python"
        case .go:
            return "writing-go"
        case .java:
            return "writing-java"
        case .swift:
            return "writing-swift"
        case .rust:
            return "writing-rust"
        case .ruby:
            return "writing-ruby"
        case .php:
            return "writing-php"
        case .kotlin:
            return "writing-kotlin"
        case .csharp:
            return "writing-csharp"
        case .cpp:
            return "writing-cpp"
        case .markdown:
            return "writing-markdown"
        case .json:
            return "writing-json"
        case .yaml:
            return "writing-yaml"
        case .shell:
            return "writing-shell"
        case .unknown:
            return "writing-code"
        }
    }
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

    public func detect(fileURL: URL) -> CodingLanguage {
        let ext = fileURL.pathExtension.lowercased()
        let name = fileURL.lastPathComponent.lowercased()

        switch ext {
        case "js", "jsx", "mjs", "cjs":
            return .javascript
        case "ts", "tsx", "mts", "cts":
            return .typescript
        case "py", "pyw":
            return .python
        case "go":
            return .go
        case "java":
            return .java
        case "swift":
            return .swift
        case "rs":
            return .rust
        case "rb":
            return .ruby
        case "php":
            return .php
        case "kt", "kts":
            return .kotlin
        case "cs":
            return .csharp
        case "c", "cc", "cpp", "cxx", "h", "hpp", "hh":
            return .cpp
        case "md", "mdx":
            return .markdown
        case "json", "jsonl":
            return .json
        case "yml", "yaml":
            return .yaml
        case "sh", "bash", "zsh", "fish":
            return .shell
        default:
            if ["dockerfile", "makefile", "justfile"].contains(name) {
                return .shell
            }
            return .unknown
        }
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
