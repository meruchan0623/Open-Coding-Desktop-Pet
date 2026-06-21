import Foundation

final class TaskCardOrderCoordinator {
    private let reorderInterval: TimeInterval
    private var orderedIDs: [String] = []
    private var lastReorderedAt: Date?

    init(reorderInterval: TimeInterval = 30) {
        self.reorderInterval = reorderInterval
    }

    func orderedCards(_ cards: [PetActivityCard], now: Date = Date()) -> [PetActivityCard] {
        let uniqueCards = cards.uniquedByID()
        let attentionCards = uniqueCards
            .filter(Self.isImmediateAttention)
            .sorted { lhs, rhs in
                let lhsRank = Self.attentionRank(lhs)
                let rhsRank = Self.attentionRank(rhs)
                if lhsRank != rhsRank {
                    return lhsRank > rhsRank
                }
                return lhs.updatedAt > rhs.updatedAt
            }
        let attentionIDs = Set(attentionCards.map(\.id))
        let normalCards = uniqueCards.filter { !attentionIDs.contains($0.id) }

        return attentionCards + orderedNormalCards(normalCards, now: now)
    }

    private func orderedNormalCards(_ cards: [PetActivityCard], now: Date) -> [PetActivityCard] {
        let cardsByID = Dictionary(uniqueKeysWithValues: cards.map { ($0.id, $0) })
        let incomingIDs = cards.map(\.id)
        let incomingIDSet = Set(incomingIDs)

        orderedIDs = orderedIDs.filter { incomingIDSet.contains($0) }

        if orderedIDs.isEmpty {
            orderedIDs = incomingIDs
            lastReorderedAt = now
            return cards
        }

        let shouldReorder = lastReorderedAt.map { now.timeIntervalSince($0) >= reorderInterval } ?? true
        if shouldReorder {
            orderedIDs = incomingIDs
            lastReorderedAt = now
        } else {
            for id in incomingIDs where !orderedIDs.contains(id) {
                orderedIDs.append(id)
            }
        }

        return orderedIDs.compactMap { cardsByID[$0] }
    }

    private static func isImmediateAttention(_ card: PetActivityCard) -> Bool {
        card.responseRequirement != .none
            || card.state == .waiting
            || card.severity == .critical
            || card.statusKind == .critical
    }

    private static func attentionRank(_ card: PetActivityCard) -> Int {
        if card.responseRequirement == .needsReply {
            return 4
        }
        if card.responseRequirement == .needsApproval {
            return 3
        }
        if card.severity == .critical || card.statusKind == .critical {
            return 2
        }
        if card.state == .waiting {
            return 1
        }
        return 0
    }

    func reset() {
        orderedIDs.removeAll()
        lastReorderedAt = nil
    }
}

private extension Array where Element == PetActivityCard {
    func uniquedByID() -> [PetActivityCard] {
        var seen: Set<String> = []
        return filter { card in
            seen.insert(card.id).inserted
        }
    }
}
