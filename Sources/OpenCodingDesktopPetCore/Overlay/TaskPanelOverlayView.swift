import AppKit
import QuartzCore

struct TaskPanelOverlayLayout: Equatable {
    var petContentWidth: CGFloat
    var taskPanelScale: CGFloat

    init(petContentWidth: Double, taskPanelScale: Double) {
        self.petContentWidth = CGFloat(OverlayPreferences.clampedPetContentWidth(petContentWidth))
        self.taskPanelScale = CGFloat(OverlayPreferences.clampedTaskPanelScale(taskPanelScale))
    }

    init(petContentWidth: CGFloat, taskPanelScale: CGFloat) {
        self.init(petContentWidth: Double(petContentWidth), taskPanelScale: Double(taskPanelScale))
    }

    static let `default` = TaskPanelOverlayLayout(
        petContentWidth: OverlayPreferences.defaultPetContentWidth,
        taskPanelScale: OverlayPreferences.defaultTaskPanelScale
    )

    var petContentHeight: CGFloat { petContentWidth * 1.12 }

    var scaleProgress: CGFloat {
        let minScale = CGFloat(OverlayPreferences.minimumTaskPanelScale)
        let maxScale = CGFloat(OverlayPreferences.maximumTaskPanelScale)
        return (taskPanelScale - minScale) / (maxScale - minScale)
    }

    var cardWidth: CGFloat { interpolated(min: 280, max: 500) }
    var collapsedCardHeight: CGFloat { 0 }
    var cardHeightWithoutDetail: CGFloat { interpolated(min: 44, max: 68) }
    var cardHeightWithDetail: CGFloat { interpolated(min: 74, max: 112) }
    var quietCardHeight: CGFloat { interpolated(min: 44, max: 58) }
    var cardCornerRadius: CGFloat { interpolated(min: 8, max: 14) }
    var titleFontSize: CGFloat { interpolated(min: 12, max: 16) }
    var detailFontSize: CGFloat { interpolated(min: 10, max: 13) }
    var metadataFontSize: CGFloat { interpolated(min: 8, max: 10) }
    var actionFontSize: CGFloat { interpolated(min: 9, max: 11) }
    var statusIndicatorSize: CGFloat { interpolated(min: 14, max: 22) }
    var collapseButtonSize: CGFloat { interpolated(min: 26, max: 38) }
    var resizeButtonSize: CGFloat { interpolated(min: 22, max: 30) }
    var stackSpacing: CGFloat { interpolated(min: 5, max: 8) }
    var contentInset: CGFloat { interpolated(min: 8, max: 14) }
    var topPlacementPetTopInset: CGFloat { cardHeightWithDetail + collapseButtonSize + 28 }
    var leftPlacementPetLeading: CGFloat { 12 + cardWidth + 14 }
    var leftPlacementPetTopInset: CGFloat { 112 }
    var petOnlyTopInset: CGFloat { 12 }
    var bottomPlacementPetTopInset: CGFloat { 28 }

    func estimatedWindowSize(
        placement: StatusBubblePlacement,
        isCollapsed: Bool,
        isTaskPanelVisible: Bool = true,
        cards: [TaskPanelCardModel]? = nil,
        visibleCardCount: Int = 1
    ) -> NSSize {
        if !isTaskPanelVisible {
            return NSSize(
                width: petContentWidth + resizeButtonSize / 2 + 24,
                height: petContentHeight + resizeButtonSize / 2 + 24
            )
        }

        let cardHeight = estimatedCardStackHeight(
            cards: cards,
            visibleCardCount: visibleCardCount,
            isCollapsed: isCollapsed
        )
        switch placement {
        case .top, .bottom:
            let width = max(cardWidth + 48, petContentWidth + 88)
            let height = max(
                petContentHeight + cardHeight + collapseButtonSize + 96,
                petContentHeight + 112
            )
            return NSSize(width: width, height: height)
        case .left:
            let width = max(cardWidth + petContentWidth + 88, CGFloat(OverlayPreferences.minimumLeftPlacementWidth))
            let height = max(petContentHeight + 112, cardHeight + collapseButtonSize + 72)
            return NSSize(width: width, height: height)
        }
    }

    func petTopInset(
        placement: StatusBubblePlacement,
        cards: [TaskPanelCardModel]? = nil,
        visibleCardCount: Int,
        isCollapsed: Bool,
        isTaskPanelVisible: Bool = true
    ) -> CGFloat {
        guard isTaskPanelVisible else { return petOnlyTopInset }
        switch placement {
        case .top:
            return max(
                12,
                estimatedCardStackHeight(
                    cards: cards,
                    visibleCardCount: visibleCardCount,
                    isCollapsed: isCollapsed
                ) + 22
            )
        case .left:
            return leftPlacementPetTopInset
        case .bottom:
            return bottomPlacementPetTopInset
        }
    }

    func estimatedCardStackHeight(
        cards: [TaskPanelCardModel]? = nil,
        visibleCardCount: Int,
        isCollapsed: Bool
    ) -> CGFloat {
        guard !isCollapsed else { return 0 }
        if let cards {
            var total: CGFloat = 0
            for card in cards {
                total += card.estimatedHeight(in: self)
            }
            let spacing = max(0, cards.count - 1)
            return total + CGFloat(spacing) * stackSpacing
        }
        let count = max(0, visibleCardCount)
        guard count > 0 else { return 0 }
        return CGFloat(count) * cardHeightWithDetail + CGFloat(count - 1) * stackSpacing
    }

    static func petContentWidthDelta(forMouseDelta delta: NSPoint) -> CGFloat {
        (delta.x - delta.y) / 2
    }

    private func interpolated(min: CGFloat, max: CGFloat) -> CGFloat {
        min + (max - min) * scaleProgress
    }
}

final class TaskPanelOverlayView: NSView {
    let petContentContainer = NSView()
    let resizeButton = RoundIconButtonView(kind: .resize)
    let collapseButton = RoundIconButtonView(kind: .collapse)

