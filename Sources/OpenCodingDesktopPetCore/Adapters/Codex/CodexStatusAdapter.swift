import Foundation

@MainActor
public final class CodexStatusAdapter: SessionStateAdapter {
    public let id = "codex"
    public let snapshots: AsyncStream<NormalizedSessionSnapshot>

    private let continuation: AsyncStream<NormalizedSessionSnapshot>.Continuation
    private let codexHome: URL
    private let pollInterval: TimeInterval
    private var task: Task<Void, Never>?

    public init(codexHome: URL, pollInterval: TimeInterval = 1.0) {
        self.codexHome = codexHome
        self.pollInterval = pollInterval

        let stream = AsyncStream.makeStream(of: NormalizedSessionSnapshot.self)
        self.snapshots = stream.stream
        self.continuation = stream.continuation
    }

    public func start() async throws {
        guard task == nil else { return }
        let streamContinuation = continuation
        let interval = pollInterval
        task = Task {
            while !Task.isCancelled {
                guard let database = CodexPaths.firstExistingStateDatabase(codexHome: self.codexHome) else {
                    streamContinuation.yield(
                        NormalizedSessionSnapshot(
                            id: "codex-unavailable",
                            title: "Codex unavailable",
                            state: .idle,
                            updatedAt: Date(),
                            summary: "Codex state database not found"
                        )
                    )
                    try? await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
                    continue
                }

                let reader = CodexSQLiteReader(databaseURL: database)

                do {
                    let records = try reader.readRecentThreads(limit: 20)
                    if let snapshot = Self.bestSnapshot(records: records) {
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
                }

                try? await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
            }
        }
    }

    public func stop() async {
        task?.cancel()
        task = nil
        continuation.finish()
    }

    private static func bestSnapshot(records: [CodexThreadRecord]) -> NormalizedSessionSnapshot? {
        let snapshots = records.compactMap { record -> NormalizedSessionSnapshot? in
            let rolloutURL = URL(fileURLWithPath: record.rolloutPath)
            let status = (try? CodexRolloutParser.parse(fileURL: rolloutURL))
                ?? CodexRolloutStatus(state: .running, summary: "Recent Codex thread")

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

        return snapshots.max { lhs, rhs in
            if lhs.state.priority != rhs.state.priority {
                return lhs.state.priority < rhs.state.priority
            }
            return lhs.updatedAt < rhs.updatedAt
        }
    }

    private static func fileModificationDate(_ url: URL) -> Date? {
        let values = try? url.resourceValues(forKeys: [.contentModificationDateKey])
        return values?.contentModificationDate
    }
}
