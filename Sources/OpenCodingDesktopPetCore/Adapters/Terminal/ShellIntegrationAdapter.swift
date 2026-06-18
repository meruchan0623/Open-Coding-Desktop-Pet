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

    public func readEvents() throws -> [InteractionEvent] {
        guard FileManager.default.fileExists(atPath: eventLogURL.path) else {
            return []
        }

        let text = try String(contentsOf: eventLogURL, encoding: .utf8)
        return text
            .split(separator: "\n", omittingEmptySubsequences: true)
            .compactMap { parse(line: String($0)) }
    }

    public func parse(line: String) -> InteractionEvent? {
        guard let data = line.data(using: .utf8),
              let shellEvent = try? decoder.decode(ShellCommandEvent.self, from: data)
        else {
            return nil
        }

        let phase = interactionPhase(for: shellEvent)
        let occurredAt = shellEvent.finishedAt ?? shellEvent.startedAt ?? Date()

        return InteractionEvent(
            id: eventID(for: shellEvent, occurredAt: occurredAt),
            source: .terminal,
            activity: classifier.classify(shellEvent.command),
            phase: phase,
            occurredAt: occurredAt,
            projectPath: shellEvent.cwd,
            commandSummary: redact(shellEvent.command)
        )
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
}