    private let cardStack = NSStackView()
    private var cardViews: [TaskPanelCardView] = []
    private var cardHeightConstraints: [String: NSLayoutConstraint] = [:]
    private var cardWidthConstraints: [String: NSLayoutConstraint] = [:]
    private var placement: StatusBubblePlacement = .top
    private var petHorizontalAlignment: PetHorizontalAlignment = .right
    private var isStatusPanelVisible = true
    private var layout = TaskPanelOverlayLayout.default
    private var placementConstraints: [NSLayoutConstraint] = []
    private var topPlacementPetTopConstraint: NSLayoutConstraint?
    private var petWidthConstraint: NSLayoutConstraint?
    private var petAspectConstraint: NSLayoutConstraint?
    private var collapseWidthConstraint: NSLayoutConstraint?
    private var collapseHeightConstraint: NSLayoutConstraint?
    private var resizeWidthConstraint: NSLayoutConstraint?
    private var resizeHeightConstraint: NSLayoutConstraint?
    private var isCollapsed = false
    private var isPointerInside = false
    private var trackingArea: NSTrackingArea?
    private var lastMovedCardIDs: [String] = []
    private var lastInsertedCardIDs: [String] = []
    private var lastRemovedCardIDs: [String] = []
    private var debugFirstCardPointerInside = false
    var onDismissCard: ((String) -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        configure()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func installPetContent(_ content: NSView) {
        petContentContainer.subviews.forEach { $0.removeFromSuperview() }
        petContentContainer.addSubview(content)
        content.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            content.leadingAnchor.constraint(equalTo: petContentContainer.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: petContentContainer.trailingAnchor),
            content.topAnchor.constraint(equalTo: petContentContainer.topAnchor),
            content.bottomAnchor.constraint(equalTo: petContentContainer.bottomAnchor)
        ])
    }

    func update(model: TaskPanelOverlayModel) {
        let collapseChanged = isCollapsed != model.isCollapsed
        isCollapsed = model.isCollapsed
        cardStack.isHidden = model.isCollapsed || !isStatusPanelVisible
        collapseButton.isHidden = !isStatusPanelVisible
        collapseButton.setCollapsed(model.isCollapsed)
        rebuildCards(model.cards, animated: !collapseChanged && isStatusPanelVisible && !model.isCollapsed)
        applyDebugFirstCardPointerState()
        if collapseChanged {
            rebuildPlacementConstraints()
        }
    }

    func setLayout(_ layout: TaskPanelOverlayLayout) {
        guard self.layout != layout else { return }
        let existingCards = cardViews.compactMap(\.model)
        self.layout = layout
        applyLayoutMetrics()
        rebuildPlacementConstraints()
        rebuildCards(existingCards, animated: false)
    }

    func setPlacement(_ placement: StatusBubblePlacement) {
        guard self.placement != placement else { return }
        self.placement = placement
        rebuildPlacementConstraints()
    }

    func setStatusPanelVisible(_ visible: Bool, animated: Bool = true) {
        guard isStatusPanelVisible != visible else { return }
        if !visible && animated {
            lastRemovedCardIDs = cardViews.compactMap(\.model?.id)
            cardViews.forEach { animateCardRemoval($0) }
        }
        isStatusPanelVisible = visible
        cardStack.isHidden = !visible || isCollapsed
        collapseButton.isHidden = !visible
        rebuildPlacementConstraints()
    }

    func setPetHorizontalAlignment(_ alignment: PetHorizontalAlignment) {
        guard petHorizontalAlignment != alignment else { return }
        petHorizontalAlignment = alignment
        rebuildPlacementConstraints()
    }

    var debugCardFrame: NSRect {
        guard !cardStack.isHidden, !cardStack.arrangedSubviews.isEmpty else { return .zero }
        return cardStack.arrangedSubviews
            .map { convert($0.frame, from: cardStack) }
            .reduce(NSRect.null) { $0.union($1) }
    }
    var debugPetFrame: NSRect { petContentContainer.frame }
    var debugResizeButtonFrame: NSRect { resizeButton.frame }
    var debugPetTopLeftInWindow: NSPoint {
        NSPoint(x: debugPetFrame.minX, y: debugPetFrame.maxY)
    }
    var debugResizeHandleCenterInWindow: NSPoint {
        NSPoint(x: debugResizeButtonFrame.midX, y: debugResizeButtonFrame.midY)
    }
    var debugCollapseButtonFrame: NSRect { collapseButton.isHidden ? .zero : collapseButton.frame }
    var debugResizeButtonAlpha: CGFloat { resizeButton.alphaValue }
    var debugCollapseButtonAlpha: CGFloat { collapseButton.alphaValue }
    var debugFirstCardTitleFrame: NSRect {
        guard let cardView = cardViews.first else { return .zero }
        return convert(cardView.debugTitleFrame, from: cardView)
    }
    var debugFirstCardDetailFrame: NSRect {
        guard let cardView = cardViews.first else { return .zero }
        return convert(cardView.debugDetailFrame, from: cardView)
    }
    var debugFirstCardTextFrame: NSRect {
        guard let cardView = cardViews.first else { return .zero }
        return convert(cardView.debugTextFrame, from: cardView)
    }
    var debugFirstCardDetailMaximumNumberOfLines: Int {
        cardViews.first?.debugDetailMaximumNumberOfLines ?? 0
    }
    var debugFirstCardDetailLineBreakMode: NSLineBreakMode {
        cardViews.first?.debugDetailLineBreakMode ?? .byClipping
    }
    var debugFirstCardTitleIsTypewriterAnimating: Bool {
        cardViews.first?.debugTitleIsTypewriterAnimating ?? false
    }
    var debugFirstCardDetailIsTypewriterAnimating: Bool {
        cardViews.first?.debugDetailIsTypewriterAnimating ?? false
    }
    var debugFirstCardTitleAnimationGeneration: Int {
        cardViews.first?.debugTitleAnimationGeneration ?? 0
    }
    var debugFirstCardDetailAnimationGeneration: Int {
        cardViews.first?.debugDetailAnimationGeneration ?? 0
    }
    var debugFirstCardTitleShimmerEnabled: Bool {
        cardViews.first?.debugTitleShimmerEnabled ?? false
    }
    var debugFirstCardDetailShimmerEnabled: Bool {
        cardViews.first?.debugDetailShimmerEnabled ?? false
    }
    var debugFirstCardMetadataText: String? {
        cardViews.first?.debugMetadataText
    }
    var debugFirstCardMetadataHidden: Bool {
        cardViews.first?.debugMetadataHidden ?? true
    }
    var debugFirstCardStatusAccessoryText: String? {
        cardViews.first?.debugStatusAccessoryText
    }
    var debugFirstCardStatusAccessoryFrame: NSRect {
        guard let cardView = cardViews.first else { return .zero }
        return convert(cardView.debugStatusAccessoryFrame, from: cardView)
    }
    var debugFirstCardStatusIndicatorFrame: NSRect {
        guard let cardView = cardViews.first else { return .zero }
        return convert(cardView.debugStatusIndicatorFrame, from: cardView)
    }
    var debugFirstCardStatusIndicatorIsAnimating: Bool {
        cardViews.first?.debugStatusIndicatorIsAnimating ?? false
    }
    var debugLastMovedCardIDs: [String] {
        lastMovedCardIDs
    }
    var debugLastInsertedCardIDs: [String] {
        lastInsertedCardIDs
    }
    var debugLastRemovedCardIDs: [String] {
        lastRemovedCardIDs
    }
    var debugFirstCardDismissButtonHidden: Bool {
        cardViews.first?.debugDismissButtonHidden ?? true
    }
    var debugFirstCardDismissButtonFrame: NSRect {
        guard let cardView = cardViews.first else { return .zero }
        return convert(cardView.debugDismissButtonFrame, from: cardView)
    }
    var debugCardViewObjectIdentifiers: [String: ObjectIdentifier] {
        Dictionary(uniqueKeysWithValues: cardViews.compactMap { view in
            view.model.map { ($0.id, ObjectIdentifier(view)) }
        })
    }
    var debugRecursiveSubviewTypeNames: [String] {
        recursiveSubviewTypeNames()
    }
    func debugSetPointerInside(_ inside: Bool) {
        isPointerInside = inside
        refreshFloatingControlEmphasis(animated: false)
    }
    func debugSetFirstCardPointerInside(_ inside: Bool) {
        debugFirstCardPointerInside = inside
        applyDebugFirstCardPointerState()
    }

    private func configure() {
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor

        cardStack.orientation = .vertical
        cardStack.alignment = .leading
        cardStack.spacing = layout.stackSpacing
        cardStack.setContentHuggingPriority(.required, for: .vertical)
        cardStack.setContentCompressionResistancePriority(.required, for: .vertical)

        addSubview(cardStack)
        addSubview(petContentContainer)
        addSubview(collapseButton)
        addSubview(resizeButton)

        cardStack.translatesAutoresizingMaskIntoConstraints = false
        petContentContainer.translatesAutoresizingMaskIntoConstraints = false
        collapseButton.translatesAutoresizingMaskIntoConstraints = false
        resizeButton.translatesAutoresizingMaskIntoConstraints = false

        petWidthConstraint = petContentContainer.widthAnchor.constraint(equalToConstant: layout.petContentWidth)
        petAspectConstraint = petContentContainer.heightAnchor.constraint(equalTo: petContentContainer.widthAnchor, multiplier: 1.12)
        collapseWidthConstraint = collapseButton.widthAnchor.constraint(equalToConstant: layout.collapseButtonSize)
        collapseHeightConstraint = collapseButton.heightAnchor.constraint(equalToConstant: layout.collapseButtonSize)
        resizeWidthConstraint = resizeButton.widthAnchor.constraint(equalToConstant: layout.resizeButtonSize)
        resizeHeightConstraint = resizeButton.heightAnchor.constraint(equalToConstant: layout.resizeButtonSize)

        NSLayoutConstraint.activate([
            collapseWidthConstraint!,
            collapseHeightConstraint!,

            resizeWidthConstraint!,
            resizeHeightConstraint!,
            petWidthConstraint!,
            petAspectConstraint!
        ])
        rebuildPlacementConstraints()
        refreshFloatingControlEmphasis(animated: false)
    }

    private func applyLayoutMetrics() {
        cardStack.spacing = layout.stackSpacing
        petWidthConstraint?.constant = layout.petContentWidth
        collapseWidthConstraint?.constant = layout.collapseButtonSize
        collapseHeightConstraint?.constant = layout.collapseButtonSize
        resizeWidthConstraint?.constant = layout.resizeButtonSize
        resizeHeightConstraint?.constant = layout.resizeButtonSize
        collapseButton.updateLayout(size: layout.collapseButtonSize)
        resizeButton.updateLayout(size: layout.resizeButtonSize)
        cardViews.forEach { $0.apply(layout: layout) }
        needsLayout = true
    }

    private func rebuildPlacementConstraints() {
        NSLayoutConstraint.deactivate(placementConstraints)
        topPlacementPetTopConstraint = nil
        placementConstraints = makePlacementConstraints()
        NSLayoutConstraint.activate(placementConstraints)
        needsLayout = true
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea {
            removeTrackingArea(trackingArea)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.activeAlways, .mouseEnteredAndExited, .mouseMoved, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        trackingArea = area
        addTrackingArea(area)
    }

    override func mouseEntered(with event: NSEvent) {
        super.mouseEntered(with: event)
        setPointerInside(true)
    }

    override func mouseMoved(with event: NSEvent) {
        super.mouseMoved(with: event)
        setPointerInside(true)
    }

    override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        setPointerInside(false)
    }

    private func setPointerInside(_ inside: Bool) {
        guard isPointerInside != inside else { return }
        isPointerInside = inside
        refreshFloatingControlEmphasis(animated: true)
    }

    private func refreshFloatingControlEmphasis(animated: Bool) {
        let alpha: CGFloat = isPointerInside ? 1.0 : 0.46
        let duration = animated ? 0.16 : 0
        NSAnimationContext.runAnimationGroup { context in
            context.duration = duration
            context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            collapseButton.animator().alphaValue = alpha
            resizeButton.animator().alphaValue = alpha
        }
    }
    private func applyDebugFirstCardPointerState() {
        guard let first = cardViews.first else { return }
        first.debugSetPointerInside(debugFirstCardPointerInside)
    }

    private func makePlacementConstraints() -> [NSLayoutConstraint] {
        guard isStatusPanelVisible else {
            return petOnlyPlacementConstraints()
        }

        switch placement {
        case .top:
            let petTopConstraint = petContentContainer.topAnchor.constraint(
                equalTo: topAnchor,
                constant: layout.petTopInset(
                    placement: .top,
                    cards: cardViews.compactMap(\.model),
                    visibleCardCount: cardViews.count,
                    isCollapsed: isCollapsed,
                    isTaskPanelVisible: isStatusPanelVisible
                )
            )
            topPlacementPetTopConstraint = petTopConstraint
            return [
                cardStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
                cardStack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -28),
                cardStack.widthAnchor.constraint(equalToConstant: layout.cardWidth),
                cardStack.topAnchor.constraint(equalTo: topAnchor, constant: 12),
                cardStack.bottomAnchor.constraint(lessThanOrEqualTo: petContentContainer.topAnchor, constant: -10),

                topOrBottomPetHorizontalConstraint(),
                petTopConstraint,
                resizeButton.centerXAnchor.constraint(equalTo: petContentContainer.trailingAnchor),
                resizeButton.centerYAnchor.constraint(equalTo: petContentContainer.bottomAnchor)
            ] + collapseButtonConstraints(expandedTrailingAnchor: cardStack.trailingAnchor)

        case .left:
            return [
                cardStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
                cardStack.widthAnchor.constraint(equalToConstant: layout.cardWidth),
                cardStack.topAnchor.constraint(equalTo: topAnchor, constant: 12),
                cardStack.trailingAnchor.constraint(lessThanOrEqualTo: petContentContainer.leadingAnchor, constant: -14),

                petContentContainer.leadingAnchor.constraint(equalTo: leadingAnchor, constant: layout.leftPlacementPetLeading),
                petContentContainer.topAnchor.constraint(equalTo: topAnchor, constant: layout.leftPlacementPetTopInset),
                resizeButton.centerXAnchor.constraint(equalTo: petContentContainer.trailingAnchor),
                resizeButton.centerYAnchor.constraint(equalTo: petContentContainer.bottomAnchor)
            ] + collapseButtonConstraints(expandedTrailingAnchor: cardStack.trailingAnchor)

        case .bottom:
            return [
                topOrBottomPetHorizontalConstraint(),
                petContentContainer.topAnchor.constraint(equalTo: topAnchor, constant: 28),

                cardStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
                cardStack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -28),
                cardStack.widthAnchor.constraint(equalToConstant: layout.cardWidth),
                cardStack.topAnchor.constraint(greaterThanOrEqualTo: petContentContainer.bottomAnchor, constant: 10),
                cardStack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -84),
                resizeButton.centerXAnchor.constraint(equalTo: petContentContainer.trailingAnchor),
                resizeButton.centerYAnchor.constraint(equalTo: petContentContainer.bottomAnchor)
            ] + collapseButtonConstraints(expandedTrailingAnchor: cardStack.trailingAnchor)
        }
    }

    private func petOnlyPlacementConstraints() -> [NSLayoutConstraint] {
        [
            petOnlyHorizontalConstraint(),
            petContentContainer.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            resizeButton.centerXAnchor.constraint(equalTo: petContentContainer.trailingAnchor),
            resizeButton.centerYAnchor.constraint(equalTo: petContentContainer.bottomAnchor)
        ]
    }

    private func topOrBottomPetHorizontalConstraint() -> NSLayoutConstraint {
        switch petHorizontalAlignment {
        case .left:
            return petContentContainer.leadingAnchor.constraint(equalTo: cardStack.leadingAnchor)
        case .right:
            return petContentContainer.trailingAnchor.constraint(equalTo: cardStack.trailingAnchor)
        }
    }

    private func petOnlyHorizontalConstraint() -> NSLayoutConstraint {
        switch petHorizontalAlignment {
        case .left:
            return petContentContainer.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12)
        case .right:
            return petContentContainer.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12)
        }
    }

    private func collapseButtonConstraints(expandedTrailingAnchor: NSLayoutXAxisAnchor) -> [NSLayoutConstraint] {
        if isCollapsed {
            return [
                collapseButton.trailingAnchor.constraint(equalTo: petContentContainer.trailingAnchor, constant: -2),
                collapseButton.topAnchor.constraint(equalTo: petContentContainer.topAnchor, constant: 18)
            ]
        }

        return [
            collapseButton.trailingAnchor.constraint(equalTo: expandedTrailingAnchor, constant: 10),
            collapseButton.topAnchor.constraint(equalTo: cardStack.bottomAnchor, constant: 8)
        ]
    }

    private func rebuildCards(_ cards: [TaskPanelCardModel], animated: Bool = true) {
        layoutSubtreeIfNeeded()
        let previousFramesByID = Dictionary(uniqueKeysWithValues: cardViews.compactMap { view -> (String, NSRect)? in
            guard let id = view.model?.id else { return nil }
            return (id, convert(view.frame, from: cardStack))
        })
        let existingByID = Dictionary(uniqueKeysWithValues: cardViews.compactMap { view in
            view.model.map { ($0.id, view) }
        })
        let nextIDs = Set(cards.map(\.id))
        let removedViews = cardViews.compactMap { view -> (id: String, view: TaskPanelCardView)? in
            guard let id = view.model?.id else { return nil }
            guard !nextIDs.contains(id) else { return nil }
            return (id, view)
        }
        lastRemovedCardIDs = removedViews.map(\.id)
        NSLayoutConstraint.deactivate(Array(cardHeightConstraints.values))
        NSLayoutConstraint.deactivate(Array(cardWidthConstraints.values))
        cardHeightConstraints.removeAll()
        cardWidthConstraints.removeAll()
        cardStack.arrangedSubviews.forEach { view in
            cardStack.removeArrangedSubview(view)
        }
        if animated && isStatusPanelVisible && !isCollapsed {
            for removed in removedViews {
                animateCardRemoval(removed.view)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) { [weak removedView = removed.view] in
                    removedView?.removeFromSuperview()
                }
            }
        } else {
            removedViews.forEach { _, view in
                view.removeFromSuperview()
            }
        }
        cardViews = cards.map { card in
            let view = existingByID[card.id] ?? TaskPanelCardView()
            view.onDismiss = { [weak self] id in
                self?.onDismissCard?(id)
            }
            view.apply(layout: layout)
            view.update(card)
            view.translatesAutoresizingMaskIntoConstraints = false
            cardStack.addArrangedSubview(view)
            let widthConstraint = view.widthAnchor.constraint(equalTo: cardStack.widthAnchor)
            widthConstraint.isActive = true
            let heightConstraint = view.heightAnchor.constraint(equalToConstant: card.estimatedHeight(in: layout))
            heightConstraint.isActive = true
            cardWidthConstraints[card.id] = widthConstraint
            cardHeightConstraints[card.id] = heightConstraint
            return view
        }
        topPlacementPetTopConstraint?.constant = layout.petTopInset(
            placement: placement,
            cards: cardViews.compactMap(\.model),
            visibleCardCount: cardViews.count,
            isCollapsed: isCollapsed,
            isTaskPanelVisible: isStatusPanelVisible
        )
        animateCardLayoutChanges(
            previousFramesByID: previousFramesByID,
            existingByID: existingByID,
            animated: animated
        )
    }

    private func animateCardLayoutChanges(
        previousFramesByID: [String: NSRect],
        existingByID: [String: TaskPanelCardView],
        animated: Bool
    ) {
        lastMovedCardIDs = []
        lastInsertedCardIDs = []
        guard animated, !previousFramesByID.isEmpty else { return }

        layoutSubtreeIfNeeded()
        for view in cardViews {
            guard let id = view.model?.id else { continue }
            let newFrame = convert(view.frame, from: cardStack)
            if let previousFrame = previousFramesByID[id] {
                let dx = previousFrame.midX - newFrame.midX
                let dy = previousFrame.midY - newFrame.midY
                guard abs(dx) > 0.5 || abs(dy) > 0.5 else { continue }
                lastMovedCardIDs.append(id)
                animateCardMove(view, dx: dx, dy: dy)
            } else if existingByID[id] == nil {
                lastInsertedCardIDs.append(id)
                animateCardInsertion(view)
            }
        }
    }

    private func animateCardMove(_ view: TaskPanelCardView, dx: CGFloat, dy: CGFloat) {
        guard let layer = view.layer else { return }
        layer.removeAnimation(forKey: "task-card-reorder")
        let animation = CABasicAnimation(keyPath: "transform")
        animation.fromValue = CATransform3DMakeTranslation(dx, dy, 0)
        animation.toValue = CATransform3DIdentity
        animation.duration = 0.26
        animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        layer.transform = CATransform3DIdentity
        layer.add(animation, forKey: "task-card-reorder")
    }

    private func animateCardInsertion(_ view: TaskPanelCardView) {
        guard let layer = view.layer else { return }
        layer.removeAnimation(forKey: "task-card-insert")
        layer.removeAnimation(forKey: "task-card-insert-opacity")

        let move = CABasicAnimation(keyPath: "transform")
        move.fromValue = CATransform3DMakeTranslation(0, 8, 0)
        move.toValue = CATransform3DIdentity
        move.duration = 0.22
        move.timingFunction = CAMediaTimingFunction(name: .easeOut)

        let opacity = CABasicAnimation(keyPath: "opacity")
        opacity.fromValue = 0
        opacity.toValue = 1
        opacity.duration = 0.18
        opacity.timingFunction = CAMediaTimingFunction(name: .easeOut)

        layer.transform = CATransform3DIdentity
        layer.opacity = 1
        layer.add(move, forKey: "task-card-insert")
        layer.add(opacity, forKey: "task-card-insert-opacity")
    }

    private func animateCardRemoval(_ view: TaskPanelCardView) {
        guard let layer = view.layer else {
            return
        }
        layer.removeAnimation(forKey: "task-card-remove-collapse")
        layer.masksToBounds = true

        let scale = CABasicAnimation(keyPath: "transform.scale.y")
        scale.fromValue = 1
        scale.toValue = 0.01
        scale.duration = 0.22
        scale.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)

        let opacity = CABasicAnimation(keyPath: "opacity")
        opacity.fromValue = 1
        opacity.toValue = 0
        opacity.duration = 0.18
        opacity.timingFunction = CAMediaTimingFunction(name: .easeIn)

        let group = CAAnimationGroup()
        group.animations = [scale, opacity]
        group.duration = 0.22
        group.fillMode = .forwards
        group.isRemovedOnCompletion = false

        layer.anchorPoint = CGPoint(x: 0.5, y: 1.0)
        layer.add(group, forKey: "task-card-remove-collapse")
    }

    @discardableResult
    func debugPerformDismissFirstCard() -> Bool {
        cardViews.first?.debugPerformDismiss() ?? false
    }
}

