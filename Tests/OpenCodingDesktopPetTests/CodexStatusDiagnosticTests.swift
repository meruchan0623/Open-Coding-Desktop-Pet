import Foundation
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("CodexStatusDiagnostic")
struct CodexStatusDiagnosticTests {
    @Test("database missing is unavailable idle, not failed")
    func databaseMissingDiagnostic() {
        let diagnostic = CodexStatusDiagnostic(
            codexHome: URL(fileURLWithPath: "/tmp/missing", isDirectory: true),
            databasePath: nil,
            activeThreadID: nil,
            activeThreadTitle: nil,
            rolloutPath: nil,
            matchedEvent: nil,
            state: .idle,
            status: .unavailable,
            message: "Codex state database not found"
        )

        #expect(diagnostic.state == .idle)
        #expect(diagnostic.status == .unavailable)
    }

    @MainActor
    @Test("adapter emits unavailable snapshot and diagnostic when database is missing")
    func adapterEmitsUnavailableWhenDatabaseMissing() async throws {
        let codexHome = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: codexHome) }

        let adapter = CodexStatusAdapter(codexHome: codexHome, pollInterval: 0.01)
        var snapshots = adapter.snapshots.makeAsyncIterator()
        var diagnostics = adapter.diagnostics.makeAsyncIterator()

        try await adapter.start()

        let snapshot = try #require(await snapshots.next())
        let diagnostic = try #require(await diagnostics.next())

        await adapter.stop()

        #expect(snapshot.id == "codex-unavailable")
        #expect(snapshot.state == .idle)
        #expect(snapshot.summary == "Codex state database not found")
        #expect(diagnostic.status == .unavailable)
        #expect(diagnostic.state == .idle)
        #expect(diagnostic.message == "Codex state database not found")
    }

    private func temporaryDirectory() throws -> URL {
        let url = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
