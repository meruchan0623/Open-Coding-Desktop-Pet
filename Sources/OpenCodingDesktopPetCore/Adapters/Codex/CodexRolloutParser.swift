import Foundation

public struct CodexRolloutStatus: Equatable, Sendable {
    public var state: NormalizedPetState
    public var summary: String?
    public var matchedEvent: String?
    public var activeTool: String?
    public var activeCommand: String?
    public var activeFile: String?
    public var activeLanguage: String?
    public var lastPlaintextOutput: String?
    public var lastToolCallSummary: String?
    public var responseRequirement: UserResponseRequirement

    public init(
        state: NormalizedPetState,
        summary: String? = nil,
        matchedEvent: String? = nil,
        activeTool: String? = nil,
        activeCommand: String? = nil,
        activeFile: String? = nil,
        activeLanguage: String? = nil,
        lastPlaintextOutput: String? = nil,
        lastToolCallSummary: String? = nil,
        responseRequirement: UserResponseRequirement = .none
    ) {
        self.state = state
        self.summary = summary
        self.matchedEvent = matchedEvent
        self.activeTool = activeTool
        self.activeCommand = activeCommand
        self.activeFile = activeFile
        self.activeLanguage = activeLanguage
        self.lastPlaintextOutput = lastPlaintextOutput
        self.lastToolCallSummary = lastToolCallSummary
        self.responseRequirement = responseRequirement
    }
}

public enum CodexRolloutParser {
    public static func parse(jsonl: String) -> CodexRolloutStatus {
        var state: NormalizedPetState = .idle
        var summary: String?
        var matchedEvent: String?
        var activeTool: String?
        var activeCommand: String?
        var activeFile: String?
        var activeLanguage: String?
        var lastPlaintextOutput: String?
        var lastToolCallSummary: String?
        var responseRequirement: UserResponseRequirement = .none
        var didReachTaskComplete = false

        for rawLine in jsonl.split(separator: "\n", omittingEmptySubsequences: true) {
            if didReachTaskComplete {
                continue
            }

            let line = String(rawLine)
            let eventType = extractEventType(from: line)
            let message = extractMessage(from: line)
            let normalized = semanticSearchText(eventType: eventType, message: message)
            let lineFile = extractFilePath(from: message ?? "")
            if let message,
               !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
               isPlaintextAgentOutput(eventType: eventType, line: line) {
                lastPlaintextOutput = message
                state = state == .jumping ? .jumping : maxState(.running, state)
                summary = message
                matchedEvent = eventType ?? "agent_message"
                responseRequirement = .none
            }
            if activeFile == nil, let lineFile {
                activeFile = lineFile
                activeLanguage = languageRawValue(for: lineFile)
            }

            if let toolCall = extractToolCall(from: line) {
                state = .running
                summary = toolCall.command ?? toolCall.tool
                matchedEvent = eventType ?? "function_call"
                activeTool = toolCall.tool
                activeCommand = toolCall.command
                lastToolCallSummary = toolCallSummary(tool: toolCall.tool, command: toolCall.command)
                if let filePath = toolCall.filePath ?? extractFilePath(from: toolCall.command ?? "") {
                    activeFile = filePath
                    activeLanguage = languageRawValue(for: filePath)
                }
                responseRequirement = .none
                continue
            }

            if let toolOutput = extractToolOutput(from: line),
               let code = parseExitCode(from: toolOutput, line: line) {
                matchedEvent = eventType ?? "function_call_output"
                if code == 0 {
                    state = .jumping
                    summary = "Command completed"
                } else {
                    state = .failed
                    summary = "Command failed"
                }
                activeTool = nil
                activeCommand = nil
                responseRequirement = .none
                continue
            }

            if isTaskComplete(normalized, eventType: eventType) {
                state = .jumping
                summary = message ?? "Task complete"
                matchedEvent = eventType ?? "task_complete"
                activeTool = nil
                activeCommand = nil
                responseRequirement = .none
                didReachTaskComplete = true
                continue
            }

            if let requirement = waitingRequirement(from: normalized) {
                state = .waiting
                summary = message ?? "Waiting for user input"
                matchedEvent = eventType ?? "waiting"
                responseRequirement = requirement
                continue
            }

            if isFailure(normalized) {
                state = .failed
                summary = message ?? "Codex task failed"
                matchedEvent = eventType ?? "failed"
                responseRequirement = .none
                continue
            }

            if activeTool == nil, activeCommand == nil, isReview(normalized) {
                state = maxState(.review, state)
                summary = message ?? "Review activity detected"
                matchedEvent = eventType ?? "review"
                responseRequirement = .none
                continue
            }

            if isRunningActivity(normalized) {
                if state != .jumping {
                    state = maxState(.running, state)
                }
                summary = message ?? "Codex activity detected"
                matchedEvent = eventType ?? "running"
                responseRequirement = .none
            }
        }

        return CodexRolloutStatus(
            state: state,
            summary: summary,
            matchedEvent: matchedEvent,
            activeTool: activeTool,
            activeCommand: activeCommand,
            activeFile: activeFile,
            activeLanguage: activeLanguage,
            lastPlaintextOutput: lastPlaintextOutput,
            lastToolCallSummary: lastToolCallSummary,
            responseRequirement: responseRequirement
        )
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
            || line.contains("agent_message")
            || line.contains("event_msg")
            || line.contains("tool-called")
            || line.contains("command.running")
            || line.contains("running")
    }