private extension TaskPanelCardModel {
    func minimumHeight(in layout: TaskPanelOverlayLayout) -> CGFloat {
        switch displayMode {
        case .quiet:
            return layout.quietCardHeight
        case .standard:
            return detail == nil ? layout.cardHeightWithoutDetail : layout.cardHeightWithDetail
        }
    }

    func estimatedHeight(in layout: TaskPanelOverlayLayout) -> CGFloat {
        guard displayMode == .standard else {
            return minimumHeight(in: layout)
        }

        let bodyText = displayMode == .quiet
            ? ""
            : (isUserPrompt ? (promptText ?? detail ?? "") : (detail ?? ""))

        let titleHeight = layout.titleFontSize
        let metadataHeight = (metadataText ?? "").isEmpty ? 0 : layout.metadataFontSize
        let actionHeight = (actionText ?? "").isEmpty || isUserPrompt ? 0 : layout.actionFontSize
        let textSpacing = max(2, layout.stackSpacing - 3)
        let rows = [
            !title.isEmpty,
            !(metadataText ?? "").isEmpty,
            !bodyText.isEmpty,
            !(actionText ?? "").isEmpty && !isUserPrompt
        ].filter { $0 }.count
        let rowSpacing = max(0, rows - 1)

        let textWidth = max(
            80,
            layout.cardWidth
                - max(10, layout.contentInset)
                - max(8, layout.contentInset * 0.65)
        )
        let titleLines = max(1, measuredLineCount(text: title, font: .systemFont(ofSize: layout.titleFontSize, weight: .bold), availableWidth: textWidth, maxLines: 1))
        let metadataLines = metadataHeight == 0 ? 0 : measuredLineCount(text: metadataText ?? "", font: .systemFont(ofSize: layout.metadataFontSize, weight: .medium), availableWidth: textWidth, maxLines: 1)
        let detailLines = bodyText.isEmpty
            ? 0
            : measuredLineCount(
                text: bodyText,
                font: .systemFont(ofSize: layout.detailFontSize),
                availableWidth: textWidth,
                maxLines: 4
            )
        let actionLines = actionHeight == 0
            ? 0
            : measuredLineCount(text: actionText ?? "", font: .systemFont(ofSize: layout.actionFontSize, weight: .semibold), availableWidth: textWidth, maxLines: 1)
        let contentHeight = [
            CGFloat(titleLines) * titleHeight,
            CGFloat(metadataLines) * metadataHeight,
            CGFloat(detailLines) * layout.detailFontSize,
            CGFloat(actionLines) * actionHeight
        ].reduce(0, +)

        let baseInsets = CGFloat(18)
        let stackSpacing = CGFloat(rowSpacing) * textSpacing
        let estimated = baseInsets + contentHeight + stackSpacing + layout.contentInset
        return max(layout.cardHeightWithDetail, estimated)
    }

