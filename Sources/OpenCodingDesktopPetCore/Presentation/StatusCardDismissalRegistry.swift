import Foundation

public struct StatusCardDismissalRegistry: Equatable, Sendable {
    public private(set) var hiddenKeys: Set<String>

    public init(hiddenKeys: Set<String> = []) {
        self.hiddenKeys = hiddenKeys
    }

    public var hiddenCount: Int {
        hiddenKeys.count
    }

    public mutating func hide(_ key: String) {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        hiddenKeys.insert(trimmed)
    }

    public mutating func restoreAll() {
        hiddenKeys.removeAll()
    }

    public mutating func filteredPresentation(_ presentation: PetStatusPresentation) -> PetStatusPresentation {
        let currentKeys = Set(presentation.activityCards.map(\.dismissalKey))
        hiddenKeys = hiddenKeys.intersection(currentKeys)

        var filtered = presentation
        filtered.activityCards = presentation.activityCards.filter { card in
            !hiddenKeys.contains(card.dismissalKey)
        }
        return filtered
    }
}
