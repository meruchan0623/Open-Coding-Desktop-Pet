import Foundation

@MainActor
public final class ClaudeCodeStatusAdapter: SessionStateAdapter {
    public let id = "claude-code"
    public let snapshots: AsyncStream<NormalizedSessionSnapshot>
    public let diagnostics: AsyncStream<CodexStatusDiagnostic>

    private let continuation: AsyncStream<NormalizedSessionSnapshot>.Continuation
    private let diagnosticContinuation: AsyncStream<CodexStatusDiagnostic>.Continuation
    private let claudeHome: URL
    private let pollInterval: TimeInterval
    private var task: Task<Void, Never>?

    public init(claudeHome: URL, pollInterval: TimeInterval = 0.5) {
        self.claudeHome = claudeHome
        self.pollInterval = pollInterval

        let stream = AsyncStream.makeStream(of: NormalizedSessionSnapshot.self)
        let diagnosticStream = AsyncStream.makeStream(of: CodexStatusDiagnostic.self)
        self.snapshots = stream.stream
        self.continuation = stream.continuation
        self.diagnostics = diagnosticStream.stream
        self.diagnosticContinuation = diagnosticStream.continuation
    }

    public func start() async throws {
        guard task == nil else { return }

        let streamContinuation = continuation
        let diagnosticContinuation = diagnosticContinuation
        let interval = pollInterval
        let claudeHome = self.claudeHome

        task = Task.detached(priority: .utility) {
            var sessionCache: [String: SessionCacheEntry] = [:]
            while !Task.isCancelled {
                let sessionFiles = ClaudeCodePaths.recentSessionFiles(claudeHome: claudeHome)

                if sessionFiles.isEmpty {
                    streamContinuation.yield(
                        NormalizedSessionSnapshot(
                            id: "claude-code-unavailable",
                            title: "Claude Code unavailable",
                            state: .idle,
                            updatedAt: Date(),
                            summary: "No Claude Code session files found"
                        )
                    )
                    diagnosticContinuation.yield(
                        CodexStatusDiagnostic(
                            codexHome: claudeHome,
                            databasePath: nil,
                            activeThreadID: nil,
                            activeThreadTitle: nil,
                            rolloutPath: nil,
                            matchedEvent: nil,
                            state: .idle,
                            status: .unavailable,
                            message: "No Claude Code session files found"
                        )
                    )
                    try? await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
                    continue
                }

                let activePaths = Set(sessionFiles.map(\.path))
                sessionCache = sessionCache.filter { activePaths.contains($0.key) }

                var allSnapshots: [NormalizedSessionSnapshot] = []
                var bestDiagnostic: CodexStatusDiagnostic?

                for sessionURL in sessionFiles {
                    let signature = Self.sessionSignature(for: sessionURL)
                    let cacheKey = sessionURL.path

                    let parseResult: SessionParseResult
                    if let cached = sessionCache[cacheKey], cached.signature == signature {
                        parseResult = cached.result
                    } else {
                        do {
                            let status = try ClaudeCodeSessionParser.parse(fileURL: sessionURL)
                            parseResult = SessionParseResult(
                                status: status,
                                parseSuccess: true,
                                parseError: nil
                            )
                        } catch {
                            parseResult = SessionParseResult(
                                status: ClaudeCodeSessionStatus(state: .failed, summary: error.localizedDescription),
                                parseSuccess: false,
                                parseError: String(describing: error)
                            )
                        }
                        sessionCache[cacheKey] = SessionCacheEntry(
                            signature: signature,
                            result: parseResult
                        )
                    }

                    let snapshot = Self.snapshotFromSession(
                        fileURL: sessionURL,
                        status: parseResult.status,
                        claudeHome: claudeHome
                    )
                    allSnapshots.append(snapshot)

                    if let diagnostic = Self.diagnosticFromSession(
                        fileURL: sessionURL,
                        status: parseResult.status,
                        parseSuccess: parseResult.parseSuccess,
                        parseError: parseResult.parseError,
                        claudeHome: claudeHome
                    ) {
                        if bestDiagnostic == nil {
                            bestDiagnostic = diagnostic
                        } else if let best = bestDiagnostic,
                                  parseResult.status.state.priority > best.state.priority {
                            bestDiagnostic = diagnostic
                        }
                    }
                }

                if allSnapshots.isEmpty {
                    streamContinuation.yield(
                        NormalizedSessionSnapshot(
                            id: "claude-code-idle",
                            title: "Claude Code",
                            state: .idle,
                            updatedAt: Date()
                        )
                    )
                } else {
                    for snapshot in allSnapshots {
                        streamContinuation.yield(snapshot)
                    }
                }

                if let diagnostic = bestDiagnostic {
                    diagnosticContinuation.yield(diagnostic)
                }

                streamContinuation.yield(
                    NormalizedSessionSnapshot(
                        id: "claude-code-batch-boundary",
                        title: "",
                        state: .idle,
                        updatedAt: Date(),
                        sourceApp: "claude-code-batch-boundary"
                    )
                )

                try? await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
            }
        }
    }

