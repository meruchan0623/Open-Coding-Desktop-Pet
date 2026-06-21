import Foundation
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("CommandClassifier")
struct CommandClassifierTests {
    @Test("classifies common build and test commands")
    func classifiesCommands() {
        let classifier = CommandClassifier()
        #expect(classifier.classify("swift test") == .testing)
        #expect(classifier.classify("npm run build") == .building)
        #expect(classifier.classify("pnpm install") == .installing)
        #expect(classifier.classify("git push --force") == .remoteRisk)
        #expect(classifier.classify("ssh prod-box") == .remoteRisk)
        #expect(classifier.classify("eslint .") == .linting)
        #expect(classifier.classify("git status") == .gitReviewing)
        #expect(classifier.classify("git push origin main") == .shipping)
        #expect(classifier.classify("kubectl delete pod api") == .remoteRisk)
        #expect(classifier.classify("npm publish") == .shipping)
        #expect(classifier.classify("cargo test") == .testing)
        #expect(classifier.classify("ruff check .") == .linting)
    }
}

@Suite("ShellIntegrationAdapter")
struct ShellIntegrationAdapterTests {
    @Test("parses started shell command into interaction event")
    func parsesStartedCommand() {
        let adapter = ShellIntegrationAdapter()
        let event = adapter.parse(line: """
        {"source":"shell","sessionId":"s1","cwd":"/tmp/project","command":"swift test","phase":"started","startedAt":"2026-06-19T00:00:00Z"}
        """)

        #expect(event?.source == .terminal)
        #expect(event?.activity == .testing)
        #expect(event?.phase == .started)
        #expect(event?.projectPath == "/tmp/project")
        #expect(event?.commandSummary == "swift test")
    }

    @Test("finished nonzero shell command maps to failed")
    func parsesFailedCommand() {
        let adapter = ShellIntegrationAdapter()
        let event = adapter.parse(line: """
        {"source":"shell","sessionId":"s1","cwd":"/tmp/project","command":"npm run build","phase":"finished","finishedAt":"2026-06-19T00:00:01Z","exitCode":1}
        """)

        #expect(event?.activity == .building)
        #expect(event?.phase == .failed)
    }

    @Test("invalid shell event lines are ignored")
    func ignoresInvalidLines() {
        #expect(ShellIntegrationAdapter().parse(line: "not-json") == nil)
    }

    @Test("redacts sensitive command arguments")
    func redactsSensitiveArguments() {
        let adapter = ShellIntegrationAdapter()
        let event = adapter.parse(line: """
        {"source":"shell","sessionId":"s1","cwd":"/tmp/project","command":"deploy --token abc password=hunter2","phase":"started","startedAt":"2026-06-19T00:00:00Z"}
        """)

        #expect(event?.commandSummary?.contains("abc") == false)
        #expect(event?.commandSummary?.contains("hunter2") == false)
        #expect(event?.commandSummary?.contains("<redacted>") == true)
    }

    @Test("reads recent shell events as normalized snapshots")
    func readsRecentShellEventsAsSnapshots() throws {
        let root = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let logURL = root.appendingPathComponent("events.jsonl")
        try """
        {"source":"shell","sessionId":"s1","cwd":"/tmp/project","command":"swift test","phase":"started","startedAt":"2026-06-19T00:00:00Z"}
        {"source":"shell","sessionId":"s1","cwd":"/tmp/project","command":"swift test","phase":"finished","finishedAt":"2026-06-19T00:00:02Z","exitCode":0}

        """.write(to: logURL, atomically: true, encoding: .utf8)

        let snapshots = try ShellIntegrationAdapter(eventLogURL: logURL).recentSnapshots(limit: 5)

        #expect(snapshots.count == 1)
        #expect(snapshots.first?.sourceApp == "terminal")
        #expect(snapshots.first?.state == .jumping)
        #expect(snapshots.first?.summary == "completed: swift test")
        #expect(snapshots.first?.activeCommand == "swift test")
        #expect(snapshots.first?.dismissalKey == "terminal-session:s1")
    }

