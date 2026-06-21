import Foundation
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("FailureMemory")
struct FailureMemoryTests {
    @Test("tracks repeated command failures")
    func repeatedFailures() {
        var memory = FailureMemory()
        let first = event(command: "swift test", phase: .failed, time: 1_000)
        let second = event(command: "swift   test", phase: .failed, time: 1_010)

        #expect(memory.record(event: first, exitCode: 1) == .none)
        let outcome = memory.record(event: second, exitCode: 1)

        guard case .repeatedFailure(let entry) = outcome else {
            Issue.record("Expected repeated failure")
            return
        }
        #expect(entry.repeatedCount == 2)
        #expect(entry.commandSummary == "swift   test")
    }

    @Test("success after failure reports recovery")
    func recoveryAfterFailure() {
        var memory = FailureMemory()
        _ = memory.record(event: event(command: "pnpm test", phase: .failed, time: 1_000), exitCode: 1)
        _ = memory.record(event: event(command: "pnpm test", phase: .failed, time: 1_010), exitCode: 1)

        let outcome = memory.record(event: event(command: "pnpm test", phase: .finished, time: 1_020), exitCode: 0)

        guard case .recovered(let entry) = outcome else {
            Issue.record("Expected recovery")
            return
        }
        #expect(entry.repeatedCount == 2)
    }

    @Test("policy turns repeated failure into blocked action")
    func policyMapsRepeatedFailure() {
        let entry = FailureMemoryEntry(
            fingerprint: "swift test",
            commandSummary: "swift test",
            repeatedCount: 3,
            lastExitCode: 1,
            lastSeenAt: Date(timeIntervalSince1970: 1_000)
        )
        let action = InteractionPolicyEngine().resolve(
            event: event(command: "swift test", phase: .failed, time: 1_000),
            memoryOutcome: .repeatedFailure(entry)
        )

        #expect(action.visualState == .failed)
        #expect(action.semanticActivity == .blocked)
        #expect(action.message == "failed 3x: swift test")
    }

    private func event(command: String, phase: InteractionPhase, time: TimeInterval) -> InteractionEvent {
        InteractionEvent(
            id: "\(command)-\(phase.rawValue)-\(time)",
            source: .terminal,
            activity: .testing,
            phase: phase,
            occurredAt: Date(timeIntervalSince1970: time),
            commandSummary: command,
            exitCode: phase == .finished ? 0 : 1
        )
    }
}
