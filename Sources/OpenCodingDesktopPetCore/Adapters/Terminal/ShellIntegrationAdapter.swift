import Foundation

public struct ShellCommandEvent: Codable, Equatable, Sendable {
    public var source: String
    public var sessionId: String
    public var cwd: String
    public var command: String
    public var phase: String
    public var startedAt: Date?
    public var finishedAt: Date?
    public var exitCode: Int32?

    public init(
        source: String,
        sessionId: String,
        cwd: String,
        command: String,
        phase: String,
        startedAt: Date? = nil,
        finishedAt: Date? = nil,
        exitCode: Int32? = nil
    ) {
        self.source = source
        self.sessionId = sessionId
        self.cwd = cwd
        self.command = command
        self.phase = phase
        self.startedAt = startedAt
        self.finishedAt = finishedAt
        self.exitCode = exitCode
    }
}

public struct ShellIntegrationAdapter {
    private struct ShellCommandIdentity: Hashable {
        var sessionId: String
        var cwd: String
        var commandFingerprint: String
    }

    public static let defaultMaxReadBytes = 256 * 1024

    private let eventLogURL: URL
    private let classifier: CommandClassifier
    private let decoder: JSONDecoder

    public init(
        eventLogURL: URL = URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true)
            .appendingPathComponent(".open-coding-pet/events.jsonl"),
        classifier: CommandClassifier = CommandClassifier()
    ) {
        self.eventLogURL = eventLogURL
        self.classifier = classifier
        self.decoder = JSONDecoder()
        self.decoder.dateDecodingStrategy = .iso8601
    }

    public func readEvents(maxBytes: Int = Self.defaultMaxReadBytes) throws -> [InteractionEvent] {
        try readShellEvents(maxBytes: maxBytes)
            .compactMap { interactionEvent(from: $0) }
    }

    public func recentSnapshots(
        limit: Int = 20,
        maxBytes: Int = Self.defaultMaxReadBytes
    ) throws -> [NormalizedSessionSnapshot] {
        let events = try readShellEvents(maxBytes: maxBytes)
            .sorted { eventOccurredAt($0) < eventOccurredAt($1) }
            .suffix(limit)
        let policy = InteractionPolicyEngine()
        var failureMemory = FailureMemory()
        var entries: [(identity: ShellCommandIdentity, event: InteractionEvent, action: PetAction, sessionID: String)] = []
        var activeEntryIndexByIdentity: [ShellCommandIdentity: Int] = [:]

        for shellEvent in events {
            guard let event = interactionEvent(from: shellEvent) else {
                continue
            }
            let outcome = failureMemory.record(event: event, exitCode: event.exitCode)
            let action = policy.resolve(event: event, memoryOutcome: outcome)
            let identity = identity(for: shellEvent)
            let entry = (identity: identity, event: event, action: action, sessionID: shellEvent.sessionId)
            switch event.phase {
            case .started, .updated:
                if let index = activeEntryIndexByIdentity[identity] {
                    entries[index] = entry
                } else {
                    activeEntryIndexByIdentity[identity] = entries.count
                    entries.append(entry)
                }
            case .finished, .failed:
                if let index = activeEntryIndexByIdentity.removeValue(forKey: identity) {
                    entries[index] = entry
                } else {
                    entries.append(entry)
                }
            }
        }

        return entries
            .sorted { $0.event.occurredAt < $1.event.occurredAt }
            .map { entry in
                let event = entry.event
                let action = entry.action
                return NormalizedSessionSnapshot(
                    id: "terminal-\(event.id)",
                    title: title(for: action.semanticActivity),
                    state: action.visualState,
                    updatedAt: event.occurredAt,
                    sourceApp: "terminal",
                    projectPath: event.projectPath,
                    activeTool: "shell",
                    activeCommand: event.commandSummary,
                    summary: action.message,
                    dismissalKey: "terminal-session:\(entry.sessionID)"
                )
            }
    }

    public func parse(line: String) -> InteractionEvent? {
        guard let shellEvent = parseShellCommand(line: line) else {
            return nil
        }
        return interactionEvent(from: shellEvent)
    }

    public func interactionEvent(from shellEvent: ShellCommandEvent) -> InteractionEvent? {
        let phase = interactionPhase(for: shellEvent)
        let occurredAt = shellEvent.finishedAt ?? shellEvent.startedAt ?? Date()

        return InteractionEvent(
            id: eventID(for: shellEvent, occurredAt: occurredAt),
            source: .terminal,
            activity: classifier.classify(shellEvent.command),
            phase: phase,
            occurredAt: occurredAt,
            projectPath: shellEvent.cwd,
            commandSummary: redact(shellEvent.command),
            exitCode: shellEvent.exitCode
        )
    }

    private func identity(for event: ShellCommandEvent) -> ShellCommandIdentity {
        ShellCommandIdentity(
            sessionId: event.sessionId,
            cwd: event.cwd,
            commandFingerprint: redact(event.command)
                .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }

    private func readShellEvents(
        maxBytes: Int = Self.defaultMaxReadBytes
    ) throws -> [ShellCommandEvent] {
        guard FileManager.default.fileExists(atPath: eventLogURL.path) else {
            return []
        }

        let data = try recentEventLogData(maxBytes: maxBytes)
        let text = String(data: data, encoding: .utf8) ?? ""
        return text
            .split(separator: "\n", omittingEmptySubsequences: true)
            .compactMap { parseShellCommand(line: String($0)) }
    }

    private func eventOccurredAt(_ event: ShellCommandEvent) -> Date {
        event.finishedAt ?? event.startedAt ?? Date()
    }

    private func parseShellCommand(line: String) -> ShellCommandEvent? {
        guard let data = line.data(using: .utf8) else {
            return nil
        }
        return try? decoder.decode(ShellCommandEvent.self, from: data)
    }

    public func redact(_ command: String) -> String {
        var redacted = command.replacingOccurrences(
            of: #"(?i)\b(token|password|secret|api[-_]?key)=\S+"#,
            with: "$1=<redacted>",
            options: .regularExpression
        )
        redacted = redacted.replacingOccurrences(
            of: #"(?i)(--(?:token|password|secret|api[-_]?key))(?:=|\s+)\S+"#,
            with: "$1 <redacted>",
            options: .regularExpression
        )
        return redacted
    }

    private func recentEventLogData(maxBytes: Int) throws -> Data {
        let handle = try FileHandle(forReadingFrom: eventLogURL)
        defer { try? handle.close() }

        guard maxBytes > 0 else {
            return Data()
        }

        let fileSize = try handle.seekToEnd()
        let readSize = min(UInt64(maxBytes), fileSize)
        try handle.seek(toOffset: fileSize - readSize)
        var data = try handle.readToEnd() ?? Data()

        if readSize < fileSize,
           let firstNewlineRange = data.firstRange(of: Data([0x0A])) {
            data.removeSubrange(data.startIndex..<firstNewlineRange.upperBound)
        }

        return data
    }

    private func interactionPhase(for shellEvent: ShellCommandEvent) -> InteractionPhase {
        switch shellEvent.phase.lowercased() {
        case "finished":
            return shellEvent.exitCode == 0 ? .finished : .failed
        case "failed":
            return .failed
        case "updated":
            return .updated
        default:
            return .started
        }
    }

    private func eventID(for shellEvent: ShellCommandEvent, occurredAt: Date) -> String {
        let commandHash = String(shellEvent.command.hashValue, radix: 16)
        let timestamp = Int(occurredAt.timeIntervalSince1970 * 1000)
        return "\(shellEvent.sessionId)-\(shellEvent.phase)-\(commandHash)-\(timestamp)"
    }

    private func title(for activity: SemanticActivity) -> String {
        switch activity {
        case .editing:
            return "Terminal editing"
        case .runningCommand:
            return "Terminal command"
        case .installing:
            return "Terminal install"
        case .building:
            return "Terminal build"
        case .testing:
            return "Terminal test"
        case .linting:
            return "Terminal lint"
        case .debugging:
            return "Terminal debugging"
        case .gitReviewing:
            return "Terminal git"
        case .shipping:
            return "Terminal shipping"
        case .remoteRisk:
            return "Terminal risk"
        case .blocked:
            return "Terminal blocked"
        case .success:
            return "Terminal success"
        }
    }
}
