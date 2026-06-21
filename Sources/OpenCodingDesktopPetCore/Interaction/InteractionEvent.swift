import Foundation

public enum InteractionSource: String, Codable, Sendable {
    case codex
    case claudeCode
    case terminal
    case process
}

public enum SemanticActivity: String, Codable, Sendable {
    case editing
    case runningCommand
    case installing
    case building
    case testing
    case linting
    case debugging
    case gitReviewing
    case shipping
    case remoteRisk
    case blocked
    case success
}

public enum InteractionPhase: String, Codable, Sendable {
    case started
    case updated
    case finished
    case failed
}

public struct InteractionEvent: Codable, Equatable, Sendable {
    public var id: String
    public var source: InteractionSource
    public var activity: SemanticActivity
    public var phase: InteractionPhase
    public var occurredAt: Date
    public var projectPath: String?
    public var commandSummary: String?
    public var exitCode: Int32?

    public init(
        id: String,
        source: InteractionSource,
        activity: SemanticActivity,
        phase: InteractionPhase,
        occurredAt: Date,
        projectPath: String? = nil,
        commandSummary: String? = nil,
        exitCode: Int32? = nil
    ) {
        self.id = id
        self.source = source
        self.activity = activity
        self.phase = phase
        self.occurredAt = occurredAt
        self.projectPath = projectPath
        self.commandSummary = commandSummary
        self.exitCode = exitCode
    }
}

public struct PetAction: Equatable, Sendable {
    public var visualState: NormalizedPetState
    public var semanticActivity: SemanticActivity
    public var message: String?

    public init(
        visualState: NormalizedPetState,
        semanticActivity: SemanticActivity,
        message: String? = nil
    ) {
        self.visualState = visualState
        self.semanticActivity = semanticActivity
        self.message = message
    }
}
