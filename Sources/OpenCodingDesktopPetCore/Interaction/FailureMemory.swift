import Foundation

public struct FailureMemoryEntry: Equatable, Sendable {
    public var fingerprint: String
    public var commandSummary: String
    public var repeatedCount: Int
    public var lastExitCode: Int32?
    public var lastSeenAt: Date

    public init(
        fingerprint: String,
        commandSummary: String,
        repeatedCount: Int,
        lastExitCode: Int32?,
        lastSeenAt: Date
    ) {
        self.fingerprint = fingerprint
        self.commandSummary = commandSummary
        self.repeatedCount = repeatedCount
        self.lastExitCode = lastExitCode
        self.lastSeenAt = lastSeenAt
    }
}

public enum FailureMemoryOutcome: Equatable, Sendable {
    case none
    case repeatedFailure(FailureMemoryEntry)
    case recovered(FailureMemoryEntry)
}

public struct FailureMemory: Sendable {
    private var entriesByFingerprint: [String: FailureMemoryEntry]

    public init(entriesByFingerprint: [String: FailureMemoryEntry] = [:]) {
        self.entriesByFingerprint = entriesByFingerprint
    }

    public mutating func record(event: InteractionEvent, exitCode: Int32? = nil) -> FailureMemoryOutcome {
        guard let command = event.commandSummary, !command.isEmpty else {
            return .none
        }

        let fingerprint = Self.fingerprint(command)
        switch event.phase {
        case .failed:
            let previous = entriesByFingerprint[fingerprint]
            let entry = FailureMemoryEntry(
                fingerprint: fingerprint,
                commandSummary: command,
                repeatedCount: (previous?.repeatedCount ?? 0) + 1,
                lastExitCode: exitCode,
                lastSeenAt: event.occurredAt
            )
            entriesByFingerprint[fingerprint] = entry
            return entry.repeatedCount >= 2 ? .repeatedFailure(entry) : .none
        case .finished:
            guard let previous = entriesByFingerprint.removeValue(forKey: fingerprint) else {
                return .none
            }
            return .recovered(previous)
        case .started, .updated:
            return .none
        }
    }

    public static func fingerprint(_ command: String) -> String {
        command
            .lowercased()
            .replacingOccurrences(
                of: #"\s+"#,
                with: " ",
                options: .regularExpression
            )
            .replacingOccurrences(
                of: #"(/[^\s]+)+"#,
                with: "<path>",
                options: .regularExpression
            )
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