    private static func waitingRequirement(from line: String) -> UserResponseRequirement? {
        if line.contains("request_user_input")
            || line.contains("waitingonuserinput")
            || line.contains("waiting_on_user_input")
            || line.contains("waitingrequest")
            || line.contains("elicitation") {
            return .needsReply
        }

        if line.contains("waitingonapproval")
            || line.contains("waiting_on_approval")
            || line.contains("approval_request")
            || line.contains("permission") {
            return .needsApproval
        }

        return nil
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
        if let eventType = eventType?.lowercased(),
           eventType == "task_complete" || eventType == "taskcomplete" {
            return true
        }

        return false
    }

    private static func semanticSearchText(eventType: String?, message: String?) -> String {
        [eventType, message]
            .compactMap { $0?.lowercased() }
            .joined(separator: " ")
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
            if let content = plaintextContent(from: payload) {
                return content
            }
        }

        if let content = plaintextContent(from: object) {
            return content
        }

        if let event = object["event"] as? String {
            return event
        }

        return nil
    }

    private static func isPlaintextAgentOutput(eventType: String?, line: String) -> Bool {
        let lowerEvent = eventType?.lowercased() ?? ""
        if lowerEvent == "agent_message" || lowerEvent == "message" {
            return true
        }
        guard let data = line.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else {
            return false
        }
        let payload = object["payload"] as? [String: Any] ?? object
        let payloadType = (payload["type"] as? String)?.lowercased()
        if payloadType == "function_call" || payloadType == "function_call_output" {
            return false
        }
        return lowerEvent == "response_item" && extractMessage(from: line) != nil
    }

    private static func plaintextContent(from object: [String: Any]) -> String? {
        if let outputText = object["output_text"] as? String, !outputText.isEmpty {
            return outputText
        }
        if let content = object["content"] as? String, !content.isEmpty {
            return content
        }
        if let content = object["content"] as? [[String: Any]] {
            let text = content.compactMap { item -> String? in
                let type = (item["type"] as? String)?.lowercased()
                guard type == nil
                    || type == "output_text"
                    || type == "text"
                    || type == "message"
                else {
                    return nil
                }
                return (item["text"] as? String)
                    ?? (item["output_text"] as? String)
                    ?? (item["message"] as? String)
            }
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
            return text.isEmpty ? nil : text
        }
        return nil
    }

    private static func toolCallSummary(tool: String, command: String?) -> String {
        guard let command,
              !command.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else {
            return tool
        }
        return "\(tool): \(command)"
    }

    private static func extractToolCall(from line: String) -> (tool: String, command: String?, filePath: String?)? {
        guard let data = line.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else {
            return nil
        }

        let payload = object["payload"] as? [String: Any] ?? object
        let payloadType = payload["type"] as? String
        guard payloadType == "function_call" || payload["name"] is String else {
            return nil
        }
        guard let tool = payload["name"] as? String, !tool.isEmpty else {
            return nil
        }

        var command: String?
        var filePath: String?
        if let arguments = payload["arguments"] as? String,
           let argumentData = arguments.data(using: .utf8),
           let argumentObject = try? JSONSerialization.jsonObject(with: argumentData) as? [String: Any] {
            command = argumentObject["cmd"] as? String
                ?? argumentObject["command"] as? String
                ?? argumentObject["query"] as? String
            filePath = firstStringValue(
                in: argumentObject,
                keys: ["file", "path", "filePath", "target_file", "targetFile"]
            ) ?? extractFilePath(from: arguments)
        } else if let argumentObject = payload["arguments"] as? [String: Any] {
            command = argumentObject["cmd"] as? String
                ?? argumentObject["command"] as? String
                ?? argumentObject["query"] as? String
            filePath = firstStringValue(
                in: argumentObject,
                keys: ["file", "path", "filePath", "target_file", "targetFile"]
            )
        }

        return (tool: tool, command: command, filePath: filePath)
    }

    private static func extractToolOutput(from line: String) -> String? {
        guard let data = line.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else {
            return nil
        }
        let payload = object["payload"] as? [String: Any] ?? object
        let payloadType = (payload["type"] as? String)?.lowercased()
        guard payloadType == "function_call_output" else {
            return nil
        }
        return (payload["output"] as? String)
            ?? (payload["content"] as? String)
            ?? (payload["message"] as? String)
    }

    private static func parseExitCode(from toolOutput: String, line: String) -> Int? {
        if let outputCode = exitCode(from: toolOutput) {
            return outputCode
        }
        return extractExitCode(from: line)
    }

    private static func exitCode(from toolOutput: String) -> Int? {
        let patterns = [
            #"(?i)process exited with code\s+(-?\d+)"#,
            #"(?i)exit code[:=]?\s*(-?\d+)"#,
            #""exitCode"\s*:\s*(-?\d+)"#,
            #""exit_code"\s*:\s*(-?\d+)"#
        ]
        for pattern in patterns {
            guard let outputRange = toolOutput.range(
                of: pattern,
                options: .regularExpression
            ) else {
                continue
            }
            let matched = String(toolOutput[outputRange])
            if let numberRange = matched.range(of: #"-?\d+"#, options: .regularExpression) {
                return Int(toolOutput[numberRange])
            }
        }
        return nil
    }

    private static func extractExitCode(from line: String) -> Int? {
        guard let data = line.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else {
            return nil
        }
        let payload = object["payload"] as? [String: Any] ?? object
        let keys = ["exit_code", "exitcode", "exitCode", "code"]
        for key in keys {
            if let number = payload[key] as? Int {
                return number
            }
            if let number = payload[key] as? NSNumber {
                return number.intValue
            }
            if let string = payload[key] as? String,
               let number = Int(string.trimmingCharacters(in: .whitespacesAndNewlines)) {
                return number
            }
        }
        if let content = payload["content"] as? [String: Any] {
            for key in keys {
                if let number = content[key] as? Int {
                    return number
                }
                if let number = content[key] as? NSNumber {
                    return number.intValue
                }
                if let string = content[key] as? String,
                   let number = Int(string.trimmingCharacters(in: .whitespacesAndNewlines)) {
                    return number
                }
            }
        }
        return nil
    }

    private static func firstStringValue(in object: [String: Any], keys: [String]) -> String? {
        for key in keys {
            if let value = object[key] as? String, !value.isEmpty {
                return value
            }
        }
        return nil
    }

    private static func extractFilePath(from text: String) -> String? {
        guard text.contains(".") else {
            return nil
        }

        let separators = CharacterSet.whitespacesAndNewlines
            .union(CharacterSet(charactersIn: "\"'`,;:()[]{}<>"))

        for token in text.components(separatedBy: separators) {
            let candidate = token
                .replacingOccurrences(of: "\\/", with: "/")
                .trimmingCharacters(in: CharacterSet(charactersIn: "\\"))

            guard let normalized = normalizedFilePathCandidate(candidate) else {
                continue
            }
            return normalized
        }

        return nil
    }

    private static func normalizedFilePathCandidate(_ candidate: String) -> String? {
        guard !candidate.isEmpty else {
            return nil
        }

        let trimmed = candidate.trimmingCharacters(in: CharacterSet(charactersIn: "\"'`,;:()[]{}<>"))
        guard let dotIndex = trimmed.lastIndex(of: ".") else {
            return nil
        }

        let extensionStart = trimmed.index(after: dotIndex)
        guard extensionStart < trimmed.endIndex else {
            return nil
        }

        let suffix = String(trimmed[extensionStart...])
            .prefix { $0.isLetter || $0.isNumber }
            .lowercased()
        guard supportedFileExtensions.contains(suffix) else {
            return nil
        }

        let endIndex = trimmed.index(extensionStart, offsetBy: suffix.count)
        let path = String(trimmed[..<endIndex])
        guard path.contains("/") || path.contains(".") else {
            return nil
        }
        return path
    }

    private static let supportedFileExtensions: Set<String> = [
        "swift",
        "ts", "tsx", "js", "jsx",
        "py", "go", "java", "rs", "rb", "php", "kt", "kts", "cs",
        "cpp", "cxx", "cc", "c", "hpp", "hh", "h",
        "md", "mdx", "json", "jsonl", "yaml", "yml",
        "sh", "bash", "zsh", "fish"
    ]

    private static func languageRawValue(for filePath: String) -> String? {
        let language = LanguageContextAdapter().detect(fileURL: URL(fileURLWithPath: filePath))
        return language == .unknown ? nil : language.rawValue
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
