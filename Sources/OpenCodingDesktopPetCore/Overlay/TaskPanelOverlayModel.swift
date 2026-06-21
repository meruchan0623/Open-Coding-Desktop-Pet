import Foundation

public struct TaskPanelOverlayModel: Equatable, Sendable {
    public var cards: [TaskPanelCardModel]
    public var isCollapsed: Bool
    public var visualState: NormalizedPetState

    public init(
        cards: [TaskPanelCardModel],
        isCollapsed: Bool,
        visualState: NormalizedPetState
    ) {
        self.cards = cards
        self.isCollapsed = isCollapsed
        self.visualState = visualState
    }

    public init(
        presentation: PetStatusPresentation,
        isCollapsed: Bool,
        maxCards: Int = 4,
        language: AppLanguage = .zhHans,
        now: Date = Date()
    ) {
        if presentation.visualState == .idle, !presentation.isLoading, presentation.activityCards.isEmpty {
            self.cards = []
            self.isCollapsed = isCollapsed
            self.visualState = .idle
            return
        }
        let sourceCards = presentation.activityCards.isEmpty
            ? [
                Self.fallbackCard(
                    for: presentation,
                    language: language,
                    now: now
                )
            ]
            : presentation.activityCards

        let visibleCards = Self.visibleSourceCards(sourceCards, maxCards: maxCards)
        let primaryAttentionCardID = visibleCards.first { card in
            card.severity == .warning || card.severity == .critical
        }?.id
        self.cards = visibleCards.enumerated().map { index, card in
            if Self.isReadyFallbackCard(card) {
                return TaskPanelCardModel(
                    id: card.id,
                    dismissalKey: card.dismissalKey,
                    title: card.title,
                    detail: card.detail,
                    statusKind: card.statusKind,
                    severity: card.severity,
                    displayMode: .quiet,
                    metadataText: nil,
                    statusAccessoryText: nil
                )
            }
            let displayMode = Self.displayMode(for: card, visibleIndex: index)
            return TaskPanelCardModel(
                card: card,
                language: language,
                now: now,
                displayMode: displayMode,
                actionText: Self.actionText(
                    for: card,
                    presentation: presentation,
                    primaryAttentionCardID: primaryAttentionCardID
                )
            )
        }
        if let overflowCard = Self.overflowCard(
            hiddenCount: sourceCards.count - visibleCards.count,
            language: language
        ) {
            self.cards.append(overflowCard)
        }
        self.isCollapsed = isCollapsed
        self.visualState = presentation.visualState
    }

    private static func visibleSourceCards(
        _ sourceCards: [PetActivityCard],
        maxCards: Int
    ) -> [PetActivityCard] {
        guard maxCards > 0 else { return [] }
        guard sourceCards.count > maxCards else {
            return Array(sourceCards.prefix(maxCards))
        }

        let visibleLimit = max(0, maxCards - 1)
        guard visibleLimit > 0 else { return [] }

        var selected: [PetActivityCard] = []
        for card in sourceCards where isAttentionCard(card) {
            guard selected.count < visibleLimit else { break }
            selected.append(card)
        }

        for card in sourceCards where !selected.contains(where: { $0.id == card.id }) {
            guard selected.count < visibleLimit else { break }
            selected.append(card)
        }

        return selected
    }

    private static func isAttentionCard(_ card: PetActivityCard) -> Bool {
        card.responseRequirement != .none
            || card.severity == .critical
            || card.statusKind == .critical
            || card.severity == .warning
            || card.statusKind == .warning
            || card.state == .waiting
    }

    private static func overflowCard(
        hiddenCount: Int,
        language: AppLanguage
    ) -> TaskPanelCardModel? {
        guard hiddenCount > 0 else { return nil }
        let title = language == .zhHans
            ? "还有 \(hiddenCount) 条状态"
            : "\(hiddenCount) more status updates"
        let detail = language == .zhHans
            ? "打开状态菜单查看更多"
            : "Open the status menu for more"
        return TaskPanelCardModel(
            id: "status-overflow",
            title: title,
            detail: detail,
            statusKind: .idle,
            severity: .normal,
            displayMode: .quiet,
            metadataText: nil,
            statusAccessoryText: nil,
            accessibilityLabel: [title, detail].joined(separator: language == .zhHans ? "，" : ", ")
        )
    }