    private func measuredLineCount(
        text: String,
        font: NSFont,
        availableWidth: CGFloat,
        maxLines: Int
    ) -> Int {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, maxLines > 0 else { return 0 }
        let attributes = [NSAttributedString.Key.font: font]
        let width = max(80, availableWidth)
        let bounding = trimmed.boundingRect(
            with: CGSize(width: width, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: attributes,
            context: nil
        )
        let rawHeight = ceil(bounding.height)
        let lineHeight = max(1, font.ascender - font.descender + font.leading)
        let lines = Int(ceil(rawHeight / lineHeight))
        return max(1, min(maxLines, lines))
    }
}

private extension NSView {
    func recursiveSubviewTypeNames() -> [String] {
        subviews.flatMap { subview in
            [String(describing: type(of: subview))] + subview.recursiveSubviewTypeNames()
        }
    }
}

private final class TaskPanelCardView: NSView {
    private let titleLabel = TypewriterTextField(labelWithString: "")
    private let metadataLabel = TypewriterTextField(labelWithString: "")
    private let detailLabel = TypewriterTextField(labelWithString: "")
    private let actionLabel = TypewriterTextField(labelWithString: "")
    private let statusAccessoryLabel = TypewriterTextField(labelWithString: "")
    private let textStack = NSStackView()
    private let statusView = CardStatusIndicatorView()
    private let dismissButton = CardDismissButtonView()
    private var textLeadingConstraint: NSLayoutConstraint?
    private var textTrailingConstraint: NSLayoutConstraint?
    private var textTopConstraint: NSLayoutConstraint?
    private var textBottomConstraint: NSLayoutConstraint?
    private var statusTrailingConstraint: NSLayoutConstraint?
    private var statusTopConstraint: NSLayoutConstraint?
    private var statusWidthConstraint: NSLayoutConstraint?
    private var statusHeightConstraint: NSLayoutConstraint?
    private var dismissWidthConstraint: NSLayoutConstraint?
    private var dismissHeightConstraint: NSLayoutConstraint?
    private var currentLayout = TaskPanelOverlayLayout.default
    private var trackingArea: NSTrackingArea?
    private var dismissHideWorkItem: DispatchWorkItem?
    private var isPointerInside = false
    var onDismiss: ((String) -> Void)?
    fileprivate private(set) var model: TaskPanelCardModel?
    var debugTitleFrame: NSRect { convert(titleLabel.bounds, from: titleLabel) }
    var debugDetailFrame: NSRect { convert(detailLabel.bounds, from: detailLabel) }
    var debugTextFrame: NSRect { convert(textStack.bounds, from: textStack) }
    var debugMetadataText: String { metadataLabel.stringValue }
    var debugMetadataHidden: Bool { metadataLabel.isHidden }
    var debugStatusAccessoryText: String { statusAccessoryLabel.stringValue }
    var debugStatusAccessoryFrame: NSRect { convert(statusAccessoryLabel.bounds, from: statusAccessoryLabel) }
    var debugStatusIndicatorFrame: NSRect { convert(statusView.bounds, from: statusView) }
    var debugStatusIndicatorIsAnimating: Bool { statusView.debugIsAnimating }
    var debugDetailMaximumNumberOfLines: Int { detailLabel.maximumNumberOfLines }
    var debugDetailLineBreakMode: NSLineBreakMode { detailLabel.lineBreakMode }
    var debugTitleIsTypewriterAnimating: Bool { titleLabel.isTypewriterAnimating }
    var debugDetailIsTypewriterAnimating: Bool { detailLabel.isTypewriterAnimating }
    var debugTitleAnimationGeneration: Int { titleLabel.animationGeneration }
    var debugDetailAnimationGeneration: Int { detailLabel.animationGeneration }
    var debugTitleShimmerEnabled: Bool { titleLabel.isShimmerEnabled }
    var debugDetailShimmerEnabled: Bool { detailLabel.isShimmerEnabled }
    var debugDismissButtonHidden: Bool { dismissButton.isHidden }
    var debugDismissButtonFrame: NSRect { convert(dismissButton.bounds, from: dismissButton) }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        configure()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func update(_ card: TaskPanelCardModel) {
        let shouldAnimateText = model != nil
        model = card
        titleLabel.setText(card.title, animated: shouldAnimateText)
        metadataLabel.setText(card.metadataText ?? "", animated: shouldAnimateText)
        metadataLabel.isHidden = (card.metadataText ?? "").isEmpty
        let bodyText = card.displayMode == .quiet
            ? ""
            : (card.isUserPrompt ? (card.promptText ?? card.detail ?? "") : (card.detail ?? ""))
        detailLabel.setText(bodyText, animated: shouldAnimateText)
        detailLabel.isHidden = bodyText.isEmpty
        actionLabel.setText(card.actionText ?? "", animated: shouldAnimateText)
        actionLabel.isHidden = card.isUserPrompt || (card.actionText ?? "").isEmpty
        statusAccessoryLabel.setText(card.statusAccessoryText ?? "", animated: shouldAnimateText)
        statusAccessoryLabel.isHidden = (card.statusAccessoryText ?? "").isEmpty
        setAccessibilityLabel(card.accessibilityLabel)
        refreshDismissAffordance()
        statusView.update(kind: card.statusKind, severity: card.severity)
        setTextShimmerEnabled(card.displayMode == .standard && card.statusKind == .loading && !card.isUserPrompt)
        let statusSize = preferredStatusSize(layout: currentLayout, mode: card.displayMode)
        statusView.setPreferredSize(statusSize)
        statusWidthConstraint?.constant = statusSize
        statusHeightConstraint?.constant = statusSize
        applyVisualStyle(layout: currentLayout, mode: card.displayMode)
    }

