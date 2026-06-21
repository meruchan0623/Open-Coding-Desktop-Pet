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

    @Test("request_user_input marks the conversation as needing a user reply")
    func requestUserInputMarksNeedsReply() {
        let jsonl = """
        {"type":"event_msg","payload":{"type":"request_user_input","message":"请选择下一步修复策略"}}
        """

        let status = CodexRolloutParser.parse(jsonl: jsonl)

        #expect(status.state == .waiting)
        #expect(status.matchedEvent == "request_user_input")
        #expect(status.responseRequirement == .needsReply)
        #expect(status.summary == "请选择下一步修复策略")
    }

    @Test("approval wait marks the conversation as needing approval")
    func approvalWaitMarksNeedsApproval() {
        let jsonl = """
        {"type":"event_msg","payload":{"type":"waiting_on_approval","message":"需要执行命令权限"}}
        """

        let status = CodexRolloutParser.parse(jsonl: jsonl)

        #expect(status.state == .waiting)
        #expect(status.responseRequirement == .needsApproval)
        #expect(status.summary == "需要执行命令权限")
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
        #expect(status.state == .jumping)
        #expect(status.matchedEvent == "task_complete")
    }

    @Test("task complete after running returns jumping")
    func taskCompleteAfterRunning() {
        let jsonl = """
        {"type":"event_msg","payload":{"type":"task_started"}}
        {"type":"event_msg","payload":{"type":"task_complete","message":"done"}}
        """

        let status = CodexRolloutParser.parse(jsonl: jsonl)
        #expect(status.state == .jumping)
        #expect(status.matchedEvent == "task_complete")
    }

    @Test("task complete remains jumping when later events are appended")
    func taskCompleteRemainsIdleAfterTrailingEvents() {
        let jsonl = """
        {"type":"event_msg","payload":{"type":"task_started"}}
        {"type":"event_msg","payload":{"type":"task_complete","message":"done"}}
        {"type":"response_item","payload":{"message":"late transcript write"}}
        {"type":"event_msg","payload":{"type":"agent_message","message":"late event"}}
        """

        let status = CodexRolloutParser.parse(jsonl: jsonl)
        #expect(status.state == .jumping)
        #expect(status.matchedEvent == "task_complete")
        #expect(status.summary == "done")
    }

    @Test("tool output keywords do not masquerade as Codex events")
    func toolOutputKeywordsDoNotMasqueradeAsEvents() {
        let jsonl = """
        {"type":"event_msg","payload":{"type":"task_started","message":"started"}}
        {"type":"response_item","payload":{"type":"function_call_output","output":"✔ Test \\"task complete maps to idle\\" passed\\nCODE_REVIEW_COMPLETE\\n0 failures"}}
        {"type":"event_msg","payload":{"type":"agent_message","message":"继续修复状态解析"}}
        """

        let status = CodexRolloutParser.parse(jsonl: jsonl)

        #expect(status.state == .running)
        #expect(status.matchedEvent == "agent_message")
        #expect(status.summary == "继续修复状态解析")
    }

    @Test("exec_command output with zero exit code clears active command")
    func execCommandOutputZeroClearsActiveCommand() {
        let jsonl = """
        {"type":"response_item","payload":{"type":"function_call","name":"exec_command","arguments":"{\\"cmd\\":\\"swift test\\"}"}}
        {"type":"response_item","payload":{"type":"function_call_output","output":"done","exit_code":0}}
        """

        let status = CodexRolloutParser.parse(jsonl: jsonl)

        #expect(status.state == .jumping)
        #expect(status.matchedEvent == "function_call_output")
        #expect(status.activeTool == nil)
        #expect(status.activeCommand == nil)
        #expect(status.summary == "Command completed")
    }

    @Test("exec_command output with nonzero exit code marks failure")
    func execCommandOutputNonzeroMarksFailure() {
        let jsonl = """
        {"type":"response_item","payload":{"type":"function_call","name":"exec_command","arguments":"{\\"cmd\\":\\"swift test\\"}"}}
        {"type":"response_item","payload":{"type":"function_call_output","output":"failed","exit_code":1}}
        """

        let status = CodexRolloutParser.parse(jsonl: jsonl)

        #expect(status.state == .failed)
        #expect(status.matchedEvent == "function_call_output")
        #expect(status.activeTool == nil)
        #expect(status.activeCommand == nil)
        #expect(status.summary == "Command failed")
    }

    @Test("agent message after completed command does not revive stale command")
    func agentMessageAfterCompletedCommandDoesNotReviveStaleCommand() {
        let jsonl = """
        {"type":"response_item","payload":{"type":"function_call","name":"exec_command","arguments":"{\\"cmd\\":\\"swift test\\"}"}}
        {"type":"response_item","payload":{"type":"function_call_output","output":"done","exit_code":0}}
        {"type":"event_msg","payload":{"type":"agent_message","message":"继续修复状态解析"}}
        """

        let status = CodexRolloutParser.parse(jsonl: jsonl)

        #expect(status.state == .jumping)
        #expect(status.matchedEvent == "agent_message")
        #expect(status.activeTool == nil)
        #expect(status.activeCommand == nil)
        #expect(status.summary == "继续修复状态解析")
    }

    @Test("review wording does not override an active command")
    func reviewWordingDoesNotOverrideActiveCommand() {
        let jsonl = """
        {"type":"response_item","payload":{"type":"function_call","name":"exec_command","arguments":"{\\"cmd\\":\\"swift test\\"}"}}
        {"type":"event_msg","payload":{"type":"agent_message","message":"检查 review/diff 分类，但命令还在运行"}}
        """

        let status = CodexRolloutParser.parse(jsonl: jsonl)

        #expect(status.state == .running)
        #expect(status.activeTool == "exec_command")
        #expect(status.activeCommand == "swift test")
    }

    @Test("running tool call extracts active tool and command")
    func runningToolCallExtractsDetails() {
        let jsonl = """
        {"type":"event_msg","payload":{"type":"task_started","message":"started"}}
        {"type":"response_item","payload":{"type":"function_call","name":"exec_command","arguments":"{\\"cmd\\":\\"swift test\\"}"}}
        """

        let status = CodexRolloutParser.parse(jsonl: jsonl)

        #expect(status.state == .running)
        #expect(status.matchedEvent == "function_call")
        #expect(status.activeTool == "exec_command")
        #expect(status.activeCommand == "swift test")
        #expect(status.lastToolCallSummary == "exec_command: swift test")
        #expect(status.summary == "swift test")
    }

    @Test("new tool call after failure marks task running again")
    func newToolCallAfterFailureRecoversRunningState() {
        let jsonl = """
        {"type":"response_item","payload":{"type":"function_call","name":"exec_command","arguments":"{\\"cmd\\":\\"swift test --filter FailingTests\\"}"}}
        {"type":"event_msg","payload":{"type":"tool_call_error","message":"Expectation failed: current behavior is broken"}}
        {"type":"response_item","payload":{"type":"function_call","name":"exec_command","arguments":"{\\"cmd\\":\\"swift test\\"}"}}
        """

        let status = CodexRolloutParser.parse(jsonl: jsonl)

        #expect(status.state == .running)
        #expect(status.activeCommand == "swift test")
        #expect(status.matchedEvent == "function_call")
    }

    @Test("agent plaintext and tool call are both preserved")
    func preservesPlaintextAndToolCallTogether() {
        let jsonl = """
        {"type":"event_msg","payload":{"type":"agent_message","message":"我正在检查设置界面的导入入口"}}
        {"type":"response_item","payload":{"type":"function_call","name":"exec_command","arguments":"{\\"cmd\\":\\"swift test --filter SettingsWindowModelTests\\"}"}}
        """

        let status = CodexRolloutParser.parse(jsonl: jsonl)

        #expect(status.state == .running)
        #expect(status.lastPlaintextOutput == "我正在检查设置界面的导入入口")
        #expect(status.lastToolCallSummary == "exec_command: swift test --filter SettingsWindowModelTests")
        #expect(status.activeCommand == "swift test --filter SettingsWindowModelTests")
    }

    @Test("response item content array is preserved as plaintext output")
    func responseItemContentArrayIsPreservedAsPlaintextOutput() {
        let jsonl = """
        {"type":"event_msg","payload":{"type":"task_started","message":"started"}}
        {"type":"response_item","payload":{"type":"message","content":[{"type":"output_text","text":"我会先收紧卡片布局。"},{"type":"output_text","text":"然后继续验证真实界面。"}]}}
        """

        let status = CodexRolloutParser.parse(jsonl: jsonl)

        #expect(status.state == .running)
        #expect(status.lastPlaintextOutput == "我会先收紧卡片布局。 然后继续验证真实界面。")
        #expect(status.summary == "我会先收紧卡片布局。 然后继续验证真实界面。")
    }

    @Test("tool call arguments extract active file language")
    func toolCallExtractsActiveFileLanguage() {
        let jsonl = """
        {"type":"response_item","payload":{"type":"function_call","name":"apply_patch","arguments":"{\\"file\\":\\"Sources/AppController.swift\\",\\"patch\\":\\"... some patch ...\\"}"}}
        """

        let status = CodexRolloutParser.parse(jsonl: jsonl)

        #expect(status.state == .running)
        #expect(status.activeTool == "apply_patch")
        #expect(status.activeFile == "Sources/AppController.swift")
        #expect(status.activeLanguage == "swift")
    }

    @Test("agent messages extract active file language")
    func messageExtractsActiveFileLanguage() {
        let jsonl = """
        {"type":"event_msg","payload":{"type":"agent_message","message":"Editing Tests/OpenCodingDesktopPetTests/PetStatusPresentationTests.swift now"}}
        """

        let status = CodexRolloutParser.parse(jsonl: jsonl)

        #expect(status.activeFile == "Tests/OpenCodingDesktopPetTests/PetStatusPresentationTests.swift")
        #expect(status.activeLanguage == "swift")
    }

    @Test("long agent messages do not trigger expensive path matching")
    func longMessagePathExtractionIsBounded() {
        let longText = String(repeating: "status update with many words ", count: 500)
        let jsonl = """
        {"type":"event_msg","payload":{"type":"agent_message","message":"\(longText) Editing Sources/OpenCodingDesktopPetCore/App/AppController.swift"}}
        """

        let status = CodexRolloutParser.parse(jsonl: jsonl)

        #expect(status.activeFile == "Sources/OpenCodingDesktopPetCore/App/AppController.swift")
        #expect(status.activeLanguage == "swift")
    }

    @Test("waiting on user input uses localized status intent")
    func waitingUserInputDetails() {
        let jsonl = """
        {"type":"event_msg","payload":{"type":"request_user_input","message":"选择配置修复策略"}}
        """

        let status = CodexRolloutParser.parse(jsonl: jsonl)

        #expect(status.state == .waiting)
        #expect(status.matchedEvent == "request_user_input")
        #expect(status.summary == "选择配置修复策略")
    }
}