    private static func fallbackCard(
        for presentation: PetStatusPresentation,
        language: AppLanguage,
        now: Date
    ) -> PetActivityCard {
        if presentation.visualState == .idle, !presentation.isLoading {
            return PetActivityCard(
                id: "presentation-fallback",
                title: language == .zhHans ? "AI提示-功能" : "AI Prompts",
                state: .jumping,
                sourceApp: "open-coding-pet",
                detail: language == .zhHans ? "就绪" : "Ready",
                severity: .normal,
                updatedAt: now,
                statusKind: .complete
            )
        }

        return PetActivityCard(
            id: "presentation-fallback",
            title: presentation.bannerTitle,
            state: presentation.visualState,
            sourceApp: "open-coding-pet",
            detail: presentation.bannerDetail,
            severity: presentation.severity,
            updatedAt: now,
            statusKind: presentation.isLoading ? .loading : .idle
        )
    }

    private static func actionText(
        for card: PetActivityCard,
        presentation: PetStatusPresentation,
        primaryAttentionCardID: String?
    ) -> String? {
        guard card.id == primaryAttentionCardID else {
            return nil
        }
        guard card.severity == .critical || card.statusKind == .critical else {
            return nil
        }
        return presentation.suggestedAction
    }

    private static func displayMode(
        for card: PetActivityCard,
        visibleIndex: Int
    ) -> TaskPanelCardModel.DisplayMode {
        guard !isAttentionCard(card), visibleIndex > 0 else {
            return .standard
        }
        return .quiet
    }

    private static func isReadyFallbackCard(_ card: PetActivityCard) -> Bool {
        card.id == "presentation-fallback"
            && card.statusKind == .complete
            && card.severity == .normal
    }
}

public struct TaskPanelCardModel: Equatable, Sendable {
    public enum DisplayMode: Equatable, Sendable {
        case standard
        case quiet
    }

    public var id: String
    public var dismissalKey: String
    public var title: String
    public var detail: String?
    public var statusKind: PetActivityCardStatusKind
    public var severity: PetStatusSeverity
    public var displayMode: DisplayMode
    public var metadataText: String?
    public var statusAccessoryText: String?
    public var actionText: String?
    public var isUserPrompt: Bool
    public var promptText: String?
    public var accessibilityLabel: String

    public init(
        id: String,
        dismissalKey: String? = nil,
        title: String,
        detail: String?,
        statusKind: PetActivityCardStatusKind,
        severity: PetStatusSeverity,
        displayMode: DisplayMode = .standard,
        metadataText: String? = nil,
        statusAccessoryText: String? = nil,
        actionText: String? = nil,
        isUserPrompt: Bool = false,
        promptText: String? = nil,
        accessibilityLabel: String? = nil
    ) {
        self.id = id
        self.dismissalKey = dismissalKey ?? id
        self.title = Self.compactDisplayText(title, limit: 72) ?? title
        self.detail = Self.compactDisplayText(detail, limit: 320)
        self.statusKind = statusKind
        self.severity = severity
        self.displayMode = displayMode
        self.metadataText = metadataText
        self.statusAccessoryText = statusAccessoryText
        self.actionText = actionText
        self.isUserPrompt = isUserPrompt
        self.promptText = Self.compactDisplayText(promptText, limit: 320)
        self.accessibilityLabel = accessibilityLabel ?? [self.title, self.promptText ?? self.detail].compactMap { value in
            guard let value, !value.isEmpty else { return nil }
            return value
        }.joined(separator: ", ")
    }