    func apply(layout: TaskPanelOverlayLayout) {
        currentLayout = layout
        layer?.cornerRadius = layout.cardCornerRadius
        titleLabel.font = .systemFont(ofSize: layout.titleFontSize, weight: .bold)
        metadataLabel.font = .systemFont(ofSize: layout.metadataFontSize, weight: .medium)
        let promptMode = model?.isUserPrompt == true
        detailLabel.font = .systemFont(
            ofSize: layout.detailFontSize,
            weight: promptMode ? .semibold : .regular
        )
        actionLabel.font = .systemFont(ofSize: layout.actionFontSize, weight: .semibold)
        statusAccessoryLabel.font = .systemFont(ofSize: layout.metadataFontSize, weight: .semibold)
        textStack.spacing = max(2, layout.stackSpacing - 3)
        let statusSize = preferredStatusSize(layout: layout, mode: model?.displayMode ?? .standard)
        statusView.setPreferredSize(statusSize)
        textLeadingConstraint?.constant = max(10, layout.contentInset)
        textTrailingConstraint?.constant = -max(8, layout.contentInset * 0.65)
        statusTrailingConstraint?.constant = -layout.contentInset
        statusTopConstraint?.constant = layout.contentInset
        textTopConstraint?.constant = 8
        textBottomConstraint?.constant = -max(8, layout.contentInset * 0.70)
        statusWidthConstraint?.constant = statusSize
        statusHeightConstraint?.constant = statusSize
        let dismissSize = max(CardDismissButtonView.minimumHitArea, statusSize + 2)
        dismissWidthConstraint?.constant = dismissSize
        dismissHeightConstraint?.constant = dismissSize
        applyVisualStyle(layout: layout, mode: model?.displayMode ?? .standard)
    }

