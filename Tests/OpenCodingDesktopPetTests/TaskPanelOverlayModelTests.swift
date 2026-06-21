import Foundation
import Testing
import AppKit
@testable import OpenCodingDesktopPetCore

@Suite("TaskPanelOverlayModel", .serialized)
struct TaskPanelOverlayModelTests {
    @Test
    func buildsCardsFromPresentationAndLimitsToFourByDefault() {
        let cards = (0..<5).map { index in
            PetActivityCard(
                id: "card-\(index)",
                title: "Task \(index)",
                state: .running,
                sourceApp: "codex",
                detail: "Detail \(index)",
                severity: .normal,
                updatedAt: Date().addingTimeInterval(Double(index)),
                statusKind: .loading
            )
        }
        let presentation = PetStatusPresentation(
            visualState: .running,
            title: "正在运行",
            isLoading: true,
            severity: .normal,
            activityCards: cards
        )

        let model = TaskPanelOverlayModel(
            presentation: presentation,
            isCollapsed: false
        )

        #expect(model.cards.count == 4)
        #expect(model.cards[0].title == "Task 0")
        #expect(model.cards[0].statusKind == .loading)
        #expect(model.cards[0].displayMode == .standard)
        #expect(model.cards[0].dismissalKey == "card-0")
        #expect(model.cards[1].displayMode == .quiet)
        #expect(model.cards[2].displayMode == .quiet)
        #expect(model.cards[3].id == "status-overflow")
        #expect(model.cards[3].title == "还有 2 条状态")
        #expect(model.cards[3].displayMode == .quiet)
        #expect(model.isCollapsed == false)
    }

    @Test("secondary normal cards are quiet while attention cards stay standard")
    func secondaryNormalCardsAreQuietWhileAttentionCardsStayStandard() {
        let now = Date(timeIntervalSince1970: 1_000)
        let presentation = PetStatusPresentation(
            visualState: .waiting,
            title: "等待",
            activityCards: [
                PetActivityCard(
                    id: "running",
                    title: "整理 README",
                    state: .running,
                    sourceApp: "codex",
                    detail: "普通后台任务",
                    severity: .normal,
                    updatedAt: now,
                    statusKind: .loading
                ),
                PetActivityCard(
                    id: "waiting",
                    title: "等待确认",
                    state: .waiting,
                    sourceApp: "codex",
                    detail: "需要你确认",
                    severity: .warning,
                    updatedAt: now,
                    statusKind: .warning
                ),
                PetActivityCard(
                    id: "running-2",
                    title: "继续测试",
                    state: .running,
                    sourceApp: "codex",
                    detail: "普通后台任务",
                    severity: .normal,
                    updatedAt: now,
                    statusKind: .loading
                )
            ]
        )

        let model = TaskPanelOverlayModel(
            presentation: presentation,
            isCollapsed: false,
            maxCards: 3,
            now: now
        )

        #expect(model.cards.map(\.id) == ["running", "waiting", "running-2"])
        #expect(model.cards[0].displayMode == .standard)
        #expect(model.cards[1].displayMode == .standard)
        #expect(model.cards[2].displayMode == .quiet)
    }

    @Test("overflow summary uses localized copy")
    func overflowSummaryUsesLocalizedCopy() {
        let cards = (0..<4).map { index in
            PetActivityCard(
                id: "card-\(index)",
                title: "Task \(index)",
                state: .running,
                sourceApp: "codex",
                detail: "Detail \(index)",
                severity: .normal,
                updatedAt: Date(),
                statusKind: .loading
            )
        }
        let presentation = PetStatusPresentation(
            visualState: .running,
            title: "Running",
            isLoading: true,
            severity: .normal,
            activityCards: cards
        )

        let model = TaskPanelOverlayModel(
            presentation: presentation,
            isCollapsed: false,
            maxCards: 3,
            language: .en
        )

        #expect(model.cards.count == 3)
        #expect(model.cards[2].id == "status-overflow")
        #expect(model.cards[2].title == "2 more status updates")
        #expect(model.cards[2].detail == "Open the status menu for more")
    }

    @Test("model respects incoming order before overflow truncation")
    func modelRespectsIncomingOrderBeforeOverflowTruncation() {
        let now = Date(timeIntervalSince1970: 1_000)
        let cards: [PetActivityCard] = [
            PetActivityCard(
                id: "running-1",
                title: "整理 README",
                state: .running,
                sourceApp: "codex",
                detail: nil,
                severity: .normal,
                updatedAt: now,
                statusKind: .loading
            ),
            PetActivityCard(
                id: "running-2",
                title: "生成测试",
                state: .running,
                sourceApp: "codex",
                detail: nil,
                severity: .normal,
                updatedAt: now,
                statusKind: .loading
            ),
            PetActivityCard(
                id: "needs-user",
                title: "等待确认",
                state: .waiting,
                sourceApp: "codex",
                detail: "需要你选择继续方式",
                severity: .warning,
                updatedAt: now,
                statusKind: .warning
            ),
            PetActivityCard(
                id: "failed",
                title: "测试失败",
                state: .failed,
                sourceApp: "terminal",
                detail: "swift test",
                severity: .critical,
                updatedAt: now,
                statusKind: .critical
            )
        ]
        let presentation = PetStatusPresentation(
            visualState: .failed,
            title: "失败",
            severity: .critical,
            suggestedAction: "查看错误输出",
            activityCards: cards
        )

        let model = TaskPanelOverlayModel(
            presentation: presentation,
            isCollapsed: false,
            maxCards: 3,
            language: .zhHans,
            now: now
        )

        #expect(model.cards.map(\.id) == ["needs-user", "failed", "status-overflow"])
        #expect(model.cards[0].actionText == nil)
        #expect(model.cards[1].actionText == nil)
        #expect(model.cards[2].title == "还有 2 条状态")
    }

    @Test
    func idlePresentationWithoutCardsProducesNoBubbleCards() {
        let presentation = PetStatusPresentation(
            visualState: .idle,
            title: "空闲",
            isLoading: false,
            severity: .notice
        )

        let model = TaskPanelOverlayModel(
            presentation: presentation,
            isCollapsed: false,
            maxCards: 3
        )

        #expect(model.cards.isEmpty)
        #expect(model.visualState == .idle)
        #expect(model.isCollapsed == false)
    }

    @Test("complete cards omit metadata and status accessory")
    func completeCardOmitsMetadataAndStatusAccessory() {
        let now = Date(timeIntervalSince1970: 1_000)
        let presentation = PetStatusPresentation(
            visualState: .jumping,
            title: "已完成",
            isLoading: false,
            severity: .normal,
            activityCards: [
                PetActivityCard(
                    id: "done-1",
                    title: "完成任务",
                    state: .jumping,
                    sourceApp: "codex",
                    detail: "已完成命令",
                    severity: .normal,
                    updatedAt: now,
                    statusKind: .complete
                )
            ]
        )

        let model = TaskPanelOverlayModel(
            presentation: presentation,
            isCollapsed: false,
            maxCards: 3,
            language: .en,
            now: now
        )
        #expect(model.cards.count == 1)
        #expect(model.cards[0].metadataText == nil)
        #expect(model.cards[0].statusAccessoryText == nil)
        #expect(model.cards[0].accessibilityLabel == "完成任务, 已完成命令")
    }

