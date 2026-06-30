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
    public var threadPreview: String?
    public var projectPath: String?
    public var model: String?
    public var agentRole: String?
    public var rolloutPath: String?
    public var matchedEvent: String?
    public var activeTool: String?
    public var activeCommand: String?
    public var localizedStatusText: String?
    public var state: NormalizedPetState
    public var status: CodexSourceStatus
    public var message: String?
    public var sourceAgent: String = "codex"
    public var entrypoint: String?
    public var subagentCount: Int = 0
    public var activeSubagents: Int = 0
    public var taskCount: Int = 0
    public var tasksInProgress: Int = 0

    public init(
        codexHome: URL,
        databasePath: String?,
        activeThreadID: String?,
        activeThreadTitle: String?,
        threadPreview: String? = nil,
        projectPath: String? = nil,
        model: String? = nil,
        agentRole: String? = nil,
        rolloutPath: String?,
        matchedEvent: String?,
        activeTool: String? = nil,
        activeCommand: String? = nil,
        localizedStatusText: String? = nil,
        state: NormalizedPetState,
        status: CodexSourceStatus,
        message: String?,
        sourceAgent: String = "codex",
        entrypoint: String? = nil,
        subagentCount: Int = 0,
        activeSubagents: Int = 0,
        taskCount: Int = 0,
        tasksInProgress: Int = 0
    ) {
        self.codexHome = codexHome
        self.databasePath = databasePath
        self.activeThreadID = activeThreadID
        self.activeThreadTitle = activeThreadTitle
        self.threadPreview = threadPreview
        self.projectPath = projectPath
        self.model = model
        self.agentRole = agentRole
        self.rolloutPath = rolloutPath
        self.matchedEvent = matchedEvent
        self.activeTool = activeTool
        self.activeCommand = activeCommand
        self.localizedStatusText = localizedStatusText
        self.state = state
        self.status = status
        self.message = message
        self.sourceAgent = sourceAgent
        self.entrypoint = entrypoint
        self.subagentCount = subagentCount
        self.activeSubagents = activeSubagents
        self.taskCount = taskCount
        self.tasksInProgress = tasksInProgress
    }
}
