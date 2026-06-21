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

    public init(codexHome: URL, pollInterval: TimeInterval = 0.5) {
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

        task = Task.detached(priority: .utility) {
            var rolloutCache: [String: RolloutCacheEntry] = [:]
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
                    let (snapshots, bestDiagnostic) = Self.allSnapshotsAndBestDiagnostic(
                        records: records,
                        codexHome: codexHome,
                        databasePath: database.path,
                        cache: &rolloutCache
                    )
                    if let bestDiagnostic {
                        diagnosticContinuation.yield(bestDiagnostic)
                    }
                    if snapshots.isEmpty {
                        streamContinuation.yield(
                            NormalizedSessionSnapshot(
                                id: "codex-idle",
                                title: "Codex",
                                state: .idle,
                                updatedAt: Date()
                            )
                        )
                        if bestDiagnostic == nil {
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
                    } else {
                        for snapshot in snapshots {
                            streamContinuation.yield(snapshot)
                        }
                    }
                    streamContinuation.yield(
                        NormalizedSessionSnapshot(
                            id: "codex-batch-boundary",
                            title: "",
                            state: .idle,
                            updatedAt: Date(),
                            sourceApp: "codex-batch-boundary"
                        )
                    )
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

    nonisolated static func bestSnapshot(
        records: [CodexThreadRecord],
        codexHome: URL,
        databasePath: String
    ) -> (snapshot: NormalizedSessionSnapshot, diagnostic: CodexStatusDiagnostic)? {
        var cache: [String: RolloutCacheEntry] = [:]
        return bestSnapshot(records: records, codexHome: codexHome, databasePath: databasePath, cache: &cache)
    }

    private nonisolated static func allSnapshotsAndBestDiagnostic(
        records: [CodexThreadRecord],
        codexHome: URL,
        databasePath: String,
        cache: inout [String: RolloutCacheEntry]
    ) -> (snapshots: [NormalizedSessionSnapshot], bestDiagnostic: CodexStatusDiagnostic?) {
        let activePaths = Set(records.map(\.rolloutPath))
        cache = cache.filter { activePaths.contains($0.key) }

        let entries = records.map { record -> CodexStatusEntry in
            let entry = rolloutStatusEntry(for: record, cache: &cache)
            return CodexStatusEntry(
                record: record,
                status: entry.status,
                parseSuccess: entry.parseSuccess,
                activityAt: activityDate(for: record, signature: entry.signature)
            )
        }

        let snapshots = entries.map { snapshotFromRecord($0.record, status: $0.status) }

        let comparableEntries = entries.contains { $0.parseSuccess }
            ? entries.filter(\.parseSuccess)
            : entries

        let bestDiagnostic: CodexStatusDiagnostic?
        if let best = bestEntry(comparableEntries) {
            let snapshot = snapshotFromRecord(best.record, status: best.status)
            bestDiagnostic = CodexStatusDiagnostic(
                codexHome: codexHome,
                databasePath: databasePath,
                activeThreadID: snapshot.id,
                activeThreadTitle: snapshot.title,
                threadPreview: best.record.preview,
                projectPath: best.record.cwd,
                model: best.record.model,
                agentRole: best.record.agentRole,
                rolloutPath: best.record.rolloutPath,
                matchedEvent: best.status.matchedEvent,
                activeTool: best.status.activeTool,
                activeCommand: best.status.activeCommand,
                localizedStatusText: localizedStatusText(for: snapshot.state, language: .zhHans),
                state: snapshot.state,
                status: best.parseSuccess ? .ok : .error,
                message: snapshot.summary
            )
        } else {
            bestDiagnostic = nil
        }

        return (snapshots: snapshots, bestDiagnostic: bestDiagnostic)
    }

    private nonisolated static func bestSnapshot(
        records: [CodexThreadRecord],
        codexHome: URL,
        databasePath: String,
        cache: inout [String: RolloutCacheEntry]
    ) -> (snapshot: NormalizedSessionSnapshot, diagnostic: CodexStatusDiagnostic)? {
        let activePaths = Set(records.map(\.rolloutPath))
        cache = cache.filter { activePaths.contains($0.key) }

        let entries = records.map { record -> CodexStatusEntry in
            let entry = rolloutStatusEntry(for: record, cache: &cache)
            return CodexStatusEntry(
                record: record,
                status: entry.status,
                parseSuccess: entry.parseSuccess,
                activityAt: activityDate(for: record, signature: entry.signature)
            )
        }

        let comparableEntries = entries.contains { $0.parseSuccess }
            ? entries.filter(\.parseSuccess)
            : entries

        guard let best = bestEntry(comparableEntries) else {
            return nil
        }

        let snapshot = snapshotFromRecord(best.record, status: best.status)
        let diagnostic = CodexStatusDiagnostic(
            codexHome: codexHome,
            databasePath: databasePath,
            activeThreadID: snapshot.id,
            activeThreadTitle: snapshot.title,
            threadPreview: best.record.preview,
            projectPath: best.record.cwd,
            model: best.record.model,
            agentRole: best.record.agentRole,
            rolloutPath: best.record.rolloutPath,
            matchedEvent: best.status.matchedEvent,
            activeTool: best.status.activeTool,
            activeCommand: best.status.activeCommand,
            localizedStatusText: localizedStatusText(for: snapshot.state, language: .zhHans),
            state: snapshot.state,
            status: best.parseSuccess ? .ok : .error,
            message: snapshot.summary
        )

        return (snapshot: snapshot, diagnostic: diagnostic)
    }

    private nonisolated static func rolloutStatusEntry(
        for record: CodexThreadRecord,
        cache: inout [String: RolloutCacheEntry]
    ) -> RolloutCacheEntry {
        let rolloutURL = URL(fileURLWithPath: record.rolloutPath)
        let signature = rolloutSignature(for: rolloutURL)

        if let cached = cache[record.rolloutPath], cached.signature == signature {
            return cached
        }

        let entry: RolloutCacheEntry
        do {
            entry = RolloutCacheEntry(
                signature: signature,
                status: try CodexRolloutParser.parse(fileURL: rolloutURL),
                parseSuccess: true
            )
        } catch {
            entry = RolloutCacheEntry(
                signature: signature,
                status: CodexRolloutStatus(
                    state: .failed,
                    summary: error.localizedDescription,
                    matchedEvent: "parse_error"
                ),
                parseSuccess: false
            )
        }

        cache[record.rolloutPath] = entry
        return entry
    }

    private nonisolated static func rolloutSignature(for url: URL) -> RolloutSignature {
        let values = try? url.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey])
        return RolloutSignature(
            modifiedAt: values?.contentModificationDate,
            fileSize: values?.fileSize
        )
    }

    private nonisolated static func bestEntry(_ entries: [CodexStatusEntry]) -> CodexStatusEntry? {
        guard let newest = entries.map(\.activityAt).max() else {
            return nil
        }

        let currentWindowEntries = entries.filter {
            newest.timeIntervalSince($0.activityAt) <= activeTaskLookbackWindow
        }
        let candidates = currentWindowEntries.isEmpty ? entries : currentWindowEntries

        return candidates.max { lhs, rhs in
            let lhsSnapshot = snapshotFromRecord(lhs.record, status: lhs.status)
            let rhsSnapshot = snapshotFromRecord(rhs.record, status: rhs.status)
            if lhsSnapshot.state.priority != rhsSnapshot.state.priority {
                return lhsSnapshot.state.priority < rhsSnapshot.state.priority
            }
            if lhs.activityAt != rhs.activityAt {
                return lhs.activityAt < rhs.activityAt
            }
            return lhs.record.recencyAt < rhs.record.recencyAt
        }
    }

    private nonisolated static let activeTaskLookbackWindow: TimeInterval = 30 * 60

    private nonisolated static func activityDate(for record: CodexThreadRecord, signature: RolloutSignature) -> Date {
        guard let modifiedAt = signature.modifiedAt else {
            return record.recencyAt
        }
        return max(record.recencyAt, modifiedAt)
    }

    private nonisolated static func snapshotFromRecord(_ record: CodexThreadRecord, status: CodexRolloutStatus) -> NormalizedSessionSnapshot {
        let rolloutURL = URL(fileURLWithPath: record.rolloutPath)
        return NormalizedSessionSnapshot(
            id: record.id,
            title: record.title,
            state: status.state,
            updatedAt: fileModificationDate(rolloutURL) ?? record.updatedAt,
            sourceApp: "codex",
            projectPath: record.cwd,
            activeLanguage: status.activeLanguage,
            activeTool: status.activeTool,
            activeCommand: status.activeCommand,
            lastPlaintextOutput: status.lastPlaintextOutput,
            lastToolCallSummary: status.lastToolCallSummary,
            responseRequirement: status.responseRequirement,
            summary: status.summary ?? (record.preview.isEmpty ? nil : record.preview)
        )
    }

    nonisolated static func localizedStatusText(for state: NormalizedPetState, language: AppLanguage) -> String {
        switch state {
        case .idle:
            return Localizer.text(.idle, language: language)
        case .running:
            return Localizer.text(.running, language: language)
        case .waiting:
            return Localizer.text(.waiting, language: language)
        case .failed:
            return Localizer.text(.failed, language: language)
        case .review:
            return Localizer.text(.review, language: language)
        case .waving, .jumping:
            return Localizer.text(.running, language: language)
        case .draggingLeft, .draggingRight:
            return Localizer.text(.running, language: language)
        }
    }

    private nonisolated static func fileModificationDate(_ url: URL) -> Date? {
        let values = try? url.resourceValues(forKeys: [.contentModificationDateKey])
        return values?.contentModificationDate
    }
}

private struct RolloutSignature: Equatable, Sendable {
    var modifiedAt: Date?
    var fileSize: Int?
}

private struct RolloutCacheEntry: Sendable {
    var signature: RolloutSignature
    var status: CodexRolloutStatus
    var parseSuccess: Bool
}

private struct CodexStatusEntry: Sendable {
    var record: CodexThreadRecord
    var status: CodexRolloutStatus
    var parseSuccess: Bool
    var activityAt: Date
}
