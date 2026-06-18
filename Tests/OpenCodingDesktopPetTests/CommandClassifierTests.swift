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
        #expect(classifier.classify("eslint .") == .runningCommand)
        #expect(classifier.classify("git status") == .gitReviewing)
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
}
