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
}
