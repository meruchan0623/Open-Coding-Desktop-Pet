import Foundation
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("LanguageContextAdapter")
struct LanguageContextAdapterTests {
    @Test("detects package json as TypeScript project")
    func detectsTypeScriptProject() throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        FileManager.default.createFile(atPath: root.appendingPathComponent("package.json").path, contents: Data())

        let context = LanguageContextAdapter().detect(projectURL: root)

        #expect(context.primaryLanguage == .typescript)
        #expect(context.packageManager == "npm")
    }

    @Test("detects common backend project markers")
    func detectsBackendProjectMarkers() throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        FileManager.default.createFile(atPath: root.appendingPathComponent("go.mod").path, contents: Data())
        #expect(LanguageContextAdapter().detect(projectURL: root).primaryLanguage == .go)

        try FileManager.default.removeItem(at: root.appendingPathComponent("go.mod"))
        FileManager.default.createFile(atPath: root.appendingPathComponent("pyproject.toml").path, contents: Data())
        #expect(LanguageContextAdapter().detect(projectURL: root).primaryLanguage == .python)
    }

    @Test("detects package manager lock files")
    func detectsPackageManagers() throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        FileManager.default.createFile(atPath: root.appendingPathComponent("package.json").path, contents: Data())
        FileManager.default.createFile(atPath: root.appendingPathComponent("pnpm-lock.yaml").path, contents: Data())

        let context = LanguageContextAdapter().detect(projectURL: root)

        #expect(context.packageManager == "pnpm")
    }

    private func temporaryDirectory() throws -> URL {
        let url = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
