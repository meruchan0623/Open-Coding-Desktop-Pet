import Foundation

/// Parsed status of a Claude Code session from its JSONL file.
public struct ClaudeCodeSessionStatus: Equatable, Sendable {
    public var state: NormalizedPetState
    public var summary: String?
    public var matchedEvent: String?
    public var activeTool: String?
    public var activeCommand: String?
    public var activeFile: String?
    public var activeLanguage: String?
    public var lastPlaintextOutput: String?
    public var lastToolCallSummary: String?
    public var model: String?
    public var responseRequirement: UserResponseRequirement
    public var entrypoint: String?
    public var gitBranch: String?
    public var subagentCount: Int = 0
    public var activeSubagents: Int = 0
    public var taskCount: Int = 0
    public var tasksInProgress: Int = 0
    public var tasksCompleted: Int = 0
    public var isLoopTask: Bool = false
    public var isGoalTask: Bool = false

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
        model: String? = nil,
        responseRequirement: UserResponseRequirement = .none,
        entrypoint: String? = nil,
        gitBranch: String? = nil,
        subagentCount: Int = 0,
        activeSubagents: Int = 0,
        taskCount: Int = 0,
        tasksInProgress: Int = 0,
        tasksCompleted: Int = 0,
        isLoopTask: Bool = false,
        isGoalTask: Bool = false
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
        self.model = model
        self.responseRequirement = responseRequirement
        self.entrypoint = entrypoint
        self.gitBranch = gitBranch
        self.subagentCount = subagentCount
        self.activeSubagents = activeSubagents
        self.taskCount = taskCount
        self.tasksInProgress = tasksInProgress
        self.tasksCompleted = tasksCompleted
        self.isLoopTask = isLoopTask
        self.isGoalTask = isGoalTask
    }
}

public enum ClaudeCodeSessionParser {
    /// Max lines to scan for state detection (from the tail).
    private static let maxScanLines = 100
    private static let activeLookbackSeconds: TimeInterval = 30 * 60

    /// Parse a Claude Code JSONL file into a session status.
    public static func parse(fileURL: URL, maxBytes: Int = 256_000) throws -> ClaudeCodeSessionStatus {
        let data = try tailData(fileURL: fileURL, maxBytes: maxBytes)
        let text = String(data: data, encoding: .utf8) ?? ""
        return parse(jsonl: text)
    }