    @Test("status panel hide records cards for removal animation")
    @MainActor
    func statusPanelHideRecordsRemovedCardIDs() {
        let view = TaskPanelOverlayView(frame: NSRect(x: 0, y: 0, width: 586, height: 630))
        view.update(
            model: TaskPanelOverlayModel(
                cards: [
                    TaskPanelCardModel(
                        id: "task-1",
                        title: "任务 1",
                        detail: "任务详情 1",
                        statusKind: .loading,
                        severity: .normal
                    ),
                    TaskPanelCardModel(
                        id: "task-2",
                        title: "任务 2",
                        detail: "任务详情 2",
                        statusKind: .loading,
                        severity: .normal
                    )
                ],
                isCollapsed: false,
                visualState: .running
            )
        )
        view.layoutSubtreeIfNeeded()

        #expect(view.debugLastRemovedCardIDs.isEmpty)

        view.setStatusPanelVisible(false)

        #expect(view.debugLastRemovedCardIDs == ["task-1", "task-2"])
    }

    @Test("ready fallback card uses a lower-interruption visual footprint")
    @MainActor
    func readyFallbackCardUsesLowerInterruptionVisualFootprint() {
        let readyView = TaskPanelOverlayView(frame: NSRect(x: 0, y: 0, width: 586, height: 630))
        readyView.update(
            model: TaskPanelOverlayModel(
                cards: [
                    TaskPanelCardModel(
                        id: "ready",
                        title: "AI提示-功能",
                        detail: "就绪",
                        statusKind: .complete,
                        severity: .normal,
                        displayMode: .quiet
                    )
                ],
                isCollapsed: false,
                visualState: .idle
            )
        )
        readyView.layoutSubtreeIfNeeded()

        let activeView = TaskPanelOverlayView(frame: NSRect(x: 0, y: 0, width: 586, height: 630))
        activeView.update(
            model: TaskPanelOverlayModel(
                cards: [
                    TaskPanelCardModel(
                        id: "running",
                        title: "完善 Codex Pet 功能",
                        detail: "正在执行测试",
                        statusKind: .loading,
                        severity: .normal
                    )
                ],
                isCollapsed: false,
                visualState: .running
            )
        )
        activeView.layoutSubtreeIfNeeded()

        #expect(readyView.debugCardFrame.height < activeView.debugCardFrame.height)
        #expect(readyView.debugCardFrame.height <= TaskPanelOverlayLayout.default.cardHeightWithoutDetail)
    }

    @Test("bubble placement changes task panel geometry around the pet")
    @MainActor
    func placementChangesGeometry() {
        let view = TaskPanelOverlayView(frame: NSRect(x: 0, y: 0, width: 586, height: 630))
        view.update(
            model: TaskPanelOverlayModel(
                cards: [
                    TaskPanelCardModel(
                        id: "status",
                        title: "Codex session",
                        detail: "工具: exec_command",
                        statusKind: .idle,
                        severity: .normal
                    )
                ],
                isCollapsed: false,
                visualState: .idle
            )
        )

        view.layoutSubtreeIfNeeded()
        let topCardFrame = view.debugCardFrame
        let topPetFrame = view.debugPetFrame
        #expect(topCardFrame.minY > topPetFrame.maxY)

        view.setPlacement(.left)
        view.layoutSubtreeIfNeeded()
        let leftCardFrame = view.debugCardFrame
        let leftPetFrame = view.debugPetFrame
        #expect(leftCardFrame.maxX < leftPetFrame.minX)

        view.setPlacement(.bottom)
        view.layoutSubtreeIfNeeded()
        let bottomCardFrame = view.debugCardFrame
        let bottomPetFrame = view.debugPetFrame
        #expect(bottomCardFrame.maxY < bottomPetFrame.minY)
    }

    @Test("status panel visibility does not hide pet content and shrinks estimated window")
    @MainActor
    func statusPanelVisibilityDoesNotHidePetContent() {
        let layout = TaskPanelOverlayLayout(petContentWidth: 212, taskPanelScale: 0.82)
        let panelSize = layout.estimatedWindowSize(
            placement: .top,
            isCollapsed: false,
            isTaskPanelVisible: true
        )
        let petOnlySize = layout.estimatedWindowSize(
            placement: .top,
            isCollapsed: false,
            isTaskPanelVisible: false
        )

        #expect(petOnlySize.width < panelSize.width)
        #expect(petOnlySize.height < panelSize.height)
        #expect(petOnlySize.width <= layout.petContentWidth + layout.resizeButtonSize + 32)

        let view = TaskPanelOverlayView(frame: NSRect(origin: .zero, size: petOnlySize))
        view.setLayout(layout)
        view.update(model: panelModelWithDetail)
        view.setStatusPanelVisible(false)
        view.layoutSubtreeIfNeeded()

        #expect(view.debugPetFrame.width > 0)
        #expect(view.debugCardFrame.height == 0)
        #expect(view.debugCollapseButtonFrame.isEmpty || view.collapseButton.isHidden)
    }

    @Test("estimated window height grows with visible card count")
    func estimatedWindowHeightGrowsWithVisibleCardCount() {
        let layout = TaskPanelOverlayLayout(petContentWidth: 212, taskPanelScale: 0.82)
        let oneCardSize = layout.estimatedWindowSize(
            placement: .top,
            isCollapsed: false,
            isTaskPanelVisible: true,
            visibleCardCount: 1
        )
        let threeCardSize = layout.estimatedWindowSize(
            placement: .top,
            isCollapsed: false,
            isTaskPanelVisible: true,
            visibleCardCount: 3
        )
        let collapsedSize = layout.estimatedWindowSize(
            placement: .top,
            isCollapsed: true,
            isTaskPanelVisible: true,
            visibleCardCount: 3
        )

        #expect(threeCardSize.height > oneCardSize.height + layout.cardHeightWithDetail)
        #expect(collapsedSize.height < threeCardSize.height)
    }

    @Test("top placement keeps pet and resize handle inside bounds with four cards")
    @MainActor
    func topPlacementKeepsPetAndResizeHandleInsideBoundsWithFourCards() {
        let layout = TaskPanelOverlayLayout(petContentWidth: 212, taskPanelScale: 0.82)
        let size = layout.estimatedWindowSize(
            placement: .top,
            isCollapsed: false,
            isTaskPanelVisible: true,
            visibleCardCount: 4
        )
        let view = TaskPanelOverlayView(frame: NSRect(origin: .zero, size: size))
        view.setLayout(layout)
        view.setPlacement(.top)
        view.update(model: TaskPanelOverlayModel(cards: fourRunningCards, isCollapsed: false, visualState: .running))
        view.layoutSubtreeIfNeeded()

        #expect(view.bounds.contains(view.debugPetFrame))
        #expect(view.bounds.contains(view.debugResizeButtonFrame))
        #expect(view.debugCardFrame.maxY <= view.bounds.maxY)
        #expect(view.debugCardFrame.minY >= view.debugPetFrame.maxY)
    }

