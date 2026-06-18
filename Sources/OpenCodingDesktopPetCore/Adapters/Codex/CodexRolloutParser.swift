import Foundation

public struct CodexRolloutStatus: Equatable, Sendable {
    public var state: NormalizedPetState
    public var summary: String?

    public init(state: NormalizedPetState, summary: String? = nil) {
        self.state = state
        self.summary = summary
    }
}

public enum CodexRolloutParser {
    public static func parse(jsonl: String) -> CodexRolloutStatus {
        var state: NormalizedPetState = .idle
        var summary: String?

        for rawLine in jsonl.split(separator: "\n", omittingEmptySubsequences: true) {
            let line = String(rawLine)
            let normalized = line.lowercased()

            if isWaiting(normalized) {
                state = .waiting
                summary = extractMessage(from: line) ?? "Waiting for user input"
                continue
            }

            if isFailure(normalized) {
                state = .failed
                summary = extractMessage(from: line) ?? "Codex task failed"
                continue
            }

            if isReview(normalized) {
                state = maxState(.review, state)
                summary = extractMessage(from: line) ?? "Review activity detected"
                continue
            }

            if normalized.contains("\"type\":\"task_complete\"")
                || normalized.contains("\"event\":\"task_complete\"")
                || normalized.contains("task_complete")
            {
                state = .idle
                summary = extractMessage(from: line) ?? "Task complete"
                continue
            }

            if isRunningActivity(normalized) {
                state = maxState(.running, state)
                summary = extractMessage(from: line) ?? "Codex activity detected"
            }
        }

        return CodexRolloutStatus(state: state, summary: summary)
    }

    public static func parse(fileURL: URL, maxBytes: Int = 256_000) throws -> CodexRolloutStatus {
        let data = try tailData(fileURL: fileURL, maxBytes: maxBytes)
        let text = String(data: data, encoding: .utf8) ?? ""
        return parse(jsonl: text)
    }

    private static func maxState(_ lhs: NormalizedPetState, _ rhs: NormalizedPetState) -> NormalizedPetState {
        lhs.priority >= rhs.priority ? lhs : rhs
    }

    private static func isRunningActivity(_ line: String) -> Bool {
        line.contains("task_started")
            || line.contains("response_item")
            || line.contains("event_msg")
            || line.contains("tool-called")
            || line.contains("command.running")
            || line.contains("running")
    }

    private static func isWaiting(_ line: String) -> Bool {
        line.contains("waitingonapproval")
            || line.contains("waiting_on_approval")
            || line.contains("waitingonuserinput")
            || line.contains("waiting_on_user_input")
            || line.contains("request_user_input")
            || line.contains("waitingrequest")
            || line.contains("approval_request")
            || line.contains("permission")
            || line.contains("elicitation")
    }

    private static func isFailure(_ line: String) -> Bool {
        line.contains("failed")
            || line.contains("\"status\":\"failed\"")
            || line.contains("\"status\":\"errored\"")
            || line.contains("interrupted")
            || line.contains("\"error\"")
            || line.contains("tool_call_error")
    }

    private static func isReview(_ line: String) -> Bool {
        line.contains("ready for review")
            || line.contains("review")
            || line.contains("pull request")
            || line.contains("diff")
            || line.contains("plan")
    }

    private static func extractMessage(from line: String) -> String? {
        guard let data = line.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else {
            return nil
        }

        if let payload = object["payload"] as? [String: Any] {
            for key in ["message", "last_agent_message", "summary", "text"] {
                if let value = payload[key] as? String, !value.isEmpty {
                    return value
                }
            }
        }

        if let event = object["event"] as? String {
            return event
        }

        return nil
    }

    private static func tailData(fileURL: URL, maxBytes: Int) throws -> Data {
        let handle = try FileHandle(forReadingFrom: fileURL)
        defer { try? handle.close() }

        let size = try handle.seekToEnd()
        let offset = size > UInt64(maxBytes) ? size - UInt64(maxBytes) : 0
        try handle.seek(toOffset: offset)
        return handle.readDataToEndOfFile()
    }
}