    /// Parse JSONL content string into a session status.
    public static func parse(jsonl: String) -> ClaudeCodeSessionStatus {
        let lines = jsonl
            .split(separator: "\n", omittingEmptySubsequences: true)
            .map(String.init)

        guard !lines.isEmpty else {
            return ClaudeCodeSessionStatus(state: .idle)
        }

        // First pass: extract metadata and task state from ALL lines
        var model: String?
        var entrypoint: String?
        var gitBranch: String?
        var sessionTitle: String?
        var isLoopTask = false
        var isGoalTask = false
        var taskStates: [String: (subject: String, status: String)] = [:]
        var lastTimestamp: Date?

        for line in lines {
            guard let object = parseJSON(line) else { continue }

            if let ts = object["timestamp"] as? String {
                lastTimestamp = parseTimestamp(ts)
            }
            if entrypoint == nil {
                entrypoint = object["entrypoint"] as? String
            }
            if gitBranch == nil {
                gitBranch = object["gitBranch"] as? String
            }
            if sessionTitle == nil {
                if let ct = object["customTitle"] as? String,
                   object["type"] as? String == "custom-title" {
                    sessionTitle = ct
                }
            }
            if model == nil {
                if object["type"] as? String == "assistant",
                   let msg = object["message"] as? [String: Any],
                   let m = msg["model"] as? String {
                    model = m
                }
            }

            // Detect /loop and /goal in user text
            let type = object["type"] as? String ?? ""
            if type == "user" || type == "queue-operation" {
                let text: String?
                if type == "queue-operation" {
                    text = object["content"] as? String
                } else if let msg = object["message"] as? [String: Any],
                          let content = msg["content"] as? [Any] {
                    text = content.compactMap { item -> String? in
                        guard let block = item as? [String: Any],
                              block["type"] as? String == "text" else { return nil }
                        return block["text"] as? String
                    }.first
                } else {
                    text = nil
                }
                if let text {
                    let lower = text.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
                    if lower.hasPrefix("/loop") { isLoopTask = true }
                    if lower.hasPrefix("/goal") { isGoalTask = true }
                }
            }

            // Track task state from TaskCreate/TaskUpdate tool calls
            if type == "assistant",
               let msg = object["message"] as? [String: Any],
               let content = msg["content"] as? [Any] {
                for item in content {
                    guard let block = item as? [String: Any],
                          block["type"] as? String == "tool_use",
                          let name = block["name"] as? String,
                          let input = block["input"] as? [String: Any] else { continue }
                    if name == "TaskCreate", let tid = input["taskId"] as? String {
                        taskStates[tid] = (
                            subject: input["subject"] as? String ?? "?",
                            status: "pending"
                        )
                    } else if name == "TaskUpdate", let tid = input["taskId"] as? String {
                        let existingSubject = taskStates[tid]?.subject ?? "?"
                        let status = input["status"] as? String ?? "pending"
                        taskStates[tid] = (subject: existingSubject, status: status)
                    }
                }
            }
        }

        // Compute task counts
        var tasksInProgress = 0
        var tasksCompleted = 0
        for (_, value) in taskStates {
            switch value.status {
            case "in_progress": tasksInProgress += 1
            case "completed": tasksCompleted += 1
            default: break
            }
        }

        // Scan recent lines for state (second pass, backward)
        let scanWindow = lines.suffix(maxScanLines)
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

        var foundToolUse = false
        var foundToolResult = false
        var foundToolError = false
        var foundThinking = false
        var foundAssistantText = false
        var foundUserText = false
        var foundPlanMode = false
        var foundGoalStatus = false
        var lastUserText: String?
        var lastAssistantText: String?
        var lastToolName: String?
        var lastToolInput: [String: Any]?
        var lastStopReason: String?

        for line in scanWindow.reversed() {
            guard let object = parseJSON(line) else { continue }
            let type = object["type"] as? String ?? ""

            switch type {
            case "assistant":
                guard let message = object["message"] as? [String: Any],
                      let content = message["content"] as? [Any] else { continue }
                lastStopReason = message["stop_reason"] as? String

                for item in content {
                    guard let block = item as? [String: Any] else { continue }
                    let blockType = block["type"] as? String ?? ""

                    switch blockType {
                    case "tool_use":
                        if !foundToolUse {
                            foundToolUse = true
                            lastToolName = block["name"] as? String
                            lastToolInput = block["input"] as? [String: Any]
                            matchedEvent = "tool_use:\(lastToolName ?? "unknown")"
                            if let input = lastToolInput {
                                activeCommand = extractCommand(from: lastToolName ?? "", input: input)
                                if let filePath = extractFilePath(from: lastToolName ?? "", input: input) {
                                    activeFile = filePath
                                    activeLanguage = languageRawValue(for: filePath)
                                }
                                lastToolCallSummary = toolCallSummary(
                                    tool: lastToolName ?? "",
                                    command: activeCommand
                                )
                            }
                        }
                    case "thinking":
                        if !foundToolUse && !foundThinking {
                            foundThinking = true
                            matchedEvent = "thinking"
                        }
                    case "text":
                        if !foundToolUse && !foundThinking && !foundAssistantText {
                            foundAssistantText = true
                            matchedEvent = "assistant_text"
                            if let text = block["text"] as? String {
                                lastAssistantText = text
                                lastPlaintextOutput = text
                            }
                        }
                    default: break
                    }
                }

            case "user":
                guard let message = object["message"] as? [String: Any],
                      let content = message["content"] as? [Any] else { continue }

                for item in content {
                    guard let block = item as? [String: Any] else { continue }
                    let blockType = block["type"] as? String ?? ""

                    switch blockType {
                    case "tool_result":
                        if !foundToolError && !foundToolResult {
                            let isError = block["is_error"] as? Bool ?? false
                            if isError {
                                foundToolError = true
                                matchedEvent = "tool_result:error"
                                if let errorContent = block["content"] as? String {
                                    summary = errorContent
                                }
                            } else if !foundToolUse {
                                foundToolResult = true
                                matchedEvent = "tool_result:success"
                            }
                        }
                    case "text":
                        if !foundToolUse && !foundUserText {
                            foundUserText = true
                            matchedEvent = "user_text"
                            if let text = block["text"] as? String {
                                lastUserText = text
                                summary = text
                                if let slashCmd = detectSlashCommand(text) {
                                    activeCommand = slashCmd
                                }
                            }
                        }
                    default: break
                    }
                }

                // Check toolUseResult for interruptions/stderr
                if !foundToolError {
                    if let toolResult = object["toolUseResult"] as? [String: Any] {
                        if toolResult["interrupted"] as? Bool == true {
                            foundToolError = true
                            matchedEvent = "tool_interrupted"
                        } else if let stderr = toolResult["stderr"] as? String, !stderr.isEmpty {
                            foundToolError = true
                            matchedEvent = "tool_stderr"
                            if summary == nil { summary = stderr }
                        }
                    }
                }

            case "plan_mode":
                if !foundToolUse && !foundThinking {
                    foundPlanMode = true
                    matchedEvent = "plan_mode"
                }

            case "goal_status":
                if !foundToolUse {
                    foundGoalStatus = true
                    matchedEvent = "goal_status"
                    if let content = object["content"] as? String { summary = content }
                }

            case "mode":
                let mode = object["mode"] as? String ?? ""
                if mode == "plan" && !foundPlanMode {
                    foundPlanMode = true
                    matchedEvent = "mode:plan"
                }

            default: break
            }

            // Stop scanning backward once current activity is found
            if foundToolUse || foundToolError || foundUserText || foundPlanMode || foundGoalStatus {
                break
            }
        }

        // === STATE DETERMINATION (layered) ===

        // Layer 1: Instantaneous state (last few lines)
        if foundToolUse {
            state = .running
            activeTool = lastToolName

            // Approval detection: tool_use issued with stop_reason=tool_use means awaiting approval
            if lastStopReason == "tool_use" {
                // Check if this tool requires approval (Bash, Write, Edit are risky)
                let approvalTools = Set(["Bash", "Write", "Edit", "NotebookEdit"])
                if let tool = lastToolName, approvalTools.contains(tool) {
                    responseRequirement = .needsApproval
                }
            } else {
                responseRequirement = .none
            }

            // Slash command override
            if let cmd = activeCommand {
                if cmd.hasPrefix("/superpowers:write-plan") || cmd == "/plan" {
                    state = .review
                }
            }
        } else if foundToolError {
            state = .failed
            responseRequirement = .none
        } else if foundUserText {
            state = .waiting
            responseRequirement = .needsReply
            if let cmd = activeCommand {
                if cmd.hasPrefix("/loop") || cmd.hasPrefix("/subagent") {
                    state = .running
                } else if cmd.hasPrefix("/superpowers:write-plan") {
                    state = .review
                }
            }
        } else if foundThinking {
            state = .running
            matchedEvent = "thinking"
        } else if foundAssistantText {
            if lastStopReason == "end_turn" {
                state = .waiting
                responseRequirement = .needsReply
            } else {
                state = .jumping
            }
        } else if foundPlanMode {
            state = .review
        } else if foundGoalStatus {
            state = .running
        } else if foundToolResult {
            state = .jumping
        } else {
            state = .idle
        }

        // Layer 2: Context override (loop/goal long-running tasks)
        if (isLoopTask || isGoalTask) && state == .jumping {
            state = .running
            summary = summary ?? (isLoopTask ? "循环任务进行中" : "目标模式运行中")
        }

        // Layer 3: Time decay — if no recent activity, fall back to idle
        if state != .idle, let lastTS = lastTimestamp {
            let age = Date().timeIntervalSince(lastTS)
            if age > activeLookbackSeconds {
                state = .idle
                summary = nil
            }
        }

        // Use session title as summary fallback
        if summary == nil, let title = sessionTitle {
            summary = title
        }
        if let s = summary, s.count > 500 {
            summary = String(s.prefix(500)) + "…"
        }

        return ClaudeCodeSessionStatus(
            state: state,
            summary: summary,
            matchedEvent: matchedEvent,
            activeTool: activeTool,
            activeCommand: activeCommand,
            activeFile: activeFile,
            activeLanguage: activeLanguage,
            lastPlaintextOutput: lastPlaintextOutput,
            lastToolCallSummary: lastToolCallSummary,
            model: model,
            responseRequirement: responseRequirement,
            entrypoint: entrypoint,
            gitBranch: gitBranch,
            taskCount: taskStates.count,
            tasksInProgress: tasksInProgress,
            tasksCompleted: tasksCompleted,
            isLoopTask: isLoopTask,
            isGoalTask: isGoalTask
        )
    }

