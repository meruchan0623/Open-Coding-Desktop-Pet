import Foundation
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("CodexRolloutParser")
struct CodexRolloutParserTests {
    @Test("task started maps to running")
    func running() {
        let jsonl = """
        {"type":"event_msg","payload":{"type":"task_started","message":"started"}}
        {"type":"response_item","payload":{"message":"working"}}
        """

        let status = CodexRolloutParser.parse(jsonl: jsonl)
        #expect(status.state == .running)
        #expect(status.matchedEvent == "response_item")
    }

    @Test("approval wait maps to waiting")
    func waiting() {
        let jsonl = """
        {"type":"event_msg","payload":{"type":"task_started"}}
        {"type":"event_msg","payload":{"type":"waitingOnApproval","message":"need approval"}}
        """

        let status = CodexRolloutParser.parse(jsonl: jsonl)
        #expect(status.state == .waiting)
        #expect(status.matchedEvent == "waitingOnApproval")
    }

    @Test("error maps to failed")
    func failed() {
        let jsonl = """
        {"type":"event_msg","payload":{"type":"task_started"}}
        {"type":"event_msg","payload":{"type":"tool_call_error","message":"boom"}}
        """

        let status = CodexRolloutParser.parse(jsonl: jsonl)
        #expect(status.state == .failed)
        #expect(status.matchedEvent == "tool_call_error")
    }

    @Test("review text maps to review")
    func review() {
        let jsonl = """
        {"type":"event_msg","payload":{"type":"agent_message","message":"Ready for review"}}
        """

        let status = CodexRolloutParser.parse(jsonl: jsonl)
        #expect(status.state == .review)
        #expect(status.matchedEvent == "agent_message")
    }

    @Test("task complete maps to idle")
    func idle() {
        let jsonl = """
        {"type":"event_msg","payload":{"type":"task_started"}}
        {"type":"event_msg","payload":{"type":"task_complete","message":"done"}}
        """

        let status = CodexRolloutParser.parse(jsonl: jsonl)
        #expect(status.state == .idle)
        #expect(status.matchedEvent == "task_complete")
    }

    @Test("task complete after running returns idle")
    func taskCompleteAfterRunning() {
        let jsonl = """
        {"type":"event_msg","payload":{"type":"task_started"}}
        {"type":"event_msg","payload":{"type":"task_complete","message":"done"}}
        """

        let status = CodexRolloutParser.parse(jsonl: jsonl)
        #expect(status.state == .idle)
        #expect(status.matchedEvent == "task_complete")
    }

    @Test("task complete remains idle when later events are appended")
    func taskCompleteRemainsIdleAfterTrailingEvents() {
        let jsonl = """
        {"type":"event_msg","payload":{"type":"task_started"}}
        {"type":"event_msg","payload":{"type":"task_complete","message":"done"}}
        {"type":"response_item","payload":{"message":"late transcript write"}}
        {"type":"event_msg","payload":{"type":"agent_message","message":"late event"}}
        """

        let status = CodexRolloutParser.parse(jsonl: jsonl)
        #expect(status.state == .idle)
        #expect(status.matchedEvent == "task_complete")
        #expect(status.summary == "done")
    }
}