    private func preferredStatusSize(
        layout: TaskPanelOverlayLayout,
        mode: TaskPanelCardModel.DisplayMode
    ) -> CGFloat {
        switch mode {
        case .quiet:
            return max(12, layout.statusIndicatorSize * 0.72)
        case .standard:
            return layout.statusIndicatorSize
        }
    }

    private func applyVisualStyle(
        layout: TaskPanelOverlayLayout,
        mode: TaskPanelCardModel.DisplayMode
    ) {
        switch mode {
        case .quiet:
            layer?.backgroundColor = NSColor.windowBackgroundColor.withAlphaComponent(0.88).cgColor
            layer?.borderWidth = layout.scaleProgress < 0.2 ? 0.5 : 0.65
            layer?.borderColor = NSColor.separatorColor.withAlphaComponent(0.20).cgColor
            layer?.shadowRadius = max(1.5, layout.cardCornerRadius * 0.12)
            layer?.shadowOpacity = 0.055
        case .standard:
            layer?.backgroundColor = NSColor.windowBackgroundColor.withAlphaComponent(0.96).cgColor
            layer?.borderWidth = layout.scaleProgress < 0.2 ? 0.5 : 0.75
            layer?.borderColor = NSColor.separatorColor.withAlphaComponent(0.26).cgColor
            layer?.shadowRadius = max(2, layout.cardCornerRadius * 0.18)
            layer?.shadowOpacity = layout.scaleProgress < 0.2 ? 0.08 : 0.10
        }
        if model?.isUserPrompt == true {
            layer?.borderColor = NSColor.systemOrange.withAlphaComponent(0.70).cgColor
            layer?.backgroundColor = NSColor.systemOrange.withAlphaComponent(0.12).cgColor
            detailLabel.textColor = .labelColor
        } else {
            detailLabel.textColor = .secondaryLabelColor
        }
    }

    private func configure() {
        wantsLayer = true
        layer?.backgroundColor = NSColor.windowBackgroundColor.withAlphaComponent(0.96).cgColor
        layer?.cornerRadius = 18
        layer?.borderWidth = 0.75
        layer?.borderColor = NSColor.separatorColor.withAlphaComponent(0.26).cgColor
        layer?.shadowColor = NSColor.black.cgColor
        layer?.shadowOpacity = 0.10
        layer?.shadowRadius = 3
        layer?.shadowOffset = CGSize(width: 0, height: -1)

        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.maximumNumberOfLines = 1
        metadataLabel.textColor = .secondaryLabelColor
        metadataLabel.lineBreakMode = .byTruncatingTail
        detailLabel.textColor = .secondaryLabelColor
        detailLabel.lineBreakMode = .byWordWrapping
        detailLabel.maximumNumberOfLines = 4
        detailLabel.usesSingleLineMode = false
        detailLabel.cell?.wraps = true
        detailLabel.cell?.isScrollable = false
        actionLabel.textColor = .controlAccentColor
        actionLabel.lineBreakMode = .byTruncatingTail
        statusAccessoryLabel.textColor = .secondaryLabelColor
        statusAccessoryLabel.lineBreakMode = .byTruncatingTail
        statusAccessoryLabel.alignment = .right

        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        detailLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        actionLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        statusAccessoryLabel.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)

        textStack.orientation = .vertical
        textStack.alignment = .leading
        textStack.spacing = 3
        textStack.addArrangedSubview(titleLabel)
        textStack.addArrangedSubview(metadataLabel)
        textStack.addArrangedSubview(detailLabel)
        textStack.addArrangedSubview(actionLabel)

        addSubview(textStack)
        addSubview(statusAccessoryLabel)
        addSubview(statusView)
        addSubview(dismissButton)
        textStack.translatesAutoresizingMaskIntoConstraints = false
        statusAccessoryLabel.translatesAutoresizingMaskIntoConstraints = false
        statusView.translatesAutoresizingMaskIntoConstraints = false
        dismissButton.translatesAutoresizingMaskIntoConstraints = false
        dismissButton.isHidden = true
        dismissButton.onPress = { [weak self] in
            guard let self, let dismissalKey = self.model?.dismissalKey else { return }
            self.onDismiss?(dismissalKey)
        }

        textLeadingConstraint = textStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10)
        textTrailingConstraint = textStack.trailingAnchor.constraint(
            equalTo: trailingAnchor,
            constant: -8
        )
        textTopConstraint = textStack.topAnchor.constraint(equalTo: topAnchor, constant: 8)
        textBottomConstraint = textStack.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -10)
        statusTrailingConstraint = statusView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12)
        statusTopConstraint = statusView.topAnchor.constraint(equalTo: topAnchor, constant: 12)
        statusWidthConstraint = statusView.widthAnchor.constraint(equalToConstant: 14)
        statusHeightConstraint = statusView.heightAnchor.constraint(equalToConstant: 14)
        dismissWidthConstraint = dismissButton.widthAnchor.constraint(equalToConstant: CardDismissButtonView.minimumHitArea)
        dismissHeightConstraint = dismissButton.heightAnchor.constraint(equalToConstant: CardDismissButtonView.minimumHitArea)

        NSLayoutConstraint.activate([
            textLeadingConstraint!,
            textTrailingConstraint!,
            textTopConstraint!,
            textBottomConstraint!,
            titleLabel.widthAnchor.constraint(equalTo: textStack.widthAnchor),
            metadataLabel.widthAnchor.constraint(equalTo: textStack.widthAnchor),
            detailLabel.widthAnchor.constraint(equalTo: textStack.widthAnchor),
            actionLabel.widthAnchor.constraint(equalTo: textStack.widthAnchor),
            statusAccessoryLabel.trailingAnchor.constraint(equalTo: statusView.leadingAnchor, constant: -6),
            statusAccessoryLabel.centerYAnchor.constraint(equalTo: statusView.centerYAnchor),
            statusAccessoryLabel.widthAnchor.constraint(lessThanOrEqualToConstant: 112),
            statusTrailingConstraint!,
            statusTopConstraint!,
            statusWidthConstraint!,
            statusHeightConstraint!,
            dismissButton.centerXAnchor.constraint(equalTo: statusView.centerXAnchor),
            dismissButton.centerYAnchor.constraint(equalTo: statusView.centerYAnchor),
            dismissWidthConstraint!,
            dismissHeightConstraint!
        ])
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea {
            removeTrackingArea(trackingArea)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.activeAlways, .mouseEnteredAndExited, .mouseMoved, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        trackingArea = area
        addTrackingArea(area)
    }

    override func mouseEntered(with event: NSEvent) {
        super.mouseEntered(with: event)
        dismissHideWorkItem?.cancel()
        isPointerInside = true
        refreshDismissAffordance()
    }

    override func mouseMoved(with event: NSEvent) {
        super.mouseMoved(with: event)
        dismissHideWorkItem?.cancel()
        isPointerInside = true
        refreshDismissAffordance()
    }

    override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        scheduleDismissAffordanceHide()
    }

    private func refreshDismissAffordance() {
        let visible = isPointerInside && model != nil
        setDismissButtonVisible(visible)
    }

    private func setDismissButtonVisible(_ visible: Bool) {
        dismissButton.isHidden = !visible
        statusView.isHidden = visible
        statusAccessoryLabel.isHidden = visible || (model?.statusAccessoryText ?? "").isEmpty
        dismissButton.layer?.zPosition = visible ? 20 : 0
    }

    private func scheduleDismissAffordanceHide() {
        dismissHideWorkItem?.cancel()
        let workItem = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.isPointerInside = false
            self.refreshDismissAffordance()
        }
        dismissHideWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.20, execute: workItem)
    }

    private func setTextShimmerEnabled(_ enabled: Bool) {
        titleLabel.setShimmerEnabled(enabled)
        metadataLabel.setShimmerEnabled(enabled)
        detailLabel.setShimmerEnabled(enabled)
        actionLabel.setShimmerEnabled(enabled)
        statusAccessoryLabel.setShimmerEnabled(enabled)
    }

    func debugSetDismissButtonVisible(_ visible: Bool) {
        isPointerInside = visible
        refreshDismissAffordance()
    }

    func debugSetPointerInside(_ inside: Bool) {
        isPointerInside = inside
        refreshDismissAffordance()
    }

    @discardableResult
    func debugPerformDismiss() -> Bool {
        return dismissButton.accessibilityPerformPress()
    }
}

