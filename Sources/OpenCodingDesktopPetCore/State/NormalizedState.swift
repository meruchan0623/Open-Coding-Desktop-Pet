import Foundation

public enum NormalizedPetState: String, Codable, CaseIterable, Sendable {
    case idle
    case running
    case waiting
    case failed
    case review
    case waving
    case jumping
    case draggingLeft
    case draggingRight

    public var priority: Int {
        switch self {
        case .draggingLeft, .draggingRight:
            return 60
        case .waiting:
            return 50
        case .failed:
            return 40
        case .review:
            return 30
        case .waving:
            return 25
        case .jumping:
            return 10
        case .running:
            return 20
        case .idle:
            return 0
        }
    }
}

public struct NormalizedSessionSnapshot: Equatable, Sendable {
    public var responseRequirement: UserResponseRequirement
    public var id: String
    public var title: String
    public var state: NormalizedPetState
    public var updatedAt: Date
    public var sourceApp: String
    public var projectPath: String?
    public var activeLanguage: String?
    public var activeTool: String?
    public var activeCommand: String?
    public var lastPlaintextOutput: String?
    public var lastToolCallSummary: String?
    public var summary: String?
    public var dismissalKey: String?

    public init(
        id: String,
        title: String,
        state: NormalizedPetState,
        updatedAt: Date,
        sourceApp: String = "codex",
        projectPath: String? = nil,
        activeLanguage: String? = nil,
        activeTool: String? = nil,
        activeCommand: String? = nil,
        lastPlaintextOutput: String? = nil,
        lastToolCallSummary: String? = nil,
        responseRequirement: UserResponseRequirement = .none,
        summary: String? = nil,
        dismissalKey: String? = nil
    ) {
        self.responseRequirement = responseRequirement
        self.id = id
        self.title = title
        self.state = state
        self.updatedAt = updatedAt
        self.sourceApp = sourceApp
        self.projectPath = projectPath
        self.activeLanguage = activeLanguage
        self.activeTool = activeTool
        self.activeCommand = activeCommand
        self.lastPlaintextOutput = lastPlaintextOutput
        self.lastToolCallSummary = lastToolCallSummary
        self.summary = summary
        self.dismissalKey = dismissalKey
    }
}

public enum UserResponseRequirement: String, Codable, Equatable, Sendable {
    case none
    case needsReply
    case needsApproval
}