    @Test("top placement uses stable pet layout anchor when card count changes")
    @MainActor
    func topPlacementUsesStablePetLayoutAnchorWhenCardCountChanges() {
        let layout = TaskPanelOverlayLayout(petContentWidth: 212, taskPanelScale: 0.82)
        let oneCardSize = layout.estimatedWindowSize(
            placement: .top,
            isCollapsed: false,
            isTaskPanelVisible: true,
            visibleCardCount: 1
        )
        let fourCardSize = layout.estimatedWindowSize(
            placement: .top,
            isCollapsed: false,
            isTaskPanelVisible: true,
            visibleCardCount: 4
        )
        let oneCardView = TaskPanelOverlayView(frame: NSRect(origin: .zero, size: oneCardSize))
        oneCardView.setLayout(layout)
        oneCardView.update(model: TaskPanelOverlayModel(cards: [fourRunningCards[0]], isCollapsed: false, visualState: .running))
        oneCardView.layoutSubtreeIfNeeded()

        let fourCardView = TaskPanelOverlayView(frame: NSRect(origin: .zero, size: fourCardSize))
        fourCardView.setLayout(layout)
        fourCardView.update(model: TaskPanelOverlayModel(cards: fourRunningCards, isCollapsed: false, visualState: .running))
        fourCardView.layoutSubtreeIfNeeded()

        #expect(abs(fourCardView.debugPetFrame.maxY - oneCardView.debugPetFrame.maxY) < 1)
        #expect(abs(fourCardView.debugPetFrame.minX - oneCardView.debugPetFrame.minX) < 1)
    }

    @Test("pet horizontal alignment moves pet under top task panel")
    @MainActor
    func petHorizontalAlignmentMovesPetUnderTopTaskPanel() {
        let view = TaskPanelOverlayView(frame: NSRect(x: 0, y: 0, width: 586, height: 630))
        view.update(model: panelModelWithDetail)
        view.setPlacement(.top)
        view.setPetHorizontalAlignment(.left)
        view.layoutSubtreeIfNeeded()
        let leftFrame = view.debugPetFrame
        let leftCardFrame = view.debugCardFrame

        view.setPetHorizontalAlignment(.right)
        view.layoutSubtreeIfNeeded()
        let rightFrame = view.debugPetFrame
        let rightCardFrame = view.debugCardFrame

        #expect(leftFrame.minX < rightFrame.minX)
        #expect(abs(leftFrame.minX - leftCardFrame.minX) < 1)
        #expect(abs(rightFrame.maxX - rightCardFrame.maxX) < 1)
    }

    @Test("right aligned pet remains flush with the task card after resizing")
    @MainActor
    func rightAlignedPetRemainsFlushWithTaskCardAfterResizing() {
        let view = TaskPanelOverlayView(frame: NSRect(x: 0, y: 0, width: 720, height: 680))
        view.update(model: panelModelWithDetail)
        view.setPlacement(.top)
        view.setPetHorizontalAlignment(.right)

        view.setLayout(TaskPanelOverlayLayout(petContentWidth: 212, taskPanelScale: 0.82))
        view.layoutSubtreeIfNeeded()
        #expect(abs(view.debugPetFrame.maxX - view.debugCardFrame.maxX) < 1)

        view.setLayout(TaskPanelOverlayLayout(petContentWidth: 320, taskPanelScale: 0.82))
        view.layoutSubtreeIfNeeded()
        #expect(abs(view.debugPetFrame.maxX - view.debugCardFrame.maxX) < 1)
    }

    @Test("bottom placement uses the same pet edge alignment as top placement")
    @MainActor
    func bottomPlacementUsesSamePetEdgeAlignmentAsTopPlacement() {
        let view = TaskPanelOverlayView(frame: NSRect(x: 0, y: 0, width: 720, height: 760))
        view.update(model: panelModelWithDetail)
        view.setPlacement(.bottom)

        view.setPetHorizontalAlignment(.left)
        view.layoutSubtreeIfNeeded()
        #expect(abs(view.debugPetFrame.minX - view.debugCardFrame.minX) < 1)

        view.setPetHorizontalAlignment(.right)
        view.layoutSubtreeIfNeeded()
        #expect(abs(view.debugPetFrame.maxX - view.debugCardFrame.maxX) < 1)
    }

    @Test("wide windows keep task cards at readable panel width")
    @MainActor
    func wideWindowsKeepReadableCardWidth() {
        let view = TaskPanelOverlayView(frame: NSRect(x: 0, y: 0, width: 2048, height: 630))
        view.update(
            model: TaskPanelOverlayModel(
                cards: [
                    TaskPanelCardModel(
                        id: "wide",
                        title: "Terminal debugging",
                        detail: "swift test",
                        statusKind: .critical,
                        severity: .critical
                    )
                ],
                isCollapsed: false,
                visualState: .failed
            )
        )

        view.layoutSubtreeIfNeeded()

        #expect(view.debugCardFrame.width <= 540)
    }

    @Test("wide top panels keep pet anchored near the task cards")
    @MainActor
    func wideTopPanelsKeepPetNearCards() {
        let view = TaskPanelOverlayView(frame: NSRect(x: 0, y: 0, width: 2048, height: 630))
        view.update(
            model: TaskPanelOverlayModel(
                cards: [
                    TaskPanelCardModel(
                        id: "wide",
                        title: "Terminal debugging",
                        detail: "swift test",
                        statusKind: .critical,
                        severity: .critical
                    )
                ],
                isCollapsed: false,
                visualState: .failed
            )
        )

        view.layoutSubtreeIfNeeded()

        #expect(view.debugPetFrame.maxX <= view.debugCardFrame.maxX)
        #expect(view.debugPetFrame.midX >= view.debugCardFrame.midX)
    }

    @Test("collapsed top panel docks the expand button to the pet")
    @MainActor
    func collapsedTopPanelDocksExpandButtonToPet() {
        let view = TaskPanelOverlayView(frame: NSRect(x: 0, y: 0, width: 586, height: 630))
        view.update(model: TaskPanelOverlayModel(
            cards: [
                TaskPanelCardModel(
                    id: "ready",
                    title: "AI提示-功能",
                    detail: "就绪",
                    statusKind: .complete,
                    severity: .normal,
                    displayMode: .quiet
                )
            ],
            isCollapsed: true,
            visualState: .idle
        ))

        view.layoutSubtreeIfNeeded()
        let petFrame = view.debugPetFrame
        let buttonFrame = view.debugCollapseButtonFrame

        #expect(buttonFrame.minX >= petFrame.midX)
        #expect(buttonFrame.maxX <= petFrame.maxX + 1)
        #expect(buttonFrame.minY < petFrame.maxY)
        #expect(buttonFrame.maxY > petFrame.midY)
    }

    @Test("layout sizing drives actual pet content width")
    @MainActor
    func layoutSizingDrivesPetContentWidth() {
        let view = TaskPanelOverlayView(frame: NSRect(x: 0, y: 0, width: 720, height: 680))
        view.setLayout(TaskPanelOverlayLayout(petContentWidth: 260, taskPanelScale: 0.82))
        view.update(
            model: TaskPanelOverlayModel(
                cards: [
                    TaskPanelCardModel(
                        id: "status",
                        title: "Codex session",
                        detail: "swift test",
                        statusKind: .loading,
                        severity: .normal
                    )
                ],
                isCollapsed: false,
                visualState: .running
            )
        )

        view.layoutSubtreeIfNeeded()

        #expect(abs(view.debugPetFrame.width - 260) < 1)
        #expect(abs(view.debugPetFrame.height - 291.2) < 1)
    }

