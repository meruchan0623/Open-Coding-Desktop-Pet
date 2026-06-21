import Foundation
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("InteractionEvent")
struct InteractionEventTests {
    @Test("running command maps to running pet action")
    func commandRunningMapsToRunning() {
        let engine = InteractionPolicyEngine()
        let event = InteractionEvent(
            id: "1",
            source: .terminal,
            activity: .testing,
            phase: .started,
            occurredAt: Date(timeIntervalSince1970: 1_000),
            projectPath: "/tmp/project",
            commandSummary: "swift test"
        )

        let action = engine.resolve(event: event)

        #expect(action.visualState == .running)
        #expect(action.semanticActivity == .testing)
    }

    @Test("finished command maps to success jump")
    func finishedCommandMapsToSuccess() {
        let action = InteractionPolicyEngine().resolve(
            event: InteractionEvent(
                id: "2",
                source: .terminal,
                activity: .testing,
                phase: .finished,
                occurredAt: Date(timeIntervalSince1970: 1_000),
                commandSummary: "swift test"
            )
        )

        #expect(action.visualState == .jumping)
        #expect(action.semanticActivity == .success)
        #expect(action.message == "completed: swift test")
    }

    @Test("remote risk maps to failed visual state")
    func remoteRiskMapsToFailedVisualState() {
        let action = InteractionPolicyEngine().resolve(
            event: InteractionEvent(
                id: "3",
                source: .terminal,
                activity: .remoteRisk,
                phase: .started,
                occurredAt: Date(timeIntervalSince1970: 1_000),
                commandSummary: "kubectl delete pod api"
            )
        )

        #expect(action.visualState == .failed)
        #expect(action.semanticActivity == .remoteRisk)
    }
}
