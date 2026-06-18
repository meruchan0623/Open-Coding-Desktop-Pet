import Foundation

public enum CodexSourceStatus: String, Codable, Equatable, Sendable {
    case ok
    case unavailable
    case error
}

public struct CodexStatusDiagnostic: Equatable, Sendable {
    public var codexHome: URL
    public var databasePath: String?
    public var activeThreadID: String?
    public var activeThreadTitle: String?
    public var rolloutPath: String?
    public var matchedEvent: String?
    public var state: NormalizedPetState
    public var status: CodexSourceStatus
    public var message: String?
}