    @Test("card reorder reuses views and records moved cards for animation")
    @MainActor
    func cardReorderReusesViewsAndRecordsMovedCardsForAnimation() {
        let view = TaskPanelOverlayView(frame: NSRect(x: 0, y: 0, width: 586, height: 630))
        view.update(
            model: TaskPanelOverlayModel(
                cards: [
                    TaskPanelCardModel(id: "first", title: "First", detail: "A", statusKind: .loading, severity: .normal),
                    TaskPanelCardModel(id: "second", title: "Second", detail: "B", statusKind: .warning, severity: .warning)
                ],
                isCollapsed: false,
                visualState: .running
            )
        )
        view.layoutSubtreeIfNeeded()
        let initialIdentifiers = view.debugCardViewObjectIdentifiers

        view.update(
            model: TaskPanelOverlayModel(
                cards: [
                    TaskPanelCardModel(id: "second", title: "Second", detail: "B updated", statusKind: .warning, severity: .warning),
                    TaskPanelCardModel(id: "first", title: "First", detail: "A updated", statusKind: .loading, severity: .normal)
                ],
                isCollapsed: false,
                visualState: .waiting
            )
        )

        #expect(view.debugCardViewObjectIdentifiers["first"] == initialIdentifiers["first"])
        #expect(view.debugCardViewObjectIdentifiers["second"] == initialIdentifiers["second"])
        #expect(Set(view.debugLastMovedCardIDs) == Set(["first", "second"]))
    }

    @Test("running cards use custom live status indicator instead of system spinner")
    @MainActor
    func runningCardsUseCustomLiveStatusIndicator() {
        let view = TaskPanelOverlayView(frame: NSRect(x: 0, y: 0, width: 586, height: 630))
        view.update(
            model: TaskPanelOverlayModel(
                cards: [
                    TaskPanelCardModel(
                        id: "running",
                        title: "正在验证界面",
                        detail: "正在检查真实界面",
                        statusKind: .loading,
                        severity: .normal
                    )
                ],
                isCollapsed: false,
                visualState: .running
            )
        )
        view.layoutSubtreeIfNeeded()

        #expect(view.recursiveSubviews(ofType: NSProgressIndicator.self).isEmpty)
    }

    @Test("task cards do not install a bottom streaming glow view")
    @MainActor
    func taskCardsDoNotInstallBottomStreamingGlowView() {
        let view = TaskPanelOverlayView(frame: NSRect(x: 0, y: 0, width: 586, height: 630))
        view.update(
            model: TaskPanelOverlayModel(
                cards: [
                    TaskPanelCardModel(
                        id: "running",
                        title: "正在验证界面",
                        detail: "Codex 正在输出多行内容，当前卡片不应该再出现底部滑动蓝色动画条。",
                        statusKind: .loading,
                        severity: .normal
                    )
                ],
                isCollapsed: false,
                visualState: .running
            )
        )
        view.layoutSubtreeIfNeeded()

        #expect(!view.debugRecursiveSubviewTypeNames.contains("StreamingOutputGlowView"))
    }

    @Test("text changes use typewriter animation without restarting for identical text")
    @MainActor
    func textChangesUseTypewriterAnimationWithoutRestartingForIdenticalText() {
        let view = TaskPanelOverlayView(frame: NSRect(x: 0, y: 0, width: 586, height: 630))
        let initialModel = TaskPanelOverlayModel(
            cards: [
                TaskPanelCardModel(
                    id: "running",
                    title: "正在实现浮窗",
                    detail: "正在执行初始检查，并准备更新状态文字。",
                    statusKind: .loading,
                    severity: .normal
                )
            ],
            isCollapsed: false,
            visualState: .running
        )
        let updatedModel = TaskPanelOverlayModel(
            cards: [
                TaskPanelCardModel(
                    id: "running",
                    title: "正在验证新的实时状态输出",
                    detail: "第一行 Codex 输出内容。第二行工具摘要。第三行终端运行摘要。第四行自然语言状态。",
                    statusKind: .loading,
                    severity: .normal
                )
            ],
            isCollapsed: false,
            visualState: .running
        )

        view.update(model: initialModel)
        view.layoutSubtreeIfNeeded()
        #expect(!view.debugFirstCardTitleIsTypewriterAnimating)
        #expect(!view.debugFirstCardDetailIsTypewriterAnimating)

        view.update(model: updatedModel)
        #expect(view.debugFirstCardTitleIsTypewriterAnimating)
        #expect(view.debugFirstCardDetailIsTypewriterAnimating)
        let titleGeneration = view.debugFirstCardTitleAnimationGeneration
        let detailGeneration = view.debugFirstCardDetailAnimationGeneration

        view.update(model: updatedModel)
        #expect(view.debugFirstCardTitleAnimationGeneration == titleGeneration)
        #expect(view.debugFirstCardDetailAnimationGeneration == detailGeneration)
    }

    @Test("only standard loading cards enable text shimmer")
    @MainActor
    func onlyStandardLoadingCardsEnableTextShimmer() {
        let view = TaskPanelOverlayView(frame: NSRect(x: 0, y: 0, width: 586, height: 630))
        view.update(
            model: TaskPanelOverlayModel(
                cards: [
                    TaskPanelCardModel(
                        id: "running",
                        title: "正在执行任务",
                        detail: "Codex 输出正在刷新",
                        statusKind: .loading,
                        severity: .normal
                    )
                ],
                isCollapsed: false,
                visualState: .running
            )
        )
        #expect(view.debugFirstCardTitleShimmerEnabled)
        #expect(view.debugFirstCardDetailShimmerEnabled)

        view.update(
            model: TaskPanelOverlayModel(
                cards: [
                    TaskPanelCardModel(
                        id: "prompt",
                        title: "需要确认",
                        detail: "请选择是否继续",
                        statusKind: .warning,
                        severity: .warning,
                        isUserPrompt: true,
                        promptText: "请选择是否继续"
                    )
                ],
                isCollapsed: false,
                visualState: .waiting
            )
        )
        #expect(!view.debugFirstCardTitleShimmerEnabled)
        #expect(!view.debugFirstCardDetailShimmerEnabled)

        view.update(
            model: TaskPanelOverlayModel(
                cards: [
                    TaskPanelCardModel(
                        id: "failed",
                        title: "终端命令失败",
                        detail: "swift test failed",
                        statusKind: .critical,
                        severity: .critical
                    )
                ],
                isCollapsed: false,
                visualState: .failed
            )
        )
        #expect(!view.debugFirstCardTitleShimmerEnabled)
        #expect(!view.debugFirstCardDetailShimmerEnabled)

        view.update(
            model: TaskPanelOverlayModel(
                cards: [
                    TaskPanelCardModel(
                        id: "complete",
                        title: "任务完成",
                        detail: "已完成",
                        statusKind: .complete,
                        severity: .normal
                    )
                ],
                isCollapsed: false,
                visualState: .idle
            )
        )
        #expect(!view.debugFirstCardTitleShimmerEnabled)
        #expect(!view.debugFirstCardDetailShimmerEnabled)
    }

    @Test("pet resizing keeps top-left anchored and handle follows bottom-right")
    @MainActor
    func petResizingKeepsTopLeftAnchoredAndHandleFollowsBottomRight() {
        let view = TaskPanelOverlayView(frame: NSRect(x: 0, y: 0, width: 720, height: 680))
        view.setLayout(TaskPanelOverlayLayout(petContentWidth: 212, taskPanelScale: 0.82))
        view.setPetHorizontalAlignment(.left)
        view.update(model: panelModelWithDetail)
        view.layoutSubtreeIfNeeded()
        let initialPetFrame = view.debugPetFrame

        view.setLayout(TaskPanelOverlayLayout(petContentWidth: 260, taskPanelScale: 0.82))
        view.layoutSubtreeIfNeeded()
        let resizedPetFrame = view.debugPetFrame
        let handleFrame = view.debugResizeButtonFrame

        #expect(abs(resizedPetFrame.minX - initialPetFrame.minX) < 1)
        #expect(abs(resizedPetFrame.maxY - initialPetFrame.maxY) < 1)
        #expect(resizedPetFrame.maxX > initialPetFrame.maxX)
        #expect(resizedPetFrame.minY < initialPetFrame.minY)
        #expect(abs(handleFrame.midX - resizedPetFrame.maxX) < 1)
        #expect(abs(handleFrame.midY - resizedPetFrame.minY) < 1)
    }

