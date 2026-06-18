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

        #expect(CodexRolloutParser.parse(jsonl: jsonl).state == .running)
    }

    @Test("approval wait maps to waiting")
    func waiting() {
        let jsonl = """
        {"type":"event_msg","payload":{"type":"task_started"}}
        {"type":"event_msg","payload":{"type":"waitingOnApproval","message":"need approval"}}
        """

        #expect(CodexRolloutParser.parse(jsonl: jsonl).state == .waiting)
    }

    @Test("error maps to failed")
    func failed() {
        let jsonl = """
        {"type":"event_msg","payload":{"type":"task_started"}}
        {"type":"event_msg","payload":{"type":"tool_call_error","message":"boom"}}
        """

        #expect(CodexRolloutParser.parse(jsonl: jsonl).state == .failed)
    }

    @Test("review text maps to review")
    func review() {
        let jsonl = """
        {"type":"event_msg","payload":{"type":"agent_message","message":"Ready for review"}}
        """

        #expect(CodexRolloutParser.parse(jsonl: jsonl).state == .review)
    }

    @Test("task complete maps to idle")
    func idle() {
        let jsonl = """
        {"type":"event_msg","payload":{"type":"task_started"}}
        {"type":"event_msg","payload":{"type":"task_complete","message":"done"}}
        """

        #expect(CodexRolloutParser.parse(jsonl: jsonl).state == .idle)
    }
}