    public init(
        card: PetActivityCard,
        language: AppLanguage = .zhHans,
        now: Date = Date(),
        displayMode: DisplayMode = .standard,
        actionText: String? = nil
    ) {
        let statusText = Self.localizedStatusText(
            kind: card.statusKind,
            severity: card.severity,
            language: language
        )
        let ageText = Self.localizedAgeText(from: card.updatedAt, now: now, language: language)
        let sourceText = Self.localizedSourceText(card.sourceApp)
        let metadataText: String?
        let statusAccessoryText: String?
        if card.statusKind == .complete {
            metadataText = nil
            statusAccessoryText = nil
        } else if card.statusKind == .loading && card.severity == .normal {
            metadataText = nil
            statusAccessoryText = [sourceText, statusText, ageText]
                .filter { !$0.isEmpty }
                .joined(separator: " · ")
        } else {
            metadataText = [sourceText, statusText, ageText]
                .filter { !$0.isEmpty }
                .joined(separator: " · ")
            statusAccessoryText = Self.shouldShowStatusAccessory(for: card)
                ? Self.attentionAccessoryText(
                    for: card,
                    statusText: statusText,
                    ageText: ageText,
                    language: language
                )
                : nil
        }
        let accessibilitySeparator = language == .zhHans ? "，" : ", "
        let isUserPrompt = Self.isUserPrompt(card)
        let promptText = isUserPrompt
            ? Self.localizedPromptText(detail: card.detail ?? card.title, language: language)
            : nil
        let detailOrPromptText = card.detail ?? promptText
        self.init(
            id: card.id,
            dismissalKey: card.dismissalKey,
            title: card.title,
            detail: card.detail,
            statusKind: card.statusKind,
            severity: card.severity,
            displayMode: displayMode,
                metadataText: metadataText,
                statusAccessoryText: statusAccessoryText,
                actionText: actionText,
                isUserPrompt: isUserPrompt,
                promptText: promptText,
                accessibilityLabel: (
                    card.statusKind == .complete
                        ? [
                            Self.compactDisplayText(card.title, limit: 72),
                            detailOrPromptText,
                            actionText
                        ]
                        : [
                            Self.compactDisplayText(card.title, limit: 72),
                            sourceText,
                            statusText,
                            ageText,
                            promptText,
                            actionText
                        ]
                )
                .compactMap { $0 }
                .filter { !$0.isEmpty }
                .joined(separator: accessibilitySeparator)
        )
    }

    private static func localizedStatusText(
        kind: PetActivityCardStatusKind,
        severity: PetStatusSeverity,
        language: AppLanguage
    ) -> String {
        if severity == .critical || kind == .critical {
            return language == .zhHans ? "失败" : "Failed"
        }
        if severity == .warning || kind == .warning {
            return language == .zhHans ? "等待" : "Waiting"
        }

        switch kind {
        case .idle:
            return language == .zhHans ? "就绪" : "Ready"
        case .loading:
            return language == .zhHans ? "运行中" : "Running"
        case .complete:
            return language == .zhHans ? "完成" : "Complete"
        case .warning:
            return language == .zhHans ? "等待" : "Waiting"
        case .critical:
            return language == .zhHans ? "失败" : "Failed"
        }
    }

    private static func localizedAgeText(from updatedAt: Date, now: Date, language: AppLanguage) -> String {
        let elapsed = max(0, Int(now.timeIntervalSince(updatedAt)))
        if elapsed < 60 {
            return language == .zhHans ? "刚刚" : "just now"
        }

        let minutes = elapsed / 60
        if minutes < 60 {
            return language == .zhHans ? "\(minutes) 分钟前" : "\(minutes) min ago"
        }

        let hours = minutes / 60
        if hours < 24 {
            return language == .zhHans ? "\(hours) 小时前" : "\(hours) hr ago"
        }

        let days = hours / 24
        return language == .zhHans ? "\(days) 天前" : "\(days) days ago"
    }

    private static func shouldShowStatusAccessory(for card: PetActivityCard) -> Bool {
        card.severity == .warning
            || card.severity == .critical
            || card.statusKind == .warning
            || card.statusKind == .critical
    }

    private static func attentionAccessoryText(
        for card: PetActivityCard,
        statusText: String,
        ageText: String,
        language: AppLanguage
    ) -> String {
        let label: String
        switch card.responseRequirement {
        case .needsReply:
            label = language == .zhHans ? "需要回复" : "Needs reply"
        case .needsApproval:
            label = language == .zhHans ? "等待确认" : "Needs approval"
        case .none:
            label = statusText
        }

        return [label, ageText]
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
    }

    private static func localizedSourceText(_ sourceApp: String) -> String {
        if sourceApp.lowercased() == "codex" {
            return "Codex"
        }
        if sourceApp.lowercased() == "terminal" {
            return "Terminal"
        }
        return sourceApp
    }

    private static func isUserPrompt(_ card: PetActivityCard) -> Bool {
        card.responseRequirement == .needsReply
            || card.state == .waiting
            || card.statusKind == .warning
            || card.severity == .warning
    }

    private static func localizedPromptText(detail: String, language: AppLanguage) -> String {
        let compact = compactDisplayText(detail, limit: 160) ?? detail
        if language == .zhHans {
            return "需要你处理：\(compact)"
        }
        return "Needs your response: \(compact)"
    }

    private static func compactDisplayText(_ value: String?, limit: Int) -> String? {
        guard let value else { return nil }
        let compact = value
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        guard !compact.isEmpty else { return nil }
        guard compact.count > limit else { return compact }
        return String(compact.prefix(max(1, limit - 1))) + "…"
    }
}
