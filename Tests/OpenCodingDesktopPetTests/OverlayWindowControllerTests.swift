import AppKit
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("OverlayWindowController")
@MainActor
struct OverlayWindowControllerTests {
    @Test("context menu exposes settings and invokes the settings callback")
    func contextMenuOpensSettings() {
        var openSettingsCalls = 0
        let controller = OverlayWindowController(
            preferences: .default,
            onOpenSettings: { openSettingsCalls += 1 }
        )

        #expect(controller.contextMenuTitles(language: .zhHans).contains("设置"))
        #expect(controller.contextMenuTitles(language: .en).contains("Open Settings"))
        #expect(controller.contextMenuTitles(language: .zhHans).contains("重置窗口布局"))
        #expect(controller.contextMenuTitles(language: .en).contains("Reset Window Layout"))

        controller.invokeContextMenuOpenSettings()

        #expect(openSettingsCalls == 1)
    }

    @Test("reset window layout restores frame and panel sizing without changing data preferences")
    func resetWindowLayoutRestoresFrameAndPanelSizing() {
        var preferences = OverlayPreferences.default
        preferences.frame = CodableRect(x: 48, y: 64, width: 820, height: 700)
        preferences.language = .en
        preferences.codexHomePath = "/tmp/codex-home"
        preferences.selectedPetID = "meru"
        preferences.statusBubblePlacement = .left
        preferences.petHorizontalAlignment = .left
        preferences.isTaskPanelCollapsed = true
        preferences.petContentWidth = 340
        preferences.taskPanelScale = 1.2
        preferences.animationContentScale = 2.0
        var persisted: OverlayPreferences?
        let controller = OverlayWindowController(
            preferences: preferences,
            onInteractionEnd: { persisted = $0 }
        )
        controller.show(animationView: NSView(frame: NSRect(x: 0, y: 0, width: 100, height: 100)))

        let reset = controller.resetWindowLayout(to: preferences)

        #expect(reset.frame.width == controller.currentFrame.width)
        #expect(reset.frame.height == controller.currentFrame.height)
        #expect(reset.frame.width < preferences.frame.width)
        #expect(reset.frame.height < preferences.frame.height)
        #expect(reset.statusBubblePlacement == .top)
        #expect(reset.petContentWidth == OverlayPreferences.defaultPetContentWidth)
        #expect(reset.taskPanelScale == OverlayPreferences.defaultTaskPanelScale)
        #expect(reset.animationContentScale == OverlayPreferences.defaultAnimationContentScale)
        #expect(reset.codexHomePath == "/tmp/codex-home")
        #expect(reset.selectedPetID == "meru")
        #expect(persisted?.frame == reset.frame)
    }

    @Test("resize handle accessibility press resets pet size and persists preferences")
    func resizeHandleAccessibilityPressResetsPetSize() {
        var preferences = OverlayPreferences.default
        preferences.petContentWidth = 260
        var persisted: OverlayPreferences?
        let controller = OverlayWindowController(
            preferences: preferences,
            onInteractionEnd: { persisted = $0 }
        )
        controller.show(animationView: NSView(frame: NSRect(x: 0, y: 0, width: 100, height: 100)))

        #expect(controller.invokeResizeHandleAccessibilityPress())

        #expect(persisted?.petContentWidth == OverlayPreferences.defaultPetContentWidth)
        #expect(persisted?.frame.width == controller.currentFrame.width)
        #expect(persisted?.frame.height == controller.currentFrame.height)
    }

    @Test("hidden resize handle does not expose a reset action")
    func hiddenResizeHandleDoesNotExposeResetAction() {
        var preferences = OverlayPreferences.default
        preferences.showResizeHandle = false
        let controller = OverlayWindowController(preferences: preferences)
        controller.show(animationView: NSView(frame: NSRect(x: 0, y: 0, width: 100, height: 100)))

        #expect(!controller.invokeResizeHandleAccessibilityPress())
    }

    @Test("task panel update resizes window for multiple cards")
    func taskPanelUpdateResizesWindowForMultipleCards() {
        let controller = OverlayWindowController(preferences: .default)
        controller.show(animationView: NSView(frame: NSRect(x: 0, y: 0, width: 100, height: 100)))
        let initialHeight = controller.currentFrame.height
        let initialPetTopLeft = controller.debugPetTopLeftScreenPoint!

        controller.updateTaskPanel(
            model: TaskPanelOverlayModel(
                cards: fourRunningCards,
                isCollapsed: false,
                visualState: .running
            ),
            isVisible: true
        )

        #expect(controller.currentFrame.height > initialHeight)
        let updatedPetTopLeft = controller.debugPetTopLeftScreenPoint!
        #expect(abs(updatedPetTopLeft.x - initialPetTopLeft.x) < 1)
        #expect(abs(updatedPetTopLeft.y - initialPetTopLeft.y) < 1)
    }