    // MARK: - Subagent Parsing

    /// Parse subagent counts from the subagents directory under a session.
    public static func subagentStatus(from sessionDir: URL) -> (count: Int, active: Int, types: [String]) {
        let subagentsDir = sessionDir.appendingPathComponent("subagents", isDirectory: true)
        guard FileManager.default.fileExists(atPath: subagentsDir.path) else {
            return (0, 0, [])
        }

        var types: [String] = []
        var activeCount = 0
        var totalCount = 0

        do {
            let contents = try FileManager.default.contentsOfDirectory(
                at: subagentsDir,
                includingPropertiesForKeys: [.contentModificationDateKey],
                options: [.skipsHiddenFiles]
            )

            let jsonlFiles = contents.filter { $0.pathExtension == "jsonl" }
            totalCount = jsonlFiles.count

            // Read .meta.json files for agent types
            for file in contents where file.pathExtension == "json" && file.lastPathComponent.hasSuffix(".meta.json") {
                do {
                    let data = try Data(contentsOf: file)
                    if let meta = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                       let agentType = meta["agentType"] as? String {
                        types.append(agentType)
                    }
                } catch { continue }
            }

            // Check each subagent JSONL for active state
            for jsonlFile in jsonlFiles {
                do {
                    let data = try tailData(fileURL: jsonlFile, maxBytes: 64_000)
                    let text = String(data: data, encoding: .utf8) ?? ""
                    let status = parse(jsonl: text)
                    if status.state == .running || status.state == .review {
                        activeCount += 1
                    }
                } catch { continue }
            }
        } catch {
            return (0, 0, [])
        }

        return (totalCount, activeCount, types)
    }