    @Test("right aligned pet resizing keeps the pet top-right anchored")
    @MainActor
    func rightAlignedPetResizingKeepsPetTopRightAnchored() {
        let view = TaskPanelOverlayView(frame: NSRect(x: 0, y: 0, width: 720, height: 680))
        view.setLayout(TaskPanelOverlayLayout(petContentWidth: 212, taskPanelScale: 0.82))
        view.setPetHorizontalAlignment(.right)
        view.update(model: panelModelWithDetail)
        view.layoutSubtreeIfNeeded()
        let initialPetFrame = view.debugPetFrame

        view.setLayout(TaskPanelOverlayLayout(petContentWidth: 260, taskPanelScale: 0.82))
        view.layoutSubtreeIfNeeded()
        let resizedPetFrame = view.debugPetFrame

        #expect(abs(resizedPetFrame.maxX - initialPetFrame.maxX) < 1)
        #expect(abs(resizedPetFrame.maxY - initialPetFrame.maxY) < 1)
        #expect(resizedPetFrame.minX < initialPetFrame.minX)
        #expect(resizedPetFrame.minY < initialPetFrame.minY)
    }

    @Test("task panel scale compacts cards and controls")
    @MainActor
    func taskPanelScaleCompactsCardsAndControls() {
        let compact = TaskPanelOverlayView(frame: NSRect(x: 0, y: 0, width: 720, height: 680))
        compact.setLayout(TaskPanelOverlayLayout(petContentWidth: 212, taskPanelScale: 0.82))
        compact.update(model: panelModelWithDetail)
        compact.layoutSubtreeIfNeeded()

        let full = TaskPanelOverlayView(frame: NSRect(x: 0, y: 0, width: 720, height: 680))
        full.setLayout(TaskPanelOverlayLayout(petContentWidth: 212, taskPanelScale: 1.0))
        full.update(model: panelModelWithDetail)
        full.layoutSubtreeIfNeeded()

        #expect(compact.debugCardFrame.width < full.debugCardFrame.width)
        #expect(compact.debugCardFrame.height < full.debugCardFrame.height)
        #expect(compact.debugResizeButtonFrame.width < full.debugResizeButtonFrame.width)
        #expect(compact.debugCollapseButtonFrame.width < full.debugCollapseButtonFrame.width)
    }

    @Test("minimum task panel scale uses dense prompt card metrics")
    func minimumTaskPanelScaleUsesDensePromptCardMetrics() {
        let compact = TaskPanelOverlayLayout(
            petContentWidth: 212,
            taskPanelScale: OverlayPreferences.minimumTaskPanelScale
        )

        #expect(compact.cardWidth <= 300)
        #expect(compact.cardHeightWithDetail <= 76)
        #expect(compact.cardCornerRadius <= 8)
        #expect(compact.titleFontSize <= 12)
        #expect(compact.detailFontSize <= 10)
        #expect(compact.contentInset <= 8)
        #expect(compact.statusIndicatorSize <= 14)
    }

    @Test("task cards pin title near top-left and allow four detail lines")
    @MainActor
    func taskCardsPinTitleNearTopLeftAndAllowFourDetailLines() {
        let view = TaskPanelOverlayView(frame: NSRect(x: 0, y: 0, width: 720, height: 680))
        view.setLayout(TaskPanelOverlayLayout(petContentWidth: 212, taskPanelScale: 0.82))
        view.update(
            model: TaskPanelOverlayModel(
                cards: [
                    TaskPanelCardModel(
                        id: "codex-output",
                        title: "主界面布局",
                        detail: "第一行输出。第二行输出。第三行输出。第四行输出。第五行应该被截断显示。",
                        statusKind: .loading,
                        severity: .normal
                    )
                ],
                isCollapsed: false,
                visualState: .running
            )
        )
        view.layoutSubtreeIfNeeded()

        let cardFrame = view.debugCardFrame
        let titleFrame = view.debugFirstCardTitleFrame
        #expect(abs(titleFrame.minX - (cardFrame.minX + 10)) <= 3)
        #expect(cardFrame.maxY - titleFrame.maxY <= 12)
        #expect(view.debugFirstCardDetailMaximumNumberOfLines == 4)
        #expect(view.debugFirstCardDetailLineBreakMode == .byWordWrapping)
    }

    @Test("card height grows when detail expands to four lines")
    @MainActor
    func cardHeightGrowsWhenDetailExpandsToFourLines() {
        let layout = TaskPanelOverlayLayout(petContentWidth: 212, taskPanelScale: 0.82)
        let view = TaskPanelOverlayView(frame: NSRect(x: 0, y: 0, width: 720, height: 720))
        view.setLayout(layout)
        view.update(
            model: TaskPanelOverlayModel(
                cards: [
                    TaskPanelCardModel(
                        id: "codex-output",
                        title: "优化 Codex 气泡状态显示",
                        detail: "短状态",
                        statusKind: .loading,
                        severity: .normal,
                        metadataText: "codex · 运行中 · 刚刚"
                    )
                ],
                isCollapsed: false,
                visualState: .running
            )
        )
        view.layoutSubtreeIfNeeded()
        let shortHeight = view.debugCardFrame.height

        view.update(
            model: TaskPanelOverlayModel(
                cards: [
                    TaskPanelCardModel(
                        id: "codex-output",
                        title: "优化 Codex 气泡状态显示",
                        detail: "我接下来会同时补齐关闭按钮命中、窗口高度跟随正文扩展、四行正文排版和状态刷新回归测试，避免内容由少变多时互相覆盖。还会继续检查右侧运行状态是否只占据右上角，确保灰色详情可以在状态文本下方获得更宽的阅读区域，而不是被整块状态容器提前截断。",
                        statusKind: .loading,
                        severity: .normal,
                        metadataText: "codex · 运行中 · 刚刚"
                    )
                ],
                isCollapsed: false,
                visualState: .running
            )
        )
        view.layoutSubtreeIfNeeded()
        let expandedHeight = view.debugCardFrame.height

        #expect(expandedHeight > shortHeight)
        #expect(view.debugFirstCardDetailMaximumNumberOfLines == 4)
        #expect(view.debugFirstCardDetailLineBreakMode == .byWordWrapping)
    }

    @Test("task cards show compact metadata when available")
    @MainActor
    func taskCardsShowCompactMetadataWhenAvailable() {
        let view = TaskPanelOverlayView(frame: NSRect(x: 0, y: 0, width: 720, height: 680))
        view.update(
            model: TaskPanelOverlayModel(
                cards: [
                    TaskPanelCardModel(
                        id: "running",
                        title: "正在处理 Codex 任务",
                        detail: "正在运行 swift test",
                        statusKind: .loading,
                        severity: .normal,
                        metadataText: "codex · 刚刚"
                    )
                ],
                isCollapsed: false,
                visualState: .running
            )
        )
        view.layoutSubtreeIfNeeded()

        #expect(view.debugFirstCardMetadataText == "codex · 刚刚")
        #expect(view.debugFirstCardMetadataHidden == false)

        view.update(
            model: TaskPanelOverlayModel(
                cards: [
                    TaskPanelCardModel(
                        id: "ready",
                        title: "AI提示-功能",
                        detail: "就绪",
                        statusKind: .complete,
                        severity: .normal,
                        displayMode: .quiet
                    )
                ],
                isCollapsed: false,
                visualState: .idle
            )
        )

        #expect(view.debugFirstCardMetadataHidden)
    }

