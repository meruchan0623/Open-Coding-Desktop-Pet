import Foundation

public struct CodexRolloutStatus: Equatable, Sendable {
    public var state: NormalizedPetState
    public var summary: String?
    public var matchedEvent: String?

    public init(state: NormalizedPetState, summary: String? = nil, matchedEvent: String? = nil) {
        self.state = state
        self.summary = summary
        self.matchedEvent = matchedEvent
    }
}

public enum CodexRolloutParser {
    public static func parse(jsonl: String) -> CodexRolloutStatus {
        var state: NormalizedPetState = .idle
        var summary: String?
        var matchedEvent: String?
        var didReachTaskComplete = false

        for rawLine in jsonl.split(separator: "\n", omittingEmptySubsequences: true) {
            if didReachTaskComplete {
                continue
            }

            let line = String(rawLine)
            let normalized = line.lowercased()
            let eventType = extractEventType(from: line)

            if isTaskComplete(normalized, eventType: eventType) {
                state = .idle
                summary = extractMessage(from: line) ?? "Task complete"
                matchedEvent = eventType ?? "task_complete"
                didReachTaskComplete = true
                continue
            }

            if isWaiting(normalized) {
                state = .waiting
                summary = extractMessage(from: line) ?? "Waiting for user input"
                matchedEvent = eventType ?? "waiting"
                continue
            }

            if isFailure(normalized) {
                state = .failed
                summary = extractMessage(from: line) ?? "Codex task failed"
                matchedEvent = eventType ?? "failed"
                continue
            }

            if isReview(normalized) {
                state = maxState(.review, state)
                summary = extractMessage(from: line) ?? "Review activity detected"
                matchedEvent = eventType ?? "review"
                continue
            }

            if isRunningActivity(normalized) {
                state = maxState(.running, state)
                summary = extractMessage(from: line) ?? "Codex activity detected"
                matchedEvent = eventType ?? "running"
            }
        }

        return CodexRolloutStatus(state: state, summary: summary, matchedEvent: matchedEvent)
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

    private static func isTaskComplete(_ line: String, eventType: String?) -> Bool {
        if line.contains("\"type\":\"task_complete\"")
            || line.contains("\"event\":\"task_complete\"")
            || line.contains("task_complete") {
            return true
        }

        if let eventType, eventType == "task_complete" {
            return true
        }

        return false
    }

    private static func extractEventType(from line: String) -> String? {
        guard let data = line.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else {
            return nil
        }

        if let payload = object["payload"] as? [String: Any],
           let type = payload["type"] as? String,
           !type.isEmpty {
            return type
        }

        if let type = object["type"] as? String, !type.isEmpty {
            return type
        }

        if let event = object["event"] as? String, !event.isEmpty {
            return event
        }

        return nil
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