    // MARK: - Helpers

    private static func parseTimestamp(_ iso: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: iso) { return date }
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: iso)
    }

    private static func parseJSON(_ line: String) -> [String: Any]? {
        guard let data = line.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return nil }
        return object
    }

    private static func extractCommand(from toolName: String, input: [String: Any]) -> String? {
        switch toolName {
        case "Bash": return input["command"] as? String ?? input["cmd"] as? String
        case "Read": return input["file_path"] as? String
        case "Write", "Edit": return input["file_path"] as? String
        case "Agent": return input["description"] as? String ?? input["prompt"] as? String
        case "Grep": return input["pattern"] as? String
        case "Glob": return input["pattern"] as? String
        case "WebSearch": return input["query"] as? String ?? input["searchTerm"] as? String
        case "WebFetch": return input["url"] as? String
        case "TaskCreate", "TaskUpdate": return input["subject"] as? String ?? input["description"] as? String
        case "Skill": return input["skill"] as? String
        case "AskUserQuestion": return input["questions"] as? String ?? "AskUserQuestion"
        case "NotebookEdit": return input["notebook_path"] as? String
        default:
            return input["command"] as? String ?? input["cmd"] as? String
                ?? input["query"] as? String ?? input["description"] as? String
                ?? input["file_path"] as? String ?? input["path"] as? String
        }
    }

    private static func extractFilePath(from toolName: String, input: [String: Any]) -> String? {
        let path: String?
        switch toolName {
        case "Write", "Edit", "Read": path = input["file_path"] as? String
        default: path = input["file_path"] as? String ?? input["file"] as? String
                ?? input["path"] as? String ?? input["notebook_path"] as? String
        }
        guard let path, !path.isEmpty else { return nil }
        let ext = (path as NSString).pathExtension
        guard !ext.isEmpty else { return nil }
        return path
    }

    private static func toolCallSummary(tool: String, command: String?) -> String {
        guard let command, !command.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return tool }
        let truncated = command.count > 200 ? String(command.prefix(200)) + "…" : command
        return "\(tool): \(truncated)"
    }

    private static func detectSlashCommand(_ text: String) -> String? {
        let lowercased = text.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        if lowercased.hasPrefix("/loop") { return "/loop" }
        if lowercased.hasPrefix("/subagent") { return "/subagent-driven-development" }
        if lowercased.hasPrefix("/superpowers:write-plan") { return "/superpowers:write-plan" }
        if lowercased.hasPrefix("/goal") { return "/goal" }
        if lowercased.hasPrefix("/plan") { return "/plan" }
        return nil
    }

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
