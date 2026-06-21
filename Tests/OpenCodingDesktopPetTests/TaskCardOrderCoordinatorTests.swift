import Foundation
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("TaskCardOrderCoordinator")
struct TaskCardOrderCoordinatorTests {
    @Test("cards keep their existing order inside the reorder interval")
    func cardsKeepExistingOrderInsideReorderInterval() {
        let now = Date(timeIntervalSince1970: 1_000)
        let coordinator = TaskCardOrderCoordinator(reorderInterval: 30)

        _ = coordinator.orderedCards([
            card("running", .running, now),
            card("failed", .failed, now.addingTimeInterval(-1))
        ], now: now)

        let ordered = coordinator.orderedCards([
            card("failed", .failed, now.addingTimeInterval(5)),
            card("running", .running, now.addingTimeInterval(4))
        ], now: now.addingTimeInterval(10))

        #expect(ordered.map(\.id) == ["failed", "running"])
    }

    @Test("cards reorder after the reorder interval elapses")
    func cardsReorderAfterInterval() {
        let now = Date(timeIntervalSince1970: 1_000)
        let coordinator = TaskCardOrderCoordinator(reorderInterval: 30)

        _ = coordinator.orderedCards([
            card("running", .running, now),
            card("failed", .failed, now.addingTimeInterval(-1))
        ], now: now)

        let ordered = coordinator.orderedCards([
            card("failed", .failed, now.addingTimeInterval(35)),
            card("running", .running, now.addingTimeInterval(34))
        ], now: now.addingTimeInterval(31))

        #expect(ordered.map(\.id) == ["failed", "running"])
    }

    @Test("new cards append during the stable interval")
    func newCardsAppendDuringStableInterval() {
        let now = Date(timeIntervalSince1970: 1_000)
        let coordinator = TaskCardOrderCoordinator(reorderInterval: 30)

        _ = coordinator.orderedCards([
            card("running", .running, now)
        ], now: now)

        let ordered = coordinator.orderedCards([
            card("waiting", .waiting, now.addingTimeInterval(4)),
            card("running", .running, now.addingTimeInterval(3))
        ], now: now.addingTimeInterval(5))

        #expect(ordered.map(\.id) == ["waiting", "running"])
    }

    @Test("new user reply cards promote immediately inside the stable interval")
    func newUserReplyCardsPromoteImmediatelyInsideStableInterval() {
        let now = Date(timeIntervalSince1970: 1_000)
        let coordinator = TaskCardOrderCoordinator(reorderInterval: 30)

        _ = coordinator.orderedCards([
            card("running", .running, now)
        ], now: now)

        let ordered = coordinator.orderedCards([
            card("reply", .waiting, now.addingTimeInterval(5), responseRequirement: .needsReply),
            card("running", .running, now.addingTimeInterval(4))
        ], now: now.addingTimeInterval(5))

        #expect(ordered.map(\.id) == ["reply", "running"])
    }

    @Test("missing cards are pruned from the stable order")
    func missingCardsArePruned() {
        let now = Date(timeIntervalSince1970: 1_000)
        let coordinator = TaskCardOrderCoordinator(reorderInterval: 30)

        _ = coordinator.orderedCards([
            card("running", .running, now),
            card("failed", .failed, now)
        ], now: now)

        let ordered = coordinator.orderedCards([
            card("failed", .failed, now.addingTimeInterval(4))
        ], now: now.addingTimeInterval(5))

        #expect(ordered.map(\.id) == ["failed"])
    }

    private func card(
        _ id: String,
        _ state: NormalizedPetState,
        _ updatedAt: Date,
        responseRequirement: UserResponseRequirement = .none
    ) -> PetActivityCard {
        let severity: PetStatusSeverity
        let statusKind: PetActivityCardStatusKind
        switch state {
        case .failed:
            severity = .critical
            statusKind = .critical
        case .waiting:
            severity = .warning
            statusKind = .warning
        case .running:
            severity = .normal
            statusKind = .loading
        default:
            severity = .normal
            statusKind = .idle
        }

        return PetActivityCard(
            id: id,
            title: id,
            state: state,
            sourceApp: "codex",
            responseRequirement: responseRequirement,
            severity: severity,
            updatedAt: updatedAt,
            statusKind: statusKind
        )
    }
}
