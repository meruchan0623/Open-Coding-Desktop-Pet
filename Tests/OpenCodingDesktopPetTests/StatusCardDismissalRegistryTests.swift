import Foundation
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("StatusCardDismissalRegistry")
struct StatusCardDismissalRegistryTests {
    @Test("filters terminal session cards without hiding other sessions or codex")
    func filtersTerminalSessionCardsWithoutHidingOtherSources() {
        let now = Date(timeIntervalSince1970: 1_000)
        let presentation = PetStatusPresentation(
            visualState: .running,
            title: "运行中",
            activityCards: [
                card(id: "terminal-1", dismissalKey: "terminal-session:s1", now: now),
                card(id: "terminal-2", dismissalKey: "terminal-session:s1", now: now),
                card(id: "terminal-3", dismissalKey: "terminal-session:s2", now: now),
                card(id: "codex-1", sourceApp: "codex", dismissalKey: "codex-1", now: now)
            ]
        )
        var registry = StatusCardDismissalRegistry()

        registry.hide("terminal-session:s1")
        let filtered = registry.filteredPresentation(presentation)

        #expect(filtered.activityCards.map(\.id) == ["terminal-3", "codex-1"])
        #expect(registry.hiddenCount == 1)

        registry.restoreAll()
        let restored = registry.filteredPresentation(presentation)
        #expect(restored.activityCards.map(\.id) == ["terminal-1", "terminal-2", "terminal-3", "codex-1"])
        #expect(registry.hiddenCount == 0)
    }

    private func card(
        id: String,
        sourceApp: String = "terminal",
        dismissalKey: String,
        now: Date
    ) -> PetActivityCard {
        PetActivityCard(
            id: id,
            title: id,
            state: .running,
            sourceApp: sourceApp,
            severity: .normal,
            updatedAt: now,
            statusKind: .loading,
            dismissalKey: dismissalKey
        )
    }
}
