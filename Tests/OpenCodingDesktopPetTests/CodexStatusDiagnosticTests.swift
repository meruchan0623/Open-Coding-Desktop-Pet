import Foundation
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("CodexStatusDiagnostic")
struct CodexStatusDiagnosticTests {
    @Test("database missing is unavailable idle, not failed")
    func databaseMissingDiagnostic() {
        let diagnostic = CodexStatusDiagnostic(
            codexHome: URL(fileURLWithPath: "/tmp/missing", isDirectory: true),
            databasePath: nil,
            activeThreadID: nil,
            activeThreadTitle: nil,
            rolloutPath: nil,
            matchedEvent: nil,
            state: .idle,
            status: .unavailable,
            message: "Codex state database not found"
        )

        #expect(diagnostic.state == .idle)
        #expect(diagnostic.status == .unavailable)
    }

    @MainActor
    @Test("adapter emits unavailable snapshot and diagnostic when database is missing")
    func adapterEmitsUnavailableWhenDatabaseMissing() async throws {
        let codexHome = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: codexHome) }

        let adapter = CodexStatusAdapter(codexHome: codexHome, pollInterval: 0.01)
        var snapshots = adapter.snapshots.makeAsyncIterator()
        var diagnostics = adapter.diagnostics.makeAsyncIterator()

        try await adapter.start()

        let snapshot = try #require(await snapshots.next())
        let diagnostic = try #require(await diagnostics.next())

        await adapter.stop()

        #expect(snapshot.id == "codex-unavailable")
        #expect(snapshot.state == .idle)
        #expect(snapshot.summary == "Codex state database not found")
        #expect(diagnostic.status == .unavailable)
        #expect(diagnostic.state == .idle)
        #expect(diagnostic.message == "Codex state database not found")
    }

    @MainActor
    @Test("parse errors do not outrank successful rollout statuses")
    func parseErrorDoesNotOutrankSuccessfulRolloutStatus() throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let runningRollout = root.appendingPathComponent("running.jsonl")
        try """
        {"type":"event_msg","payload":{"type":"task_started","message":"started"}}
        """.write(to: runningRollout, atomically: true, encoding: .utf8)

        let missingRollout = root.appendingPathComponent("missing.jsonl")
        let records = [
            CodexThreadRecord(
                id: "broken",
                rolloutPath: missingRollout.path,
                title: "Broken",
                cwd: root.path,
                updatedAt: Date(timeIntervalSince1970: 2)
            ),
            CodexThreadRecord(
                id: "running",
                rolloutPath: runningRollout.path,
                title: "Running",
                cwd: root.path,
                updatedAt: Date(timeIntervalSince1970: 1)
            )
        ]

        let result = try #require(CodexStatusAdapter.bestSnapshot(
            records: records,
            codexHome: root,
            databasePath: root.appendingPathComponent("state_5.sqlite").path
        ))

        #expect(result.snapshot.id == "running")
        #expect(result.snapshot.state == .running)
        #expect(result.diagnostic.status == .ok)
        #expect(result.diagnostic.matchedEvent == "task_started")
    }

    @MainActor
    @Test("latest thread outranks stale higher priority rollout")
    func latestThreadOutranksStaleHigherPriorityRollout() throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let staleRollout = root.appendingPathComponent("stale-waiting.jsonl")
        try """
        {"type":"event_msg","payload":{"type":"waiting_on_user_input","message":"old approval"}}
        """.write(to: staleRollout, atomically: true, encoding: .utf8)

        let currentRollout = root.appendingPathComponent("current-idle.jsonl")
        try """
        {"type":"event_msg","payload":{"type":"task_complete","message":"current visible thread"}}
        """.write(to: currentRollout, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes(
            [.modificationDate: Date(timeIntervalSince1970: 1)],
            ofItemAtPath: staleRollout.path
        )
        try FileManager.default.setAttributes(
            [.modificationDate: Date(timeIntervalSince1970: 2_000)],
            ofItemAtPath: currentRollout.path
        )

        let records = [
            CodexThreadRecord(
                id: "stale",
                rolloutPath: staleRollout.path,
                title: "Stale waiting thread",
                cwd: root.path,
                updatedAt: Date(timeIntervalSince1970: 1),
                recencyAt: Date(timeIntervalSince1970: 1)
            ),
            CodexThreadRecord(
                id: "current",
                rolloutPath: currentRollout.path,
                title: "Current conversation",
                cwd: root.path,
                updatedAt: Date(timeIntervalSince1970: 2_000),
                recencyAt: Date(timeIntervalSince1970: 2_000)
            )
        ]

        let result = try #require(CodexStatusAdapter.bestSnapshot(
            records: records,
            codexHome: root,
            databasePath: root.appendingPathComponent("state_5.sqlite").path
        ))

        #expect(result.snapshot.id == "current")
        #expect(result.snapshot.title == "Current conversation")
        #expect(result.snapshot.state == .jumping)
        #expect(result.diagnostic.activeThreadID == "current")
    }

    @MainActor
    @Test("recent active thread can outrank newest idle thread")
    func recentActiveThreadCanOutrankNewestIdleThread() throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let activeRollout = root.appendingPathComponent("active.jsonl")
        try """
        {"type":"event_msg","payload":{"type":"task_started","message":"running tests"}}
        """.write(to: activeRollout, atomically: true, encoding: .utf8)

        let newestRollout = root.appendingPathComponent("newest-idle.jsonl")
        try """
        {"type":"event_msg","payload":{"type":"task_complete","message":"opened newer thread"}}
        """.write(to: newestRollout, atomically: true, encoding: .utf8)

        let records = [
            CodexThreadRecord(
                id: "active",
                rolloutPath: activeRollout.path,
                title: "Active worker",
                cwd: root.path,
                updatedAt: Date(timeIntervalSince1970: 1_700),
                recencyAt: Date(timeIntervalSince1970: 1_700)
            ),
            CodexThreadRecord(
                id: "newest",
                rolloutPath: newestRollout.path,
                title: "Newest idle",
                cwd: root.path,
                updatedAt: Date(timeIntervalSince1970: 2_000),
                recencyAt: Date(timeIntervalSince1970: 2_000)
            )
        ]

        let result = try #require(CodexStatusAdapter.bestSnapshot(
            records: records,
            codexHome: root,
            databasePath: root.appendingPathComponent("state_5.sqlite").path
        ))

        #expect(result.snapshot.id == "active")
        #expect(result.snapshot.state == .running)
        #expect(result.diagnostic.activeThreadTitle == "Active worker")
    }

    @MainActor
    @Test("fresh active rollout outranks newer idle database recency")
    func freshActiveRolloutOutranksNewerIdleDatabaseRecency() throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let activeRollout = root.appendingPathComponent("active-fresh.jsonl")
        try """
        {"type":"event_msg","payload":{"type":"task_started","message":"running current task"}}
        """.write(to: activeRollout, atomically: true, encoding: .utf8)

        let idleRollout = root.appendingPathComponent("idle-newer-db.jsonl")
        try """
        {"type":"event_msg","payload":{"type":"task_complete","message":"older visible thread"}}
        """.write(to: idleRollout, atomically: true, encoding: .utf8)

        try FileManager.default.setAttributes(
            [.modificationDate: Date(timeIntervalSince1970: 2_400)],
            ofItemAtPath: activeRollout.path
        )
        try FileManager.default.setAttributes(
            [.modificationDate: Date(timeIntervalSince1970: 1_200)],
            ofItemAtPath: idleRollout.path
        )

        let records = [
            CodexThreadRecord(
                id: "active",
                rolloutPath: activeRollout.path,
                title: "Active rollout",
                cwd: root.path,
                updatedAt: Date(timeIntervalSince1970: 1_000),
                recencyAt: Date(timeIntervalSince1970: 1_000)
            ),
            CodexThreadRecord(
                id: "idle",
                rolloutPath: idleRollout.path,
                title: "Idle database winner",
                cwd: root.path,
                updatedAt: Date(timeIntervalSince1970: 2_000),
                recencyAt: Date(timeIntervalSince1970: 2_000)
            )
        ]

        let result = try #require(CodexStatusAdapter.bestSnapshot(
            records: records,
            codexHome: root,
            databasePath: root.appendingPathComponent("state_5.sqlite").path
        ))

        #expect(result.snapshot.id == "active")
        #expect(result.snapshot.state == .running)
        #expect(result.snapshot.updatedAt == Date(timeIntervalSince1970: 2_400))
    }

    private func temporaryDirectory() throws -> URL {
        let url = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