    @Test("single card detail growth resizes window from the pet anchor")
    func singleCardDetailGrowthResizesWindowFromPetAnchor() {
        let controller = OverlayWindowController(preferences: .default)
        controller.show(animationView: NSView(frame: NSRect(x: 0, y: 0, width: 100, height: 100)))
        controller.updateTaskPanel(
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
            ),
            isVisible: true
        )
        let shortHeight = controller.currentFrame.height
        let petTopLeft = controller.debugPetTopLeftScreenPoint!

        controller.updateTaskPanel(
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
            ),
            isVisible: true
        )

        #expect(controller.currentFrame.height > shortHeight + 8)
        let updatedPetTopLeft = controller.debugPetTopLeftScreenPoint!
        #expect(abs(updatedPetTopLeft.x - petTopLeft.x) < 1)
        #expect(abs(updatedPetTopLeft.y - petTopLeft.y) < 1)
    }

    @Test("resize drag grows pet from top-left anchor and moves handle down-right")
    func resizeDragGrowsPetFromTopLeftAnchorAndMovesHandleDownRight() {
        let controller = OverlayWindowController(preferences: .default)
        controller.show(animationView: NSView(frame: NSRect(x: 0, y: 0, width: 100, height: 100)))
        let initialPetTopLeft = controller.debugPetTopLeftScreenPoint!
        let initialHandle = controller.debugResizeHandleCenterScreenPoint!
        let initialWidth = controller.debugCurrentPetContentWidth

        controller.debugSimulateResizeDrag(mouseDelta: NSPoint(x: 48, y: -48))

        let updatedPetTopLeft = controller.debugPetTopLeftScreenPoint!
        let updatedHandle = controller.debugResizeHandleCenterScreenPoint!
        #expect(controller.debugCurrentPetContentWidth > initialWidth)
        #expect(abs(updatedPetTopLeft.x - initialPetTopLeft.x) < 1)
        #expect(abs(updatedPetTopLeft.y - initialPetTopLeft.y) < 1)
        #expect(updatedHandle.x > initialHandle.x)
        #expect(updatedHandle.y < initialHandle.y)
    }

    @Test("resize drag shrinks pet from top-left anchor and moves handle up-left")
    func resizeDragShrinksPetFromTopLeftAnchorAndMovesHandleUpLeft() {
        var preferences = OverlayPreferences.default
        preferences.petContentWidth = 260
        let controller = OverlayWindowController(preferences: preferences)
        controller.show(animationView: NSView(frame: NSRect(x: 0, y: 0, width: 100, height: 100)))
        let initialPetTopLeft = controller.debugPetTopLeftScreenPoint!
        let initialHandle = controller.debugResizeHandleCenterScreenPoint!
        let initialWidth = controller.debugCurrentPetContentWidth

        controller.debugSimulateResizeDrag(mouseDelta: NSPoint(x: -48, y: 48))

        let updatedPetTopLeft = controller.debugPetTopLeftScreenPoint!
        let updatedHandle = controller.debugResizeHandleCenterScreenPoint!
        #expect(controller.debugCurrentPetContentWidth < initialWidth)
        #expect(abs(updatedPetTopLeft.x - initialPetTopLeft.x) < 1)
        #expect(abs(updatedPetTopLeft.y - initialPetTopLeft.y) < 1)
        #expect(updatedHandle.x < initialHandle.x)
        #expect(updatedHandle.y > initialHandle.y)
    }

    @Test("task card dismiss press reaches controller handler")
    @MainActor
    func taskCardDismissPressReachesControllerHandler() {
        var dismissedCardID: String?
        let controller = OverlayWindowController(preferences: .default)
        controller.show(animationView: NSView(frame: NSRect(x: 0, y: 0, width: 100, height: 100)))
        controller.setTaskCardDismissHandler { id in
            dismissedCardID = id
        }
        controller.updateTaskPanel(
            model: TaskPanelOverlayModel(
                cards: [
                    TaskPanelCardModel(
                        id: "dismiss-target",
                        dismissalKey: "terminal-session:s1",
                        title: "Swift 任务",
                        detail: "可以关闭",
                        statusKind: .loading,
                        severity: .normal
                    )
                ],
                isCollapsed: false,
                visualState: .running
            ),
            isVisible: true
        )

        #expect(controller.invokeTaskCardDismissAccessibilityPress())
        #expect(dismissedCardID == "terminal-session:s1")
    }

    private var fourRunningCards: [TaskPanelCardModel] {
        (0..<4).map { index in
            TaskPanelCardModel(
                id: "running-\(index)",
                title: "Task \(index + 1)",
                detail: "Detail",
                statusKind: .loading,
                severity: .normal
            )
        }
    }
}