    @Test("task card dismiss control reports dismissal key")
    @MainActor
    func taskCardDismissControlReportsDismissalKey() {
        let view = TaskPanelOverlayView(frame: NSRect(x: 0, y: 0, width: 720, height: 680))
        var dismissedKey: String?
        view.onDismissCard = { dismissedKey = $0 }
        view.update(
            model: TaskPanelOverlayModel(
                cards: [
                    TaskPanelCardModel(
                        id: "running-codex",
                        dismissalKey: "terminal-session:s1",
                        title: "正在实现浮窗",
                        detail: "正在收紧布局",
                        statusKind: .loading,
                        severity: .normal
                    )
                ],
                isCollapsed: false,
                visualState: .running
            )
        )
        view.layoutSubtreeIfNeeded()

        #expect(view.debugPerformDismissFirstCard())
        #expect(dismissedKey == "terminal-session:s1")
    }

    @Test("quiet cards expose and keep dismiss control while hovered")
    @MainActor
    func quietCardsExposeAndKeepDismissControlWhileHovered() {
        let view = TaskPanelOverlayView(frame: NSRect(x: 0, y: 0, width: 720, height: 680))
        var dismissedID: String?
        view.onDismissCard = { dismissedID = $0 }
        view.update(
            model: TaskPanelOverlayModel(
                cards: [
                    TaskPanelCardModel(
                        id: "quiet-codex",
                        title: "优化 Codex 气泡状态显示",
                        detail: nil,
                        statusKind: .loading,
                        severity: .normal,
                        displayMode: .quiet
                    )
                ],
                isCollapsed: false,
                visualState: .running
            )
        )
        view.layoutSubtreeIfNeeded()
        #expect(view.debugFirstCardDismissButtonHidden)

        view.debugSetFirstCardPointerInside(true)
        #expect(!view.debugFirstCardDismissButtonHidden)
        #expect(view.debugFirstCardDismissButtonFrame.width >= 34)
        #expect(view.debugFirstCardDismissButtonFrame.height >= 34)

        view.update(
            model: TaskPanelOverlayModel(
                cards: [
                    TaskPanelCardModel(
                        id: "quiet-codex",
                        title: "优化 Codex 气泡状态显示",
                        detail: nil,
                        statusKind: .loading,
                        severity: .normal,
                        displayMode: .quiet
                    )
                ],
                isCollapsed: false,
                visualState: .running
            )
        )
        view.layoutSubtreeIfNeeded()

        #expect(!view.debugFirstCardDismissButtonHidden)
        #expect(view.debugPerformDismissFirstCard())
        #expect(dismissedID == "quiet-codex")
    }

    @Test("default floating controls stay visually secondary")
    @MainActor
    func defaultFloatingControlsStayVisuallySecondary() {
        let layout = TaskPanelOverlayLayout.default
        let view = TaskPanelOverlayView(frame: NSRect(x: 0, y: 0, width: 586, height: 630))

        #expect(layout.collapseButtonSize <= 38)
        #expect(layout.resizeButtonSize <= 30)
        #expect(view.debugCollapseButtonAlpha <= 0.5)
        #expect(view.debugResizeButtonAlpha <= 0.5)

        view.debugSetPointerInside(true)

        #expect(view.debugCollapseButtonAlpha == 1)
        #expect(view.debugResizeButtonAlpha == 1)
    }

    @Test("floating controls expose discoverable semantic labels")
    @MainActor
    func floatingControlsExposeDiscoverableSemanticLabels() {
        let collapseButton = RoundIconButtonView(kind: .collapse)
        let resizeButton = RoundIconButtonView(kind: .resize)

        #expect(collapseButton.isAccessibilityElement())
        #expect(resizeButton.isAccessibilityElement())
        #expect(collapseButton.toolTip == "收起状态面板")
        #expect(collapseButton.accessibilityLabel() == "收起状态面板")

        collapseButton.setCollapsed(true)

        #expect(collapseButton.toolTip == "展开状态面板")
        #expect(collapseButton.accessibilityLabel() == "展开状态面板")
        #expect(resizeButton.toolTip == "调整桌宠大小")
        #expect(resizeButton.accessibilityLabel() == "调整桌宠大小")
    }

    @Test("collapse control exposes an executable accessibility press action")
    @MainActor
    func collapseControlExposesExecutableAccessibilityPressAction() {
        let collapseButton = RoundIconButtonView(kind: .collapse)
        var pressCount = 0
        collapseButton.onAccessibilityPress = {
            pressCount += 1
        }

        #expect(collapseButton.accessibilityPerformPress())
        #expect(pressCount == 1)

        let resizeButton = RoundIconButtonView(kind: .resize)
        #expect(!resizeButton.accessibilityPerformPress())
    }

    @Test("resize handle follows bottom-right diagonal direction")
    func resizeHandleFollowsBottomRightDiagonalDirection() {
        #expect(TaskPanelOverlayLayout.petContentWidthDelta(forMouseDelta: NSPoint(x: 40, y: -40)) == 40)
        #expect(TaskPanelOverlayLayout.petContentWidthDelta(forMouseDelta: NSPoint(x: -40, y: 40)) == -40)
        #expect(TaskPanelOverlayLayout.petContentWidthDelta(forMouseDelta: NSPoint(x: 40, y: 0)) == 20)
        #expect(TaskPanelOverlayLayout.petContentWidthDelta(forMouseDelta: NSPoint(x: 0, y: -40)) == 20)
    }

    @Test("left placement preserves readable card width")
    @MainActor
    func leftPlacementUsesConfiguredCardWidth() {
        let view = TaskPanelOverlayView(frame: NSRect(x: 0, y: 0, width: 820, height: 630))
        view.setLayout(TaskPanelOverlayLayout(petContentWidth: 212, taskPanelScale: 0.82))
        view.update(
            model: TaskPanelOverlayModel(
                cards: [
                    TaskPanelCardModel(
                        id: "left",
                        title: "终端排错",
                        detail: "终端命令失败",
                        statusKind: .critical,
                        severity: .critical
                    )
                ],
                isCollapsed: false,
                visualState: .failed
            )
        )
        view.setPlacement(.left)
        view.layoutSubtreeIfNeeded()

        #expect(abs(view.debugCardFrame.width - TaskPanelOverlayLayout.default.cardWidth) < 1)
        #expect(view.debugCardFrame.maxX < view.debugPetFrame.minX)
    }

    @MainActor
    private var panelModelWithDetail: TaskPanelOverlayModel {
        TaskPanelOverlayModel(
            cards: [
                TaskPanelCardModel(
                    id: "status",
                    title: "Codex session",
                    detail: "工具: exec_command",
                    statusKind: .idle,
                    severity: .normal
                )
            ],
            isCollapsed: false,
            visualState: .idle
        )
    }

