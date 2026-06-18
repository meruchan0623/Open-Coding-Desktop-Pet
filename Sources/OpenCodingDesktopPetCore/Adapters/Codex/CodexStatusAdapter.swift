import Foundation

@MainActor
public final class CodexStatusAdapter: SessionStateAdapter {
    public let id = "codex"
    public let snapshots: AsyncStream<NormalizedSessionSnapshot>
    public let diagnostics: AsyncStream<CodexStatusDiagnostic>

    private let continuation: AsyncStream<NormalizedSessionSnapshot>.Continuation
    private let diagnosticContinuation: AsyncStream<CodexStatusDiagnostic>.Continuation
    private let codexHome: URL
    private let pollInterval: TimeInterval
    private var task: Task<Void, Never>?

    public init(codexHome: URL, pollInterval: TimeInterval = 1.0) {
        self.codexHome = codexHome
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
        let codexHome = self.codexHome

        task = Task {
            while !Task.isCancelled {
                guard let database = CodexPaths.firstExistingStateDatabase(codexHome: codexHome) else {
                    streamContinuation.yield(
                        NormalizedSessionSnapshot(
                            id: "codex-unavailable",
                            title: "Codex unavailable",
                            state: .idle,
                            updatedAt: Date(),
                            summary: "Codex state database not found"
                        )
                    )
                    diagnosticContinuation.yield(
                        CodexStatusDiagnostic(
                            codexHome: codexHome,
                            databasePath: nil,
                            activeThreadID: nil,
                            activeThreadTitle: nil,
                            rolloutPath: nil,
                            matchedEvent: nil,
                            state: .idle,
                            status: .unavailable,
                            message: "Codex state database not found"
                        )
                    )
                    try? await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
                    continue
                }

                let reader = CodexSQLiteReader(databaseURL: database)

                do {
                    let records = try reader.readRecentThreads(limit: 20)
                    if let (snapshot, diagnostic) = Self.bestSnapshot(
                        records: records,
                        codexHome: codexHome,
                        databasePath: database.path
                    ) {
                        diagnosticContinuation.yield(diagnostic)
                        streamContinuation.yield(snapshot)
                    } else {
                        streamContinuation.yield(
                            NormalizedSessionSnapshot(
                                id: "codex-idle",
                                title: "Codex",
                                state: .idle,
                                updatedAt: Date()
                            )
                        )
                        diagnosticContinuation.yield(
                            CodexStatusDiagnostic(
                                codexHome: codexHome,
                                databasePath: database.path,
                                activeThreadID: nil,
                                activeThreadTitle: nil,
                                rolloutPath: nil,
                                matchedEvent: nil,
                                state: .idle,
                                status: .ok,
                                message: "No recent Codex threads"
                            )
                        )
                    }
                } catch {
                    streamContinuation.yield(
                        NormalizedSessionSnapshot(
                            id: "codex-error",
                            title: "Codex status unavailable",
                            state: .failed,
                            updatedAt: Date(),
                            summary: String(describing: error)
                        )
                    )
                    diagnosticContinuation.yield(
                        CodexStatusDiagnostic(
                            codexHome: codexHome,
                            databasePath: database.path,
                            activeThreadID: nil,
                            activeThreadTitle: nil,
                            rolloutPath: nil,
                            matchedEvent: nil,
                            state: .failed,
                            status: .error,
                            message: String(describing: error)
                        )
                    )
                }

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

    static func bestSnapshot(
        records: [CodexThreadRecord],
        codexHome: URL,
        databasePath: String
    ) -> (snapshot: NormalizedSessionSnapshot, diagnostic: CodexStatusDiagnostic)? {
        let entries = records.compactMap { record -> (record: CodexThreadRecord, status: CodexRolloutStatus, parseSuccess: Bool)? in
            let rolloutURL = URL(fileURLWithPath: record.rolloutPath)
            do {
                let status = try CodexRolloutParser.parse(fileURL: rolloutURL)
                return (record, status, true)
            } catch {
                let status = CodexRolloutStatus(
                    state: .failed,
                    summary: error.localizedDescription,
                    matchedEvent: "parse_error"
                )
                return (record, status, false)
            }
        }

        let comparableEntries = entries.contains { $0.parseSuccess }
            ? entries.filter(\.parseSuccess)
            : entries

        guard let best = comparableEntries.max(by: isLowerPriorityEntry) else {
            return nil
        }

        let snapshot = snapshotFromRecord(best.record, status: best.status)
        let diagnostic = CodexStatusDiagnostic(
            codexHome: codexHome,
            databasePath: databasePath,
            activeThreadID: snapshot.id,
            activeThreadTitle: snapshot.title,
            rolloutPath: best.record.rolloutPath,
            matchedEvent: best.status.matchedEvent,
            state: snapshot.state,
            status: best.parseSuccess ? .ok : .error,
            message: snapshot.summary
        )

        return (snapshot: snapshot, diagnostic: diagnostic)
    }

    private static func isLowerPriorityEntry(
        lhs: (record: CodexThreadRecord, status: CodexRolloutStatus, parseSuccess: Bool),
        rhs: (record: CodexThreadRecord, status: CodexRolloutStatus, parseSuccess: Bool)
    ) -> Bool {
        let lhsSnapshot = snapshotFromRecord(lhs.record, status: lhs.status)
        let rhsSnapshot = snapshotFromRecord(rhs.record, status: rhs.status)
        if lhsSnapshot.state.priority != rhsSnapshot.state.priority {
            return lhsSnapshot.state.priority < rhsSnapshot.state.priority
        }
        return lhsSnapshot.updatedAt < rhsSnapshot.updatedAt
    }

    private static func snapshotFromRecord(_ record: CodexThreadRecord, status: CodexRolloutStatus) -> NormalizedSessionSnapshot {
        let rolloutURL = URL(fileURLWithPath: record.rolloutPath)
        return NormalizedSessionSnapshot(
            id: record.id,
            title: record.title,
            state: status.state,
            updatedAt: fileModificationDate(rolloutURL) ?? record.updatedAt,
            sourceApp: "codex",
            projectPath: record.cwd,
            summary: status.summary
        )
    }

    private static func fileModificationDate(_ url: URL) -> Date? {
        let values = try? url.resourceValues(forKeys: [.contentModificationDateKey])
        return values?.contentModificationDate
    }
}