    public func stop() async {
        task?.cancel()
        task = nil
        continuation.finish()
        diagnosticContinuation.finish()
    }

    // MARK: - Helpers

    private nonisolated static func sessionSignature(for url: URL) -> SessionSignature {
        let values = try? url.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey])
        return SessionSignature(
            modifiedAt: values?.contentModificationDate,
            fileSize: values?.fileSize
        )
    }

    private nonisolated static func snapshotFromSession(
        fileURL: URL,
        status: ClaudeCodeSessionStatus,
        claudeHome: URL
    ) -> NormalizedSessionSnapshot {
        let sessionId = fileURL.deletingPathExtension().lastPathComponent
        let projectDir = fileURL.deletingLastPathComponent().lastPathComponent
        let projectPath = ClaudeCodePaths.projectPath(from: projectDir)
        let fileModDate = ClaudeCodePaths.modificationDate(fileURL)

        // Derive session title
        let title: String
        if let summary = status.summary, !summary.isEmpty {
            let short = summary
                .replacingOccurrences(of: "\n", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            title = short.count > 80 ? String(short.prefix(80)) + "…" : short
        } else {
            title = projectDir.replacingOccurrences(of: "-", with: " ")
        }

        // Read subagent status from the session subdirectory
        let sessionDir = fileURL.deletingLastPathComponent()
        let subInfo = ClaudeCodeSessionParser.subagentStatus(from: sessionDir)

        return NormalizedSessionSnapshot(
            id: sessionId,
            title: title,
            state: status.state,
            updatedAt: fileModDate,
            sourceApp: "claude-code",
            projectPath: projectPath,
            activeLanguage: status.activeLanguage,
            activeTool: status.activeTool,
            activeCommand: status.activeCommand,
            lastPlaintextOutput: status.lastPlaintextOutput,
            lastToolCallSummary: status.lastToolCallSummary,
            responseRequirement: status.responseRequirement,
            summary: status.summary,
            subagentCount: subInfo.count,
            activeSubagents: subInfo.active,
            subagentTypes: subInfo.types,
            taskCount: status.taskCount,
            tasksInProgress: status.tasksInProgress,
            tasksCompleted: status.tasksCompleted,
            isLoopTask: status.isLoopTask,
            isGoalTask: status.isGoalTask,
            model: status.model,
            entrypoint: status.entrypoint
        )
    }

    private nonisolated static func diagnosticFromSession(
        fileURL: URL,
        status: ClaudeCodeSessionStatus,
        parseSuccess: Bool,
        parseError: String?,
        claudeHome: URL
    ) -> CodexStatusDiagnostic? {
        let projectDir = fileURL.deletingLastPathComponent().lastPathComponent
        let projectPath = ClaudeCodePaths.projectPath(from: projectDir)
        let subInfo = ClaudeCodeSessionParser.subagentStatus(from: fileURL.deletingLastPathComponent())

        return CodexStatusDiagnostic(
            codexHome: claudeHome,
            databasePath: fileURL.path,
            activeThreadID: fileURL.deletingPathExtension().lastPathComponent,
            activeThreadTitle: status.summary,
            projectPath: projectPath,
            model: status.model,
            agentRole: "claude-code",
            rolloutPath: fileURL.path,
            matchedEvent: status.matchedEvent,
            activeTool: status.activeTool,
            activeCommand: status.activeCommand,
            state: status.state,
            status: parseSuccess ? .ok : .error,
            message: parseError ?? status.summary,
            sourceAgent: "claude-code",
            entrypoint: status.entrypoint,
            subagentCount: subInfo.count,
            activeSubagents: subInfo.active,
            taskCount: status.taskCount,
            tasksInProgress: status.tasksInProgress
        )
    }
}

// MARK: - Supporting Types

private struct SessionSignature: Equatable, Sendable {
    var modifiedAt: Date?
    var fileSize: Int?
}

private struct SessionParseResult: Sendable {
    var status: ClaudeCodeSessionStatus
    var parseSuccess: Bool
    var parseError: String?
}

private struct SessionCacheEntry: Sendable {
    var signature: SessionSignature
    var result: SessionParseResult
}