    private var fourRunningCards: [TaskPanelCardModel] {
        (0..<4).map { index in
            TaskPanelCardModel(
                id: "running-\(index)",
                title: "正在运行任务 \(index + 1)",
                detail: "Codex 输出内容第 \(index + 1) 条",
                statusKind: .loading,
                severity: .normal
            )
        }
    }

    @Test
    func cardMetadataSummarizesChineseStatusSourceAndAge() {
        let now = Date(timeIntervalSince1970: 1_000)
        let presentation = PetStatusPresentation(
            visualState: .failed,
            title: "失败",
            activityCards: [
                PetActivityCard(
                    id: "terminal-failure",
                    title: "终端命令失败",
                    state: .failed,
                    sourceApp: "terminal",
                    detail: "swift test",
                    severity: .critical,
                    updatedAt: now.addingTimeInterval(-125),
                    statusKind: .critical
                )
            ]
        )

        let model = TaskPanelOverlayModel(
            presentation: presentation,
            isCollapsed: false,
            maxCards: 3,
            language: .zhHans,
            now: now
        )

        #expect(model.cards[0].metadataText == "Terminal · 失败 · 2 分钟前")
        #expect(model.cards[0].statusAccessoryText == "失败 · 2 分钟前")
        #expect(model.cards[0].accessibilityLabel == "终端命令失败，Terminal，失败，2 分钟前")
    }

    @Test
    func cardMetadataSupportsEnglishRunningStatus() {
        let now = Date(timeIntervalSince1970: 1_000)
        let presentation = PetStatusPresentation(
            visualState: .running,
            title: "Running",
            activityCards: [
                PetActivityCard(
                    id: "codex-running",
                    title: "Refactor overlay",
                    state: .running,
                    sourceApp: "codex",
                    detail: nil,
                    severity: .normal,
                    updatedAt: now.addingTimeInterval(-12),
                    statusKind: .loading
                )
            ]
        )

        let model = TaskPanelOverlayModel(
            presentation: presentation,
            isCollapsed: false,
            maxCards: 3,
            language: .en,
            now: now
        )

        #expect(model.cards[0].metadataText == nil)
        #expect(model.cards[0].statusAccessoryText == "Codex · Running · just now")
        #expect(model.cards[0].accessibilityLabel == "Refactor overlay, Codex, Running, just now")
    }

    @Test("Codex running metadata moves to the right status accessory")
    func codexRunningMetadataMovesToRightStatusAccessory() {
        let now = Date(timeIntervalSince1970: 1_000)
        let presentation = PetStatusPresentation(
            visualState: .running,
            title: "运行中",
            activityCards: [
                PetActivityCard(
                    id: "codex-running",
                    title: "正在处理 Codex 任务",
                    state: .running,
                    sourceApp: "codex",
                    detail: "正在检查真实界面",
                    severity: .normal,
                    updatedAt: now,
                    statusKind: .loading
                )
            ]
        )

        let model = TaskPanelOverlayModel(
            presentation: presentation,
            isCollapsed: false,
            maxCards: 3,
            language: .zhHans,
            now: now
        )

        #expect(model.cards[0].metadataText == nil)
        #expect(model.cards[0].statusAccessoryText == "Codex · 运行中 · 刚刚")
        #expect(model.cards[0].accessibilityLabel == "正在处理 Codex 任务，Codex，运行中，刚刚")
    }

    @Test("status accessory is laid out left of the right status indicator")
    @MainActor
    func statusAccessoryIsLaidOutLeftOfRightStatusIndicator() {
        let view = TaskPanelOverlayView(frame: NSRect(x: 0, y: 0, width: 720, height: 680))
        view.update(
            model: TaskPanelOverlayModel(
                cards: [
                    TaskPanelCardModel(
                        id: "running",
                        title: "正在处理 Codex 任务",
                        detail: "正在检查真实界面",
                        statusKind: .loading,
                        severity: .normal,
                        displayMode: .standard,
                        statusAccessoryText: "Codex · 运行中 · 刚刚"
                    )
                ],
                isCollapsed: false,
                visualState: .running
            )
        )
        view.layoutSubtreeIfNeeded()

        #expect(view.debugFirstCardMetadataHidden)
        #expect(view.debugFirstCardStatusAccessoryText == "Codex · 运行中 · 刚刚")
        #expect(view.debugFirstCardStatusAccessoryFrame.maxX <= view.debugFirstCardStatusIndicatorFrame.minX)
        #expect(abs(view.debugFirstCardStatusAccessoryFrame.midY - view.debugFirstCardStatusIndicatorFrame.midY) < 1)
        #expect(view.debugFirstCardTextFrame.maxX > view.debugFirstCardStatusAccessoryFrame.minX)
    }

    @Test("waiting reply cards show needs reply in right status accessory")
    func waitingReplyCardsShowNeedsReplyInRightStatusAccessory() {
        let now = Date(timeIntervalSince1970: 1_000)
        let presentation = PetStatusPresentation(
            visualState: .waiting,
            title: "等待输入",
            activityCards: [
                PetActivityCard(
                    id: "g-codex-question",
                    title: "G-Codex",
                    state: .waiting,
                    sourceApp: "codex",
                    detail: "请选择下一步修复策略",
                    responseRequirement: .needsReply,
                    severity: .warning,
                    updatedAt: now,
                    statusKind: .warning
                )
            ]
        )

        let model = TaskPanelOverlayModel(
            presentation: presentation,
            isCollapsed: false,
            maxCards: 3,
            language: .zhHans,
            now: now
        )

        #expect(model.cards[0].isUserPrompt)
        #expect(model.cards[0].promptText == "需要你处理：请选择下一步修复策略")
        #expect(model.cards[0].statusAccessoryText == "需要回复 · 刚刚")
        #expect(model.cards[0].metadataText == "Codex · 等待 · 刚刚")
    }

    @Test("approval wait cards show approval in right status accessory")
    func approvalWaitCardsShowApprovalInRightStatusAccessory() {
        let now = Date(timeIntervalSince1970: 1_000)
        let presentation = PetStatusPresentation(
            visualState: .waiting,
            title: "等待确认",
            activityCards: [
                PetActivityCard(
                    id: "approval",
                    title: "Run command",
                    state: .waiting,
                    sourceApp: "codex",
                    detail: "需要执行命令权限",
                    responseRequirement: .needsApproval,
                    severity: .warning,
                    updatedAt: now,
                    statusKind: .warning
                )
            ]
        )

        let model = TaskPanelOverlayModel(
            presentation: presentation,
            isCollapsed: false,
            language: .zhHans,
            now: now
        )

        #expect(model.cards[0].statusAccessoryText == "等待确认 · 刚刚")
    }

    @Test("attention cards are reserved before overflow truncation")
    func attentionCardsAreReservedBeforeOverflowTruncation() {
        let now = Date(timeIntervalSince1970: 1_000)
        let presentation = PetStatusPresentation(
            visualState: .waiting,
            title: "等待输入",
            activityCards: [
                PetActivityCard(id: "run-1", title: "运行 1", state: .running, sourceApp: "codex", severity: .normal, updatedAt: now, statusKind: .loading),
                PetActivityCard(id: "run-2", title: "运行 2", state: .running, sourceApp: "codex", severity: .normal, updatedAt: now, statusKind: .loading),
                PetActivityCard(id: "run-3", title: "运行 3", state: .running, sourceApp: "codex", severity: .normal, updatedAt: now, statusKind: .loading),
                PetActivityCard(
                    id: "reply",
                    title: "G-Codex",
                    state: .waiting,
                    sourceApp: "codex",
                    detail: "请选择下一步修复策略",
                    responseRequirement: .needsReply,
                    severity: .warning,
                    updatedAt: now,
                    statusKind: .warning
                )
            ]
        )

        let model = TaskPanelOverlayModel(
            presentation: presentation,
            isCollapsed: false,
            maxCards: 3,
            language: .zhHans,
            now: now
        )

        #expect(model.cards.map(\.id) == ["reply", "run-1", "status-overflow"])
        #expect(model.cards[0].statusAccessoryText == "需要回复 · 刚刚")
    }