@MainActor
private final class TypewriterTextField: NSTextField {
    private var fullText = ""
    private var typewriterTimer: Timer?
    private var shimmerTimer: Timer?
    private var typewriterStartedAt: Date?
    private var typewriterDuration: TimeInterval = 0
    private var shimmerPhase: CGFloat = 0
    private var hasRenderedText = false
    private(set) var isTypewriterAnimating = false
    private(set) var isShimmerEnabled = false
    private(set) var animationGeneration = 0

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        configure(initialText: "")
    }

    convenience init(labelWithString stringValue: String) {
        self.init(frame: .zero)
        setText(stringValue, animated: false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func setText(_ text: String, animated: Bool) {
        guard text != fullText else { return }
        fullText = text
        stopTypewriter(finish: false)

        guard animated, hasRenderedText, !text.isEmpty else {
            stringValue = text
            hasRenderedText = true
            return
        }

        animationGeneration += 1
        isTypewriterAnimating = true
        typewriterStartedAt = Date()
        typewriterDuration = min(0.42, max(0.18, Double(text.count) * 0.010))
        stringValue = ""
        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.advanceTypewriter()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        typewriterTimer = timer
    }

    func setShimmerEnabled(_ enabled: Bool) {
        guard isShimmerEnabled != enabled else { return }
        isShimmerEnabled = enabled
        if enabled {
            startShimmer()
        } else {
            stopShimmer()
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil {
            stopTypewriter(finish: false)
            stopShimmer()
        } else if isShimmerEnabled {
            startShimmer()
        }
    }

    private func advanceTypewriter() {
        guard let typewriterStartedAt else {
            stopTypewriter(finish: true)
            return
        }
        let progress = min(1, Date().timeIntervalSince(typewriterStartedAt) / typewriterDuration)
        let easedProgress = 1 - pow(1 - progress, 2)
        let nextCount = min(fullText.count, max(1, Int(ceil(Double(fullText.count) * easedProgress))))
        stringValue = String(fullText.prefix(nextCount))
        alphaValue = max(alphaValue, 0.92)
        if progress >= 1 {
            stopTypewriter(finish: true)
        }
    }

    private func stopTypewriter(finish: Bool) {
        typewriterTimer?.invalidate()
        typewriterTimer = nil
        typewriterStartedAt = nil
        isTypewriterAnimating = false
        if finish {
            stringValue = fullText
            hasRenderedText = true
        }
    }

    private func startShimmer() {
        guard shimmerTimer == nil else { return }
        let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.advanceShimmer()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        shimmerTimer = timer
    }

    private func stopShimmer() {
        shimmerTimer?.invalidate()
        shimmerTimer = nil
        shimmerPhase = 0
        alphaValue = 1
    }

    private func advanceShimmer() {
        shimmerPhase = (shimmerPhase + 0.055).truncatingRemainder(dividingBy: 1)
        let wave = (sin(shimmerPhase * .pi * 2) + 1) / 2
        alphaValue = 0.78 + wave * 0.18
    }

    private func configure(initialText: String) {
        isBezeled = false
        drawsBackground = false
        isEditable = false
        isSelectable = false
        allowsDefaultTighteningForTruncation = true
        fullText = initialText
        stringValue = initialText
        hasRenderedText = !initialText.isEmpty
    }
}

private final class CardStatusIndicatorView: NSView {
    private var kind: PetActivityCardStatusKind = .idle
    private var severity: PetStatusSeverity = .normal
    private var preferredSize: CGFloat = 26
    private var spinTimer: Timer?
    private var spinPhase: CGFloat = 0
    private(set) var debugIsAnimating = false

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func update(kind: PetActivityCardStatusKind, severity: PetStatusSeverity) {
        self.kind = kind
        self.severity = severity
        setSpinning(kind == .loading)
        needsDisplay = true
    }

    func setPreferredSize(_ preferredSize: CGFloat) {
        self.preferredSize = preferredSize
        needsDisplay = true
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil {
            stopSpinning()
        } else if kind == .loading {
            startSpinning()
        }
    }

    private func setSpinning(_ spinning: Bool) {
        debugIsAnimating = spinning
        if spinning {
            startSpinning()
        } else {
            stopSpinning()
        }
    }

    private func startSpinning() {
        guard spinTimer == nil else { return }
        let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.advanceSpin()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        spinTimer = timer
    }

    private func stopSpinning() {
        spinTimer?.invalidate()
        spinTimer = nil
        spinPhase = 0
        needsDisplay = true
    }

    private func advanceSpin() {
        spinPhase = (spinPhase + 0.035).truncatingRemainder(dividingBy: 1)
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let inset = max(2, (bounds.width - preferredSize) / 2)
        let rect = bounds.insetBy(dx: inset, dy: inset)
        switch kind {
        case .loading:
            drawLiveIndicator(in: rect)
        case .complete:
            NSColor.systemGreen.setFill()
            NSBezierPath(ovalIn: rect).fill()
            NSColor.white.setStroke()
            let path = NSBezierPath()
            path.lineWidth = max(2, rect.width * 0.16)
            path.lineCapStyle = .round
            path.lineJoinStyle = .round
            path.move(to: NSPoint(x: rect.minX + rect.width * 0.28, y: rect.midY))
            path.line(to: NSPoint(x: rect.minX + rect.width * 0.45, y: rect.minY + rect.height * 0.35))
            path.line(to: NSPoint(x: rect.minX + rect.width * 0.74, y: rect.minY + rect.height * 0.68))
            path.stroke()
        case .warning, .critical:
            (kind == .critical ? NSColor.systemRed : NSColor.systemYellow).setStroke()
            let path = NSBezierPath(ovalIn: rect)
            path.lineWidth = 3
            path.stroke()
        case .idle:
            NSColor.secondaryLabelColor.setStroke()
            let path = NSBezierPath(ovalIn: rect)
            path.lineWidth = 2
            path.stroke()
        }
    }

    private func drawLiveIndicator(in rect: NSRect) {
        NSColor.systemBlue.withAlphaComponent(0.12).setFill()
        NSBezierPath(ovalIn: rect).fill()

        let lineWidth = max(1.6, rect.width * 0.12)
        let arcRect = rect.insetBy(dx: lineWidth / 2 + 1, dy: lineWidth / 2 + 1)
        let start = spinPhase * 360 - 90
        let end = start + 278
        let arc = NSBezierPath()
        arc.lineWidth = lineWidth
        arc.lineCapStyle = .round
        arc.appendArc(
            withCenter: NSPoint(x: arcRect.midX, y: arcRect.midY),
            radius: min(arcRect.width, arcRect.height) / 2,
            startAngle: start,
            endAngle: end,
            clockwise: false
        )
        NSColor.systemBlue.withAlphaComponent(0.86).setStroke()
        arc.stroke()

        NSColor.systemBlue.withAlphaComponent(0.85).setFill()
        let dotInset = max(4, rect.width * 0.36)
        NSBezierPath(ovalIn: rect.insetBy(dx: dotInset, dy: dotInset)).fill()
    }
}

private final class CardDismissButtonView: NSView {
    static let minimumHitArea: CGFloat = 34

    var onPress: (() -> Void)?
    private var isPressed = false

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
        layer?.borderWidth = 0
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel("隐藏这条实时状态")
        toolTip = "隐藏这条实时状态"
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func layout() {
        super.layout()
        layer?.cornerRadius = min(bounds.width, bounds.height) / 2
    }

    override func resetCursorRects() {
        super.resetCursorRects()
        addCursorRect(bounds, cursor: .pointingHand)
    }

    override func mouseDown(with event: NSEvent) {
        guard bounds.contains(convert(event.locationInWindow, from: nil)) else {
            super.mouseDown(with: event)
            return
        }
        isPressed = true
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        defer {
            isPressed = false
            needsDisplay = true
        }
        guard bounds.contains(convert(event.locationInWindow, from: nil)) else { return }
        onPress?()
    }

    override func accessibilityPerformPress() -> Bool {
        onPress?()
        return true
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func draw(_ dirtyRect: NSRect) {
        let fill = isPressed
            ? NSColor.controlAccentColor.withAlphaComponent(0.18)
            : NSColor.windowBackgroundColor.withAlphaComponent(0.82)
        let visualDiameter = min(20, bounds.width, bounds.height)
        let visualRect = NSRect(
            x: bounds.midX - visualDiameter / 2,
            y: bounds.midY - visualDiameter / 2,
            width: visualDiameter,
            height: visualDiameter
        )
        fill.setFill()
        let circlePath = NSBezierPath(ovalIn: visualRect.insetBy(dx: 0.5, dy: 0.5))
        circlePath.fill()

        NSColor.separatorColor.withAlphaComponent(0.30).setStroke()
        circlePath.lineWidth = 0.75
        circlePath.stroke()

        NSColor.secondaryLabelColor.withAlphaComponent(isPressed ? 0.92 : 0.74).setStroke()
        let inset = max(5, visualRect.width * 0.32)
        let rect = visualRect.insetBy(dx: inset, dy: inset)
        let path = NSBezierPath()
        path.lineWidth = 1.5
        path.lineCapStyle = .round
        path.move(to: NSPoint(x: rect.minX, y: rect.minY))
        path.line(to: NSPoint(x: rect.maxX, y: rect.maxY))
        path.move(to: NSPoint(x: rect.maxX, y: rect.minY))
        path.line(to: NSPoint(x: rect.minX, y: rect.maxY))
        path.stroke()
    }
}

final class RoundIconButtonView: NSView {
    enum Kind {
        case collapse
        case resize
    }

    private let kind: Kind
    private var isCollapsed = false
    private var isHovering = false
    private var isPressed = false
    private var preferredSize: CGFloat
    private var trackingAreaRef: NSTrackingArea?
    var onAccessibilityPress: (() -> Void)?

    init(kind: Kind) {
        self.kind = kind
        self.preferredSize = kind == .collapse
            ? TaskPanelOverlayLayout.default.collapseButtonSize
            : TaskPanelOverlayLayout.default.resizeButtonSize
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = NSColor.windowBackgroundColor.withAlphaComponent(0.60).cgColor
        layer?.cornerRadius = preferredSize / 2
        layer?.borderWidth = 1
        layer?.borderColor = NSColor.separatorColor.withAlphaComponent(0.22).cgColor
        layer?.shadowColor = NSColor.black.cgColor
        layer?.shadowOpacity = 0.08
        layer?.shadowRadius = 5
        layer?.shadowOffset = CGSize(width: 0, height: -2)
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        updateSemanticLabels()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func setCollapsed(_ collapsed: Bool) {
        isCollapsed = collapsed
        updateSemanticLabels()
        needsDisplay = true
    }

    func updateLayout(size: CGFloat) {
        preferredSize = size
        layer?.cornerRadius = size / 2
        needsDisplay = true
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingAreaRef {
            removeTrackingArea(trackingAreaRef)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.activeAlways, .inVisibleRect, .mouseEnteredAndExited],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingAreaRef = area
    }

    override func resetCursorRects() {
        super.resetCursorRects()
        addCursorRect(bounds, cursor: .pointingHand)
    }

    override func mouseEntered(with event: NSEvent) {
        isHovering = true
        needsDisplay = true
    }

    override func mouseExited(with event: NSEvent) {
        isHovering = false
        isPressed = false
        needsDisplay = true
    }

    override func mouseDown(with event: NSEvent) {
        isPressed = true
        needsDisplay = true
        super.mouseDown(with: event)
    }

    override func mouseUp(with event: NSEvent) {
        isPressed = false
        needsDisplay = true
        super.mouseUp(with: event)
    }

    override func accessibilityPerformPress() -> Bool {
        guard let onAccessibilityPress else {
            return false
        }
        onAccessibilityPress()
        return true
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func draw(_ dirtyRect: NSRect) {
        let defaultAlpha: CGFloat = isCollapsed ? 0.48 : 0.60
        let hoverAlpha: CGFloat = isCollapsed ? 0.68 : 0.78
        let pressedAlpha: CGFloat = isCollapsed ? 0.80 : 0.88
        let backgroundAlpha: CGFloat = isPressed ? pressedAlpha : (isHovering ? hoverAlpha : defaultAlpha)
        layer?.backgroundColor = NSColor.windowBackgroundColor.withAlphaComponent(backgroundAlpha).cgColor
        layer?.borderColor = (isHovering ? NSColor.controlAccentColor : NSColor.separatorColor)
            .withAlphaComponent(isHovering ? 0.42 : 0.22)
            .cgColor
        layer?.shadowOpacity = isHovering ? 0.12 : (isCollapsed ? 0.05 : 0.08)

        (isHovering ? NSColor.controlAccentColor : NSColor.secondaryLabelColor).setStroke()
        let path = NSBezierPath()
        path.lineWidth = kind == .collapse ? 2.1 : 1.8
        path.lineCapStyle = .round
        path.lineJoinStyle = .round

        switch kind {
        case .collapse:
            let width = min(16, preferredSize * 0.34)
            let height = min(8, preferredSize * 0.18)
            let direction: CGFloat = isCollapsed ? 1 : -1
            path.move(to: NSPoint(x: bounds.midX - width / 2, y: bounds.midY - direction * height / 2))
            path.line(to: NSPoint(x: bounds.midX, y: bounds.midY + direction * height / 2))
            path.line(to: NSPoint(x: bounds.midX + width / 2, y: bounds.midY - direction * height / 2))
        case .resize:
            let inset = max(7, preferredSize * 0.25)
            let arrow = max(4, preferredSize * 0.16)
            let start = NSPoint(x: bounds.minX + inset, y: bounds.maxY - inset)
            let end = NSPoint(x: bounds.maxX - inset, y: bounds.minY + inset)
            path.move(to: start)
            path.line(to: end)
            path.move(to: start)
            path.line(to: NSPoint(x: start.x + arrow, y: start.y))
            path.move(to: start)
            path.line(to: NSPoint(x: start.x, y: start.y - arrow))
            path.move(to: end)
            path.line(to: NSPoint(x: end.x - arrow, y: end.y))
            path.move(to: end)
            path.line(to: NSPoint(x: end.x, y: end.y + arrow))
        }

        path.stroke()
    }

    private func updateSemanticLabels() {
        let label: String
        switch kind {
        case .collapse:
            label = isCollapsed ? "展开状态面板" : "收起状态面板"
        case .resize:
            label = "调整桌宠大小"
        }
        toolTip = label
        setAccessibilityLabel(label)
    }
}