    @Test("finished shell command replaces stale running event for same identity")
    func finishedCommandReplacesStartedCommandForSameIdentity() throws {
        let root = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let logURL = root.appendingPathComponent("events.jsonl")
        try """
        {"source":"shell","sessionId":"s1","cwd":"/tmp/project","command":"swift test","phase":"started","startedAt":"2026-06-19T00:00:00Z"}
        {"source":"shell","sessionId":"s1","cwd":"/tmp/project","command":"swift test","phase":"finished","finishedAt":"2026-06-19T00:00:02Z","exitCode":0}
        {"source":"shell","sessionId":"s2","cwd":"/tmp/project","command":"swift build","phase":"started","startedAt":"2026-06-19T00:00:03Z"}

        """.write(to: logURL, atomically: true, encoding: .utf8)

        let snapshots = try ShellIntegrationAdapter(eventLogURL: logURL).recentSnapshots(limit: 5)

        #expect(snapshots.map(\.activeCommand) == ["swift test", "swift build"])
        #expect(snapshots.map(\.state) == [.jumping, .running])
    }

    @Test("terminal snapshots share dismissal key by shell session")
    func terminalSnapshotsShareDismissalKeyByShellSession() throws {
        let root = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let logURL = root.appendingPathComponent("events.jsonl")
        try """
        {"source":"shell","sessionId":"s1","cwd":"/tmp/project","command":"nvim","phase":"started","startedAt":"2026-06-19T00:00:00Z"}
        {"source":"shell","sessionId":"s1","cwd":"/tmp/project","command":"top","phase":"started","startedAt":"2026-06-19T00:00:01Z"}
        {"source":"shell","sessionId":"s2","cwd":"/tmp/project","command":"top","phase":"started","startedAt":"2026-06-19T00:00:02Z"}

        """.write(to: logURL, atomically: true, encoding: .utf8)

        let snapshots = try ShellIntegrationAdapter(eventLogURL: logURL).recentSnapshots(limit: 5)

        #expect(snapshots.map(\.activeCommand) == ["nvim", "top", "top"])
        #expect(snapshots.map(\.dismissalKey) == [
            "terminal-session:s1",
            "terminal-session:s1",
            "terminal-session:s2"
        ])
    }

    @Test("limits shell event reads to the recent log tail")
    func readsOnlyRecentShellEventTail() throws {
        let root = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let logURL = root.appendingPathComponent("events.jsonl")
        let oldLine = """
        {"source":"shell","sessionId":"s0","cwd":"/tmp/project","command":"swift test","phase":"started","startedAt":"2026-06-19T00:00:00Z"}
        """
        let recentLine = """
        {"source":"shell","sessionId":"s1","cwd":"/tmp/project","command":"npm run build","phase":"finished","finishedAt":"2026-06-19T00:00:02Z","exitCode":0}
        """
        try Array(repeating: oldLine, count: 50)
            .joined(separator: "\n")
            .appending("\n")
            .appending(recentLine)
            .appending("\n")
            .write(to: logURL, atomically: true, encoding: .utf8)

        let events = try ShellIntegrationAdapter(eventLogURL: logURL)
            .readEvents(maxBytes: recentLine.utf8.count + 8)

        #expect(events.count == 1)
        #expect(events.first?.commandSummary == "npm run build")
    }

    @Test("recent shell snapshots mark repeated failures and recovery")
    func recentSnapshotsMarkFailureMemory() throws {
        let root = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let logURL = root.appendingPathComponent("events.jsonl")
        try """
        {"source":"shell","sessionId":"s1","cwd":"/tmp/project","command":"swift test","phase":"finished","finishedAt":"2026-06-19T00:00:00Z","exitCode":1}
        {"source":"shell","sessionId":"s1","cwd":"/tmp/project","command":"swift test","phase":"finished","finishedAt":"2026-06-19T00:00:02Z","exitCode":1}
        {"source":"shell","sessionId":"s1","cwd":"/tmp/project","command":"swift test","phase":"finished","finishedAt":"2026-06-19T00:00:04Z","exitCode":0}

        """.write(to: logURL, atomically: true, encoding: .utf8)

        let snapshots = try ShellIntegrationAdapter(eventLogURL: logURL).recentSnapshots(limit: 5)

        #expect(snapshots[0].state == .failed)
        #expect(snapshots[1].state == .failed)
        #expect(snapshots[1].summary == "failed 2x: swift test")
        #expect(snapshots[2].state == .jumping)
        #expect(snapshots[2].summary == "recovered after 2x: swift test")
    }
}