    @Test("running cards animate the custom Placebo status indicator")
    @MainActor
    func runningCardsAnimateCustomPlaceboStatusIndicator() {
        let view = TaskPanelOverlayView(frame: NSRect(x: 0, y: 0, width: 586, height: 630))
        view.update(
            model: TaskPanelOverlayModel(
                cards: [
                    TaskPanelCardModel(
                        id: "running",
                        title: "正在验证界面",
                        detail: "正在检查真实界面",
                        statusKind: .loading,
                        severity: .normal,
                        displayMode: .standard,
                        statusAccessoryText: "Codex · 运行中 · 刚刚"
                    )
                ],
                isCollapsed: false,
                visualState: .running
            )
        )
        view.layoutSubtreeIfNeeded()

        #expect(view.debugFirstCardStatusIndicatorIsAnimating)
        #expect(view.recursiveSubviews(ofType: NSProgressIndicator.self).isEmpty)
    }

    @Test("non-running cards do not animate the custom status indicator")
    @MainActor
    func nonRunningCardsDoNotAnimateCustomStatusIndicator() {
        let view = TaskPanelOverlayView(frame: NSRect(x: 0, y: 0, width: 586, height: 630))
        view.update(
            model: TaskPanelOverlayModel(
                cards: [
                    TaskPanelCardModel(
                        id: "waiting",
                        title: "等待确认",
                        detail: "请选择下一步",
                        statusKind: .warning,
                        severity: .warning,
                        displayMode: .standard,
                        statusAccessoryText: "需要回复 · 刚刚"
                    )
                ],
                isCollapsed: false,
                visualState: .waiting
            )
        )

        #expect(!view.debugFirstCardStatusIndicatorIsAnimating)
    }

    @Test
    func attentionCardsExposeSuggestedAction() {
        let now = Date(timeIntervalSince1970: 1_000)
        let presentation = PetStatusPresentation(
            visualState: .failed,
            title: "失败",
            severity: .critical,
            suggestedAction: "查看最近错误输出",
            activityCards: [
                PetActivityCard(
                    id: "failed",
                    title: "终端命令失败",
                    state: .failed,
                    sourceApp: "terminal",
                    detail: "swift test",
                    severity: .critical,
                    updatedAt: now,
                    statusKind: .critical
                ),
                PetActivityCard(
                    id: "running",
                    title: "继续整理文档",
                    state: .running,
                    sourceApp: "codex",
                    detail: nil,
                    severity: .normal,
                    updatedAt: now,
                    statusKind: .loading
                )
            ]
        )

        let model = TaskPanelOverlayModel(
            presentation: presentation,
            isCollapsed: false,
            maxCards: 3,
            language: .zhHans,
            now: now
        )

        #expect(model.cards.first { $0.id == "failed" }?.actionText == "查看最近错误输出")
        #expect(model.cards.first { $0.id == "failed" }?.accessibilityLabel.contains("查看最近错误输出") == true)
        #expect(model.cards.first { $0.id == "running" }?.actionText == nil)
    }

    @Test
    func onlyPrimaryAttentionCardShowsSuggestedAction() {
        let now = Date(timeIntervalSince1970: 1_000)
        let presentation = PetStatusPresentation(
            visualState: .failed,
            title: "失败",
            severity: .critical,
            suggestedAction: "查看最近错误输出",
            activityCards: [
                PetActivityCard(
                    id: "primary",
                    title: "当前任务失败",
                    state: .failed,
                    sourceApp: "codex",
                    detail: "终端命令失败",
                    severity: .critical,
                    updatedAt: now,
                    statusKind: .critical
                ),
                PetActivityCard(
                    id: "secondary",
                    title: "Terminal debugging",
                    state: .failed,
                    sourceApp: "terminal",
                    detail: "终端命令失败",
                    severity: .critical,
                    updatedAt: now.addingTimeInterval(-60),
                    statusKind: .critical
                )
            ]
        )

        let model = TaskPanelOverlayModel(
            presentation: presentation,
            isCollapsed: false,
            maxCards: 2,
            language: .zhHans,
            now: now
        )

        #expect(model.cards[0].actionText == "查看最近错误输出")
        #expect(model.cards[1].actionText == nil)
    }

    @Test
    func cardsCompactLongMultilineTextForOverlayDisplay() {
        let longTitle = """
        /goal 桌宠的通知气泡功能加强：首先是我想让它的那个通知横幅可以选择悬浮在人物的。头顶上？
        还是左边？还是在下边？然后主要的横幅显示点还是标题以 Codex 那边的会话标题为主
        """
        let longDetail = """
        cd '/Users/tashima_meru/Develop/Open-Coding-Desktop-Pet' && swift run petctl recipe --pet-id 'coding-agent-pet' > asset-recipe.json
        """
        let presentation = PetStatusPresentation(
            visualState: .running,
            title: "running",
            activityCards: [
                PetActivityCard(
                    id: "long",
                    title: longTitle,
                    state: .running,
                    sourceApp: "codex",
                    detail: longDetail,
                    severity: .normal,
                    updatedAt: Date(timeIntervalSince1970: 1_000),
                    statusKind: .loading
                )
            ]
        )

        let model = TaskPanelOverlayModel(
            presentation: presentation,
            isCollapsed: false,
            language: .zhHans,
            now: Date(timeIntervalSince1970: 1_000)
        )

        #expect(!model.cards[0].title.contains("\n"))
        #expect(!((model.cards[0].detail ?? "").contains("\n")))
        #expect(model.cards[0].title.count <= 72)
        #expect((model.cards[0].detail ?? "").count <= 320)
    }

    @Test
    func waitingCardsExposeUserPromptOverride() {
        let now = Date(timeIntervalSince1970: 1_000)
        let presentation = PetStatusPresentation(
            visualState: .waiting,
            title: "等待输入",
            activityCards: [
                PetActivityCard(
                    id: "question",
                    title: "Plan Mode question",
                    state: .waiting,
                    sourceApp: "codex",
                    detail: "请选择下一步修复策略",
                    severity: .warning,
                    updatedAt: now,
                    statusKind: .warning
                )
            ]
        )

        let model = TaskPanelOverlayModel(
            presentation: presentation,
            isCollapsed: false,
            language: .zhHans,
            now: now
        )

        #expect(model.cards[0].isUserPrompt)
        #expect(model.cards[0].promptText == "需要你处理：请选择下一步修复策略")
        #expect(model.cards[0].accessibilityLabel.contains("需要你处理"))
    }
}

private extension NSView {
    func recursiveSubviews<T: NSView>(ofType type: T.Type) -> [T] {
        subviews.flatMap { subview -> [T] in
            let direct = (subview as? T).map { [$0] } ?? []
            return direct + subview.recursiveSubviews(ofType: type)
        }
    }
}
