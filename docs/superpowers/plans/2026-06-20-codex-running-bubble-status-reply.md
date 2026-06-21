# Codex Running Bubble Status Reply Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking. When spawning any Codex subagent, always pass `model = "gpt-5.3-codex-spark"`.

**Goal:** 优化 Codex 运行时实时任务气泡：把中间 metadata 小字移到右上角状态图标左侧，让运行态右上角有真正转圈的 Placebo 状态指示，并在单条 Codex 对话等待用户回复时明确显示“需要回复”。

**Architecture:** 保持现有三层边界：`CodexRolloutParser`/`CodexStatusAdapter` 只采集事实，`PetStatusPresenter` 生成纯展示卡片，`TaskPanelOverlayModel`/`TaskPanelOverlayView` 负责布局和 AppKit 渲染。右上角状态文本复用现有 `statusAccessoryLabel`，运行图标复用现有 `CardStatusIndicatorView`，不要新增浮层或重写窗口控制器。

**Tech Stack:** Swift 6.0, SwiftPM, AppKit, Swift Testing, CALayer/Timer-based NSView drawing.

---

## 当前代码判断

- `Sources/OpenCodingDesktopPetCore/Overlay/TaskPanelOverlayModel.swift`
  - `TaskPanelCardModel` 已经有 `metadataText`、`statusAccessoryText`、`isUserPrompt`、`promptText`。
  - 当前运行卡会生成中间 metadata：`sourceApp · 运行中 · 刚刚`；但 `shouldShowStatusAccessory` 只给 warning/critical 返回右上角小字。
  - `visibleSourceCards` 目前按输入顺序截断，不能自己保证等待回复卡在 overflow 前被保留。
- `Sources/OpenCodingDesktopPetCore/Overlay/TaskPanelOverlayView.swift`
  - `statusAccessoryLabel` 已经被约束在 `statusView` 左侧，正是目标位置。
  - `CardStatusIndicatorView.drawLiveIndicator` 当前只是静态蓝色环和圆点，不会转圈。
  - 已有 `TypewriterTextField` 和 shimmer 逻辑，运行态文字动画不需要重做。
- `Sources/OpenCodingDesktopPetCore/Adapters/Codex/CodexRolloutParser.swift`
  - 已识别 `request_user_input`、`waiting_on_user_input`、`approval_request`、`elicitation` 等 waiting 线索。
  - 目前只输出 `.waiting` 和 summary，没有区分“需要回复问题”和“等待权限/确认”。
- `Sources/OpenCodingDesktopPetCore/App/TaskCardOrderCoordinator.swift`
  - 30 秒内保持旧卡片顺序，减少跳动。
  - 这会让新出现的 waiting/reply 卡片在稳定窗口内被追加到后面，和“需要回复必须显眼”冲突。
- `Sources/OpenCodingDesktopPetCore/App/AppController.swift`
  - 状态链路是 `snapshotsByID` -> `PetStatusPresenter` -> recent completion merge -> dismissed filter -> stable order -> `TaskPanelOverlayModel` -> `OverlayWindowController.updateTaskPanel`。
  - 本任务应保持这条链路，不新增并行 UI 更新入口。

## 非目标

- 不重写 Codex SQLite 读取和 rollout 文件发现逻辑。
- 不调整设置页、托盘菜单、宠物素材、窗口拖拽和 resize 行为。
- 不恢复旧 `StatusBubbleView` 作为主展示；它仍是兼容路径，当前主展示应继续走 `TaskPanelOverlayView`。
- 不引入第三方动画库或 SwiftUI。

## 文件结构

- Modify: `Sources/OpenCodingDesktopPetCore/State/NormalizedState.swift`
  - 增加跨 adapter 的用户响应需求字段，默认 `.none` 保持旧调用兼容。
- Modify: `Sources/OpenCodingDesktopPetCore/Adapters/Codex/CodexRolloutParser.swift`
  - 区分 `.needsReply` 与 `.needsApproval`，把 waiting 语义传给 adapter。
- Modify: `Sources/OpenCodingDesktopPetCore/Adapters/Codex/CodexStatusAdapter.swift`
  - 将 rollout parser 的响应需求写入 `NormalizedSessionSnapshot`。
- Modify: `Sources/OpenCodingDesktopPetCore/Presentation/PetStatusPresentation.swift`
  - `PetActivityCard` 增加 `responseRequirement`，让展示层能知道单条对话是否需要用户回复。
- Modify: `Sources/OpenCodingDesktopPetCore/Overlay/TaskPanelOverlayModel.swift`
  - 运行卡 metadata 从中间移到右上角 accessory。
  - 回复/确认卡右上角显示短标签，例如“需要回复 · 刚刚”。
  - overflow 前保留 attention 卡。
- Modify: `Sources/OpenCodingDesktopPetCore/Overlay/TaskPanelOverlayView.swift`
  - 给 `statusAccessoryLabel` 增加 debug 读数。
  - 让 `CardStatusIndicatorView` 的 loading 状态真正旋转。
- Modify: `Sources/OpenCodingDesktopPetCore/App/TaskCardOrderCoordinator.swift`
  - waiting/reply/failed 卡可立即提升；普通运行卡继续保持稳定顺序。
- Test: `Tests/OpenCodingDesktopPetTests/CodexRolloutParserTests.swift`
- Test: `Tests/OpenCodingDesktopPetTests/PetStatusPresentationTests.swift`
- Test: `Tests/OpenCodingDesktopPetTests/TaskPanelOverlayModelTests.swift`
- Test: `Tests/OpenCodingDesktopPetTests/TaskCardOrderCoordinatorTests.swift`

---

### Task 1: 打通“需要回复”事实字段

**Files:**
- Modify: `Sources/OpenCodingDesktopPetCore/State/NormalizedState.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/Adapters/Codex/CodexRolloutParser.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/Adapters/Codex/CodexStatusAdapter.swift`
- Test: `Tests/OpenCodingDesktopPetTests/CodexRolloutParserTests.swift`

- [ ] **Step 1: 写 parser 失败测试，区分用户回复与权限确认**

在 `Tests/OpenCodingDesktopPetTests/CodexRolloutParserTests.swift` 末尾新增：

```swift
@Test("request_user_input marks the conversation as needing a user reply")
func requestUserInputMarksNeedsReply() {
    let jsonl = """
    {"type":"event_msg","payload":{"type":"request_user_input","message":"请选择下一步修复策略"}}
    """

    let status = CodexRolloutParser.parse(jsonl: jsonl)

    #expect(status.state == .waiting)
    #expect(status.matchedEvent == "request_user_input")
    #expect(status.responseRequirement == .needsReply)
    #expect(status.summary == "请选择下一步修复策略")
}

@Test("approval wait marks the conversation as needing approval")
func approvalWaitMarksNeedsApproval() {
    let jsonl = """
    {"type":"event_msg","payload":{"type":"waiting_on_approval","message":"需要执行命令权限"}}
    """

    let status = CodexRolloutParser.parse(jsonl: jsonl)

    #expect(status.state == .waiting)
    #expect(status.responseRequirement == .needsApproval)
    #expect(status.summary == "需要执行命令权限")
}
```

- [ ] **Step 2: 运行测试确认当前失败**

Run:

```bash
swift test --filter CodexRolloutParserTests/requestUserInputMarksNeedsReply
swift test --filter CodexRolloutParserTests/approvalWaitMarksNeedsApproval
```

Expected before implementation:

```text
error: value of type 'CodexRolloutStatus' has no member 'responseRequirement'
```

- [ ] **Step 3: 增加跨层响应需求枚举**

在 `Sources/OpenCodingDesktopPetCore/State/NormalizedState.swift` 的 `NormalizedPetState` 后添加：

```swift
public enum UserResponseRequirement: String, Codable, Equatable, Sendable {
    case none
    case needsReply
    case needsApproval
}
```

然后给 `NormalizedSessionSnapshot` 增加字段和 init 参数：

```swift
public var responseRequirement: UserResponseRequirement
```

init 参数放在 `lastToolCallSummary` 后面：

```swift
responseRequirement: UserResponseRequirement = .none,
summary: String? = nil
```

init 赋值：

```swift
self.responseRequirement = responseRequirement
```

这保持旧测试和非 Codex adapter 调用不需要同步改参数。

- [ ] **Step 4: 扩展 `CodexRolloutStatus`**

在 `Sources/OpenCodingDesktopPetCore/Adapters/Codex/CodexRolloutParser.swift` 中给 `CodexRolloutStatus` 增加：

```swift
public var responseRequirement: UserResponseRequirement
```

init 参数放在 `lastToolCallSummary` 后面：

```swift
responseRequirement: UserResponseRequirement = .none
```

init 赋值：

```swift
self.responseRequirement = responseRequirement
```

- [ ] **Step 5: 替换 waiting 检测为带语义的检测**

在 `parse(jsonl:)` 的局部变量区增加：

```swift
var responseRequirement: UserResponseRequirement = .none
```

将原来的：

```swift
if isWaiting(normalized) {
    state = .waiting
    summary = message ?? "Waiting for user input"
    matchedEvent = eventType ?? "waiting"
    continue
}
```

替换为：

```swift
if let requirement = waitingRequirement(from: normalized) {
    state = .waiting
    summary = message ?? "Waiting for user input"
    matchedEvent = eventType ?? "waiting"
    responseRequirement = requirement
    continue
}
```

返回 `CodexRolloutStatus` 时传入：

```swift
responseRequirement: responseRequirement
```

删除或停止使用 `isWaiting(_:)`，新增：

```swift
private static func waitingRequirement(from line: String) -> UserResponseRequirement? {
    if line.contains("request_user_input")
        || line.contains("waitingonuserinput")
        || line.contains("waiting_on_user_input")
        || line.contains("waitingrequest")
        || line.contains("elicitation") {
        return .needsReply
    }

    if line.contains("waitingonapproval")
        || line.contains("waiting_on_approval")
        || line.contains("approval_request")
        || line.contains("permission") {
        return .needsApproval
    }

    return nil
}
```

- [ ] **Step 6: adapter 写入 snapshot**

在 `Sources/OpenCodingDesktopPetCore/Adapters/Codex/CodexStatusAdapter.swift` 的 `snapshotFromRecord(_:status:)` 中给 `NormalizedSessionSnapshot` 补参数：

```swift
responseRequirement: status.responseRequirement,
```

放在 `lastToolCallSummary` 和 `summary` 之间。

- [ ] **Step 7: 跑 parser 和 adapter 相关测试**

Run:

```bash
swift test --filter CodexRolloutParserTests
swift test --filter CodexStatusDiagnosticTests
```

Expected:

```text
Test Suite 'CodexRolloutParserTests' passed
Test Suite 'CodexStatusDiagnosticTests' passed
```

---

### Task 2: presentation/card 层保留“需要回复”意图

**Files:**
- Modify: `Sources/OpenCodingDesktopPetCore/Presentation/PetStatusPresentation.swift`
- Test: `Tests/OpenCodingDesktopPetTests/PetStatusPresentationTests.swift`

- [ ] **Step 1: 写 presentation 失败测试**

在 `Tests/OpenCodingDesktopPetTests/PetStatusPresentationTests.swift` 中新增：

```swift
@Test("Codex waiting reply snapshots produce user reply cards")
func codexWaitingReplySnapshotsProduceUserReplyCards() {
    let now = Date(timeIntervalSince1970: 1_000)
    let presentation = PetStatusPresenter(nowProvider: { now }).presentation(
        snapshots: [
            NormalizedSessionSnapshot(
                id: "codex-question",
                title: "G-Codex",
                state: .waiting,
                updatedAt: now,
                sourceApp: "codex",
                responseRequirement: .needsReply,
                summary: "请选择下一步修复策略"
            )
        ],
        resolvedState: .waiting,
        language: .zhHans
    )

    #expect(presentation.activityCards.count == 1)
    #expect(presentation.activityCards[0].responseRequirement == .needsReply)
    #expect(presentation.activityCards[0].title == "G-Codex")
    #expect(presentation.activityCards[0].detail == "请选择下一步修复策略")
    #expect(presentation.waitingCount == 1)
}

@Test("Codex approval snapshots keep approval distinct from reply")
func codexApprovalSnapshotsKeepApprovalDistinctFromReply() {
    let now = Date(timeIntervalSince1970: 1_000)
    let presentation = PetStatusPresenter(nowProvider: { now }).presentation(
        snapshots: [
            NormalizedSessionSnapshot(
                id: "codex-approval",
                title: "Run command",
                state: .waiting,
                updatedAt: now,
                sourceApp: "codex",
                responseRequirement: .needsApproval,
                summary: "需要执行命令权限"
            )
        ],
        resolvedState: .waiting,
        language: .zhHans
    )

    #expect(presentation.activityCards[0].responseRequirement == .needsApproval)
}
```

- [ ] **Step 2: 运行测试确认当前失败**

Run:

```bash
swift test --filter PetStatusPresentationTests/codexWaitingReplySnapshotsProduceUserReplyCards
swift test --filter PetStatusPresentationTests/codexApprovalSnapshotsKeepApprovalDistinctFromReply
```

Expected before implementation:

```text
error: value of type 'PetActivityCard' has no member 'responseRequirement'
```

- [ ] **Step 3: 扩展 `PetActivityCard`**

在 `Sources/OpenCodingDesktopPetCore/Presentation/PetStatusPresentation.swift` 的 `PetActivityCard` 里增加：

```swift
public var responseRequirement: UserResponseRequirement
```

init 参数放在 `activeLanguage` 后面：

```swift
responseRequirement: UserResponseRequirement = .none,
```

init 赋值：

```swift
self.responseRequirement = responseRequirement
```

- [ ] **Step 4: presenter 创建 card 时传入响应需求**

在 `activityCards(from:language:)` 的 `PetActivityCard(...)` 初始化中加入：

```swift
responseRequirement: snapshot.responseRequirement,
```

放在 `activeLanguage: snapshot.activeLanguage` 后面。

- [ ] **Step 5: 跑 presentation 测试**

Run:

```bash
swift test --filter PetStatusPresentationTests
```

Expected:

```text
Test Suite 'PetStatusPresentationTests' passed
```

---

### Task 3: 把运行 metadata 小字移动到右上角状态图标左侧

**Files:**
- Modify: `Sources/OpenCodingDesktopPetCore/Overlay/TaskPanelOverlayModel.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/Overlay/TaskPanelOverlayView.swift`
- Test: `Tests/OpenCodingDesktopPetTests/TaskPanelOverlayModelTests.swift`

- [ ] **Step 1: 写 model 失败测试：Codex 运行小字不再出现在中间 metadata**

在 `Tests/OpenCodingDesktopPetTests/TaskPanelOverlayModelTests.swift` 中新增：

```swift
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
```

同时更新现有 `cardMetadataSupportsEnglishRunningStatus()` 的断言：

```swift
#expect(model.cards[0].metadataText == nil)
#expect(model.cards[0].statusAccessoryText == "Codex · Running · just now")
#expect(model.cards[0].accessibilityLabel == "Refactor overlay, Codex, Running, just now")
```

- [ ] **Step 2: 写 view 失败测试：右上角小字确实在状态图标左侧**

在同一个测试文件新增：

```swift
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
}
```

- [ ] **Step 3: 运行测试确认当前失败**

Run:

```bash
swift test --filter TaskPanelOverlayModelTests/codexRunningMetadataMovesToRightStatusAccessory
swift test --filter TaskPanelOverlayModelTests/statusAccessoryIsLaidOutLeftOfRightStatusIndicator
```

Expected before implementation:

```text
Expectation failed: model.cards[0].metadataText == nil
error: value of type 'TaskPanelOverlayView' has no member 'debugFirstCardStatusAccessoryText'
```

- [ ] **Step 4: 添加 source 文案 helper**

在 `TaskPanelCardModel` private helpers 中增加：

```swift
private static func localizedSourceText(_ sourceApp: String) -> String {
    if sourceApp.lowercased() == "codex" {
        return "Codex"
    }
    if sourceApp.lowercased() == "terminal" {
        return "Terminal"
    }
    return sourceApp
}
```

- [ ] **Step 5: 改 `TaskPanelCardModel.init(card:)` 的 metadata/accessory 生成**

把当前 `metadataText` / `statusAccessoryText` 分支替换成：

```swift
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
```

再新增：

```swift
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
```

accessibility 非 complete 分支中的 `card.sourceApp` 改为 `sourceText`，保持读屏和诊断文案和右上角一致：

```swift
[
    Self.compactDisplayText(card.title, limit: 72),
    sourceText,
    statusText,
    ageText,
    promptText,
    actionText
]
```

- [ ] **Step 6: 给 view 增加 debug 读数**

在 `TaskPanelOverlayView` 的 debug 区域增加：

```swift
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
```

在 `TaskPanelCardView` debug 区域增加：

```swift
var debugStatusAccessoryText: String? {
    statusAccessoryLabel.isHidden ? nil : statusAccessoryLabel.stringValue
}
var debugStatusAccessoryFrame: NSRect {
    convert(statusAccessoryLabel.bounds, from: statusAccessoryLabel)
}
var debugStatusIndicatorFrame: NSRect {
    convert(statusView.bounds, from: statusView)
}
```

- [ ] **Step 7: 跑 task panel model/view 测试**

Run:

```bash
swift test --filter TaskPanelOverlayModelTests/codexRunningMetadataMovesToRightStatusAccessory
swift test --filter TaskPanelOverlayModelTests/statusAccessoryIsLaidOutLeftOfRightStatusIndicator
swift test --filter TaskPanelOverlayModelTests/cardMetadataSupportsEnglishRunningStatus
```

Expected:

```text
Test Suite 'TaskPanelOverlayModelTests' passed
```

---

### Task 4: 在右上角显示“需要回复/等待确认”

**Files:**
- Modify: `Sources/OpenCodingDesktopPetCore/Overlay/TaskPanelOverlayModel.swift`
- Test: `Tests/OpenCodingDesktopPetTests/TaskPanelOverlayModelTests.swift`

- [ ] **Step 1: 写 reply accessory 失败测试**

在 `Tests/OpenCodingDesktopPetTests/TaskPanelOverlayModelTests.swift` 中新增：

```swift
@Test("waiting reply cards show needs reply in the right status accessory")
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

@Test("approval wait cards show approval in the right status accessory")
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
```

- [ ] **Step 2: 跑测试确认当前失败**

Run:

```bash
swift test --filter TaskPanelOverlayModelTests/waitingReplyCardsShowNeedsReplyInRightStatusAccessory
swift test --filter TaskPanelOverlayModelTests/approvalWaitCardsShowApprovalInRightStatusAccessory
```

Expected before implementation:

```text
Expectation failed: model.cards[0].statusAccessoryText == "需要回复 · 刚刚"
```

- [ ] **Step 3: 更新 `isUserPrompt(_:)`**

在 `TaskPanelCardModel` 中把 `isUserPrompt(_:)` 改成：

```swift
private static func isUserPrompt(_ card: PetActivityCard) -> Bool {
    card.responseRequirement == .needsReply
        || card.state == .waiting
        || card.statusKind == .warning
        || card.severity == .warning
}
```

理由：`needsReply` 是更明确事实；后面的 waiting/warning fallback 保持旧 behavior，避免非 Codex 等待卡突然丢失 prompt 样式。

- [ ] **Step 4: 跑 waiting card 旧测试和新测试**

Run:

```bash
swift test --filter TaskPanelOverlayModelTests/waitingCardsExposeUserPromptOverride
swift test --filter TaskPanelOverlayModelTests/waitingReplyCardsShowNeedsReplyInRightStatusAccessory
swift test --filter TaskPanelOverlayModelTests/approvalWaitCardsShowApprovalInRightStatusAccessory
```

Expected:

```text
Test Suite 'TaskPanelOverlayModelTests' passed
```

---

### Task 5: 让 waiting/reply 卡片在稳定排序和 overflow 前被保留

**Files:**
- Modify: `Sources/OpenCodingDesktopPetCore/App/TaskCardOrderCoordinator.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/Overlay/TaskPanelOverlayModel.swift`
- Test: `Tests/OpenCodingDesktopPetTests/TaskCardOrderCoordinatorTests.swift`
- Test: `Tests/OpenCodingDesktopPetTests/TaskPanelOverlayModelTests.swift`

- [ ] **Step 1: 写 coordinator 失败测试**

在 `Tests/OpenCodingDesktopPetTests/TaskCardOrderCoordinatorTests.swift` 中新增：

```swift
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
```

把测试 helper 改成：

```swift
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
```

- [ ] **Step 2: 写 model overflow 失败测试**

在 `Tests/OpenCodingDesktopPetTests/TaskPanelOverlayModelTests.swift` 中新增：

```swift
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
```

- [ ] **Step 3: 跑测试确认当前失败**

Run:

```bash
swift test --filter TaskCardOrderCoordinatorTests/newUserReplyCardsPromoteImmediatelyInsideStableInterval
swift test --filter TaskPanelOverlayModelTests/attentionCardsAreReservedBeforeOverflowTruncation
```

Expected before implementation:

```text
Expectation failed: ordered.map(\.id) == ["reply", "running"]
Expectation failed: model.cards.map(\.id) == ["reply", "run-1", "status-overflow"]
```

- [ ] **Step 4: 改 coordinator 为 attention 立即提升**

在 `TaskCardOrderCoordinator` 中新增：

```swift
private static func isImmediateAttention(_ card: PetActivityCard) -> Bool {
    card.responseRequirement != .none
        || card.state == .waiting
        || card.severity == .critical
        || card.statusKind == .critical
}

private static func attentionRank(_ card: PetActivityCard) -> Int {
    if card.responseRequirement == .needsReply { return 4 }
    if card.responseRequirement == .needsApproval { return 3 }
    if card.severity == .critical || card.statusKind == .critical { return 2 }
    if card.state == .waiting { return 1 }
    return 0
}
```

把 `orderedCards(_:now:)` 改成先拆 attention 和 normal：

```swift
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

    let orderedNormalCards = orderedNormalCards(normalCards, now: now)
    return attentionCards + orderedNormalCards
}
```

把原先主体逻辑抽成 private helper：

```swift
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
```

- [ ] **Step 5: 改 model 的 visible card 选择**

在 `TaskPanelOverlayModel` 中把 `visibleSourceCards` 改成 attention 预留：

```swift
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
```

把 `isAttentionCard(_:)` 改成包含明确响应需求：

```swift
private static func isAttentionCard(_ card: PetActivityCard) -> Bool {
    card.responseRequirement != .none
        || card.severity == .critical
        || card.statusKind == .critical
        || card.severity == .warning
        || card.statusKind == .warning
        || card.state == .waiting
}
```

同步更新旧测试 `modelRespectsIncomingOrderBeforeOverflowTruncation()` 的期望，改名为 `attentionCardsAreReservedBeforeOverflowTruncation()` 或删除旧断言，避免继续锁定错误的“运行卡挤掉等待/失败卡”行为。

- [ ] **Step 6: 跑排序与面板模型测试**

Run:

```bash
swift test --filter TaskCardOrderCoordinatorTests
swift test --filter TaskPanelOverlayModelTests/attentionCardsAreReservedBeforeOverflowTruncation
swift test --filter TaskPanelOverlayModelTests/buildsCardsFromPresentationAndLimitsToFourByDefault
```

Expected:

```text
Test Suite 'TaskCardOrderCoordinatorTests' passed
Test Suite 'TaskPanelOverlayModelTests' passed
```

---

### Task 6: 运行态右上角状态显示改成真实转圈 Placebo

**Files:**
- Modify: `Sources/OpenCodingDesktopPetCore/Overlay/TaskPanelOverlayView.swift`
- Test: `Tests/OpenCodingDesktopPetTests/TaskPanelOverlayModelTests.swift`

- [ ] **Step 1: 写失败测试：loading indicator 会进入旋转态**

在 `Tests/OpenCodingDesktopPetTests/TaskPanelOverlayModelTests.swift` 中新增：

```swift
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
                    statusAccessoryText: "需要回复 · 刚刚"
                )
            ],
            isCollapsed: false,
            visualState: .waiting
        )
    )

    #expect(!view.debugFirstCardStatusIndicatorIsAnimating)
}
```

- [ ] **Step 2: 运行测试确认当前失败**

Run:

```bash
swift test --filter TaskPanelOverlayModelTests/runningCardsAnimateCustomPlaceboStatusIndicator
swift test --filter TaskPanelOverlayModelTests/nonRunningCardsDoNotAnimateCustomStatusIndicator
```

Expected before implementation:

```text
error: value of type 'TaskPanelOverlayView' has no member 'debugFirstCardStatusIndicatorIsAnimating'
```

- [ ] **Step 3: 给 view 增加 indicator animation debug**

在 `TaskPanelOverlayView` debug 区域增加：

```swift
var debugFirstCardStatusIndicatorIsAnimating: Bool {
    cardViews.first?.debugStatusIndicatorIsAnimating ?? false
}
```

在 `TaskPanelCardView` debug 区域增加：

```swift
var debugStatusIndicatorIsAnimating: Bool {
    statusView.debugIsAnimating
}
```

- [ ] **Step 4: 给 `CardStatusIndicatorView` 增加旋转状态**

在 `CardStatusIndicatorView` 中增加字段：

```swift
private var spinTimer: Timer?
private var spinPhase: CGFloat = 0
private(set) var debugIsAnimating = false
```

修改 `update(kind:severity:)`：

```swift
func update(kind: PetActivityCardStatusKind, severity: PetStatusSeverity) {
    self.kind = kind
    self.severity = severity
    setSpinning(kind == .loading)
    needsDisplay = true
}
```

增加 window 生命周期处理：

```swift
override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    if window == nil {
        stopSpinning()
    } else if kind == .loading {
        startSpinning()
    }
}
```

增加控制方法：

```swift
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
```

- [ ] **Step 5: 将静态 live indicator 改成旋转弧**

替换 `drawLiveIndicator(in:)`：

```swift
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
```

这个实现保持 `CardStatusIndicatorView` 是自绘 view，不重新引入 `NSProgressIndicator`，因此现有“没有系统 spinner 子视图”的测试仍成立。

- [ ] **Step 6: 跑 indicator 测试**

Run:

```bash
swift test --filter TaskPanelOverlayModelTests/runningCardsUseCustomLiveStatusIndicator
swift test --filter TaskPanelOverlayModelTests/runningCardsAnimateCustomPlaceboStatusIndicator
swift test --filter TaskPanelOverlayModelTests/nonRunningCardsDoNotAnimateCustomStatusIndicator
```

Expected:

```text
Test Suite 'TaskPanelOverlayModelTests' passed
```

---

### Task 7: 集成验收和真实运行检查

**Files:**
- Test only
- Build/run artifact: `.build/OpenCodingDesktopPet.app`

- [ ] **Step 1: 跑窄测试**

Run:

```bash
swift test --filter CodexRolloutParserTests
swift test --filter PetStatusPresentationTests
swift test --filter TaskCardOrderCoordinatorTests
swift test --filter TaskPanelOverlayModelTests
swift test --filter CodexStatusDiagnosticTests
```

Expected:

```text
All selected test suites passed
```

- [ ] **Step 2: 跑全量测试**

Run:

```bash
swift test
```

Expected:

```text
Test Suite 'All tests' passed
```

如果全量测试暴露和本任务无关的既有失败，记录失败测试名和错误原文，再用 Task 1-6 的窄测试作为本功能验收证据；不要顺手修 unrelated 模块。

- [ ] **Step 3: 构建 app**

Run:

```bash
./scripts/build-app.sh
```

Expected:

```text
.build/OpenCodingDesktopPet.app
```

- [ ] **Step 4: 重启本地开发 app 做人工视觉检查**

Run:

```bash
pkill -x OpenCodingDesktopPet || true
.build/OpenCodingDesktopPet.app/Contents/MacOS/OpenCodingDesktopPet >/tmp/open-coding-pet-dev.log 2>&1 &
```

人工检查点：

- Codex 运行卡中间不再显示 `Codex · 运行中 · 刚刚`。
- 同一串小字显示在右上角状态图标左侧。
- 运行图标持续转圈，不是静态蓝环。
- `request_user_input` / 等待回复场景下，右上角显示 `需要回复 · 刚刚`。
- 权限确认场景下，右上角显示 `等待确认 · 刚刚`。
- waiting/failed 卡不会被多条普通 running 卡挤到 overflow 后面。

- [ ] **Step 5: 提交边界建议**

如果执行实现，建议单独一个 commit：

```bash
git add Sources/OpenCodingDesktopPetCore/State/NormalizedState.swift \
  Sources/OpenCodingDesktopPetCore/Adapters/Codex/CodexRolloutParser.swift \
  Sources/OpenCodingDesktopPetCore/Adapters/Codex/CodexStatusAdapter.swift \
  Sources/OpenCodingDesktopPetCore/Presentation/PetStatusPresentation.swift \
  Sources/OpenCodingDesktopPetCore/Overlay/TaskPanelOverlayModel.swift \
  Sources/OpenCodingDesktopPetCore/Overlay/TaskPanelOverlayView.swift \
  Sources/OpenCodingDesktopPetCore/App/TaskCardOrderCoordinator.swift \
  Tests/OpenCodingDesktopPetTests/CodexRolloutParserTests.swift \
  Tests/OpenCodingDesktopPetTests/PetStatusPresentationTests.swift \
  Tests/OpenCodingDesktopPetTests/TaskCardOrderCoordinatorTests.swift \
  Tests/OpenCodingDesktopPetTests/TaskPanelOverlayModelTests.swift
git commit -m "优化 Codex 运行气泡状态展示"
```

本计划文档可与实现同 commit，或作为计划先单独提交：

```bash
git add docs/superpowers/plans/2026-06-20-codex-running-bubble-status-reply.md
git commit -m "记录 Codex 运行气泡状态展示计划"
```

## 风险与验证重点

- `NormalizedSessionSnapshot` 增加字段会触达大量构造点；使用默认参数可以降低改动面，但仍需全量 `swift test`。
- 右上角 accessory 宽度当前最大 112，`Codex · 运行中 · 刚刚` 可能在极小 scale 下截断；这是可接受行为，但 view 测试必须确认不会压住 title/detail。
- `CardStatusIndicatorView` 的 timer 需要在 `viewDidMoveToWindow` 释放，避免卡片频繁重建后 timer 泄漏。
- 稳定排序的 attention 提升会让 waiting/failed 卡更快跳到顶部，这是本任务目标；普通 running 卡仍应维持 30 秒稳定顺序。
- `request_user_input` 和 approval 都是 `.waiting`，右上角文案必须通过 `responseRequirement` 区分，不能只靠 `.waiting`。

## 自检

- 需求覆盖：
  - 中间 `Codex · 运行中 · 刚刚` 小字移动到右上角：Task 3。
  - 运行态右上角转圈 Placebo：Task 6。
  - 单条 Codex 对话需要用户回复时右上角显示：Task 1、Task 2、Task 4。
  - waiting/reply 不被运行卡挤出：Task 5。
- 路径核对：
  - 所有文件都存在于当前 repo，除计划新增字段外没有虚构模块。
- 验证命令：
  - 每个任务都有窄测试命令；最终有全量 `swift test`、`./scripts/build-app.sh` 和本地 app 重启检查。

---

# Addendum: Running Bubble Dismissal And Dynamic Height Plan

> Scope update: 本节针对 2026-06-20 反馈补充两类问题：实时状态气泡 hover 后关闭按钮不稳定或点击不生效，以及单条气泡内容由少变多、接近四行时高度没有快速跟随导致内容覆盖。实现时仍然复用当前 `TaskPanelOverlayView` / `OverlayWindowController` / `AppController` 链路，不新增并行浮窗。

## 当前代码判断

- `Sources/OpenCodingDesktopPetCore/Overlay/TaskPanelOverlayView.swift`
  - `TaskPanelCardView.update(_:)` 每次模型刷新都会调用 `setDismissButtonVisible(false)`。当前 Codex 状态刷新频率很高，鼠标已经 hover 在卡片上时也会被刷新打回隐藏态。
  - `TaskPanelCardView.mouseEntered(with:)` 只在 `model?.displayMode != .quiet` 时显示关闭按钮；quiet 卡片在真实鼠标 hover 下不会显示关闭按钮。现有测试辅助 `debugSetDismissButtonVisible` 可以强行显示，但这没有覆盖真实 hover 分支。
  - `debugPerformDismiss()` 已经可以触发 `dismissButton.accessibilityPerformPress()`，`CardDismissButtonView` 也已有 `acceptsFirstMouse` 和 `mouseUp` 回调；点击不成功的主要风险是刷新周期在点击前隐藏按钮，或 quiet 卡片真实 hover 从未显示按钮。
  - `rebuildCards(_:)` 给每张卡创建固定高度约束：`card.minimumHeight(in: layout)`。`minimumHeight` 只区分 quiet、standard、有无 detail，不按正文实际行数变化。
  - `detailLabel.maximumNumberOfLines = 4`、`lineBreakMode = .byWordWrapping` 已存在，但外层 height constraint 不随 1 行到 4 行变化，导致截图中的文字可能被固定卡片高度裁切或与下一张卡重叠。
  - `layout.petTopInset(...)` 仍按 `visibleCardCount * cardHeightWithDetail` 估算；顶部放置时 pet 的下移距离不懂单卡实际高度。
- `Sources/OpenCodingDesktopPetCore/Overlay/OverlayWindowController.swift`
  - `currentTaskPanelCardCount` 只保存数量，`windowSize(for:)` 也只把数量传给 `TaskPanelOverlayLayout.estimatedWindowSize(...)`。
  - `updateTaskPanel(model:isVisible:)` 已经用 `currentPetTopLeftScreenPoint()` 做 resize anchor，这是正确基础；缺失的是“下一次窗口尺寸”没有使用内容敏感高度。
- `Sources/OpenCodingDesktopPetCore/App/AppController.swift`
  - `setTaskCardDismissHandler` 会把 id 放入 `dismissedTaskCardIDs`，然后 `updateStatusBubbleFromCurrentSnapshots()`。
  - `presentationFilteringDismissedCards(_:)` 会保留仍存在的 dismissed ids，并从 `activityCards` 过滤它们；这说明关闭后的状态隐藏链路已经存在，应修 UI 触发和可见性，不应重写 AppController。
  - `StatusMenuController` 已有 hidden card count / restore menu 入口；关闭所有可见气泡后仍可通过恢复入口找回。
- `Tests/OpenCodingDesktopPetTests/TaskPanelOverlayModelTests.swift`
  - 已有局部测试意图：`cardHeightGrowsWhenDetailExpandsToFourLines`、`quietCardsExposeAndKeepDismissControlWhileHovered`。
  - 这些测试需要确保走的 debug API 与真实 hover API 共用同一状态机，否则可能测试通过但真实鼠标仍失败。
- `Tests/OpenCodingDesktopPetTests/OverlayWindowControllerTests.swift`
  - 已有 `singleCardDetailGrowthResizesWindowFromPetAnchor` 和 dismiss handler 测试意图。
  - 需要让 controller 的窗口尺寸估算从“卡片数量”升级为“当前卡片实际估算高度”，这些测试才能稳定表达用户看到的问题。

## 目标行为

- 每一条可见实时状态卡片都可以关闭，包括 standard、quiet、overflow 和完成态保留卡；如果用户想关闭整个浮窗，继续使用设置里的 `showStatusBubble`。
- 关闭按钮平时隐藏，鼠标 hover 到卡片上时覆盖右上角状态图标显示；状态刷新期间只要鼠标仍在卡片内，按钮保持显示。
- 点击关闭按钮后，事件沿 `TaskPanelCardView -> TaskPanelOverlayView.onDismissCard -> OverlayWindowController -> AppController.dismissedTaskCardIDs` 到达现有过滤链路，不新增隐藏状态存储。
- 单条卡片从短状态变成较长输出、prompt、action 或最多四行正文时，卡片高度、卡片堆叠高度、pet 顶部偏移和 NSPanel 外层窗口高度在同一次 `updateTaskPanel` 内更新。
- 顶部布局保持 pet 的 top-left 锚点稳定；内容增长时窗口变高但宠物不跳。

## 非目标

- 不修改 Codex 状态采集、SQLite/JSONL freshness 排序、pet 动画状态机。
- 不改变已关闭卡片的生命周期语义：同一个 id 仍存在时保持隐藏；源卡消失后从 `dismissedTaskCardIDs` 清理。
- 不把关闭按钮做成常驻按钮；它仍是 hover affordance。
- 不把正文展示扩展到超过四行。本任务只保证四行以内不被固定高度裁切。
- 不重写 `StatusBubbleView`，它仍是兼容旧路径，不作为主运行气泡。

## Implementation Tasks

### Task A: 把关闭按钮改成真实 hover 状态机

**Files:**
- Modify: `Sources/OpenCodingDesktopPetCore/Overlay/TaskPanelOverlayView.swift`
- Test: `Tests/OpenCodingDesktopPetTests/TaskPanelOverlayModelTests.swift`
- Test: `Tests/OpenCodingDesktopPetTests/OverlayWindowControllerTests.swift`

- [ ] **Step A1: 写/收紧失败测试，覆盖 quiet 卡片真实 hover 逻辑**

在 `TaskPanelOverlayModelTests` 中保留现有 `quietCardsExposeAndKeepDismissControlWhileHovered`，但要求测试辅助只设置“pointer inside”状态，不直接调用 `setDismissButtonVisible`。期望：

```swift
view.debugSetFirstCardPointerInside(true)
#expect(!view.debugFirstCardDismissButtonHidden)

view.update(model: sameQuietModel)
view.layoutSubtreeIfNeeded()

#expect(!view.debugFirstCardDismissButtonHidden)
#expect(view.debugPerformDismissFirstCard())
#expect(dismissedID == "quiet-codex")
```

这个测试在当前实现下应暴露两点：真实 `mouseEntered` 仍排除 quiet，`update(_:)` 会把按钮重置为 hidden。

- [ ] **Step A2: 在 `TaskPanelCardView` 内保存 pointer state**

给 `TaskPanelCardView` 增加私有状态：

```swift
private var isPointerInside = false
```

新增统一刷新函数：

```swift
private func refreshDismissAffordance() {
    let visible = isPointerInside && model != nil
    dismissButton.isHidden = !visible
    statusView.isHidden = visible
    statusAccessoryLabel.isHidden = visible || (model?.statusAccessoryText ?? "").isEmpty
}
```

注意这里不再排除 `.quiet`。quiet 卡片本身没有 detail，但仍是用户可能不想看到的状态气泡。

- [ ] **Step A3: 让真实 hover、模型刷新、debug API 都走同一函数**

修改 `mouseEntered(with:)`：

```swift
isPointerInside = true
refreshDismissAffordance()
```

修改 `mouseExited(with:)`：

```swift
isPointerInside = false
refreshDismissAffordance()
```

修改 `update(_:)` 中的：

```swift
setDismissButtonVisible(false)
```

为：

```swift
refreshDismissAffordance()
```

保留 `statusView.update(...)` 和 `statusAccessoryLabel.setText(...)` 后再刷新一次也可以，关键是不要无条件隐藏。

测试辅助改为：

```swift
func debugSetPointerInside(_ inside: Bool) {
    isPointerInside = inside
    refreshDismissAffordance()
}
```

`TaskPanelOverlayView.debugSetFirstCardPointerInside(_:)` 调用这个方法，而不是直接改 visible。

- [ ] **Step A4: 保持点击命中和隐藏链路不变，只补 quiet controller 测试**

在 `OverlayWindowControllerTests` 增加或收紧测试：

```swift
@Test("quiet task card dismiss press reaches controller handler")
@MainActor
func quietTaskCardDismissPressReachesControllerHandler() {
    var dismissedCardID: String?
    let controller = OverlayWindowController(preferences: .default)
    controller.show(animationView: NSView(frame: NSRect(x: 0, y: 0, width: 100, height: 100)))
    controller.setTaskCardDismissHandler { dismissedCardID = $0 }
    controller.updateTaskPanel(
        model: TaskPanelOverlayModel(
            cards: [
                TaskPanelCardModel(
                    id: "quiet-dismiss-target",
                    title: "后台运行状态",
                    detail: nil,
                    statusKind: .loading,
                    severity: .normal,
                    displayMode: .quiet
                )
            ],
            isCollapsed: false,
            visualState: .running
        ),
        isVisible: true
    )

    #expect(controller.invokeTaskCardDismissAccessibilityPress())
    #expect(dismissedCardID == "quiet-dismiss-target")
}
```

这个测试使用 accessibility press 证明事件链路到 controller，不依赖鼠标坐标。

- [ ] **Step A5: 运行窄测试**

Run:

```bash
swift test --filter TaskPanelOverlayModelTests/quietCardsExposeAndKeepDismissControlWhileHovered
swift test --filter OverlayWindowControllerTests/taskCardDismissPressReachesControllerHandler
swift test --filter OverlayWindowControllerTests/quietTaskCardDismissPressReachesControllerHandler
```

Expected:

```text
Test Suite 'TaskPanelOverlayModelTests' passed
Test Suite 'OverlayWindowControllerTests' passed
```

### Task B: 为卡片建立内容敏感高度估算

**Files:**
- Modify: `Sources/OpenCodingDesktopPetCore/Overlay/TaskPanelOverlayView.swift`
- Test: `Tests/OpenCodingDesktopPetTests/TaskPanelOverlayModelTests.swift`

- [ ] **Step B1: 保留固定高度作为下限，新增 estimated height**

在 `TaskPanelCardModel` 的 overlay-private extension 中保留 `minimumHeight(in:)`，新增：

```swift
func estimatedHeight(in layout: TaskPanelOverlayLayout) -> CGFloat
```

估算策略：

- quiet 卡片返回 `layout.quietCardHeight`。
- standard 卡片至少返回 `layout.cardHeightWithoutDetail` 或 `layout.cardHeightWithDetail`。
- 标题固定一行，metadata/action/accessory 按一行计。
- 正文文本来源必须与 view 一致：
  - `displayMode == .quiet`：无正文。
  - `isUserPrompt == true`：`promptText ?? detail ?? ""`。
  - 其他：`detail ?? ""`。
- 正文最多按 4 行计，与 `detailLabel.maximumNumberOfLines = 4` 一致。
- 高度包含 `textTopConstraint`、`textBottomConstraint`、`textStack.spacing`、`layout.contentInset`、右上角状态指示尺寸。

可实现为 overlay 内部纯函数，不暴露到 public API：

```swift
private func measuredLineCount(
    text: String,
    font: NSFont,
    availableWidth: CGFloat,
    maxLines: Int
) -> Int
```

使用 `NSString.boundingRect(with:options:attributes:)`，并以 `ceil(height / font.lineHeight)` 转换为行数。为防止低估，`availableWidth` 使用保守值：

```swift
let textWidth = max(
    80,
    layout.cardWidth
        - max(10, layout.contentInset)
        - layout.statusIndicatorSize
        - layout.contentInset
        - 126
)
```

这里的 `126` 对应 `statusAccessoryLabel.widthAnchor <= 112` 加 6pt 间距和少量安全余量。保守宽度会让高度略大，不会裁切。

- [ ] **Step B2: 在 `rebuildCards(_:)` 使用 estimated height**

将：

```swift
let heightConstraint = view.heightAnchor.constraint(equalToConstant: card.minimumHeight(in: layout))
```

改为：

```swift
let heightConstraint = view.heightAnchor.constraint(equalToConstant: card.estimatedHeight(in: layout))
```

在同一轮 `view.apply(layout:)`、`view.update(card)` 后创建约束，保证 text font 和估算字体一致。

- [ ] **Step B3: 更新顶部 pet inset 使用卡片实际堆叠高度**

新增 layout helper：

```swift
func estimatedCardStackHeight(
    cards: [TaskPanelCardModel],
    isCollapsed: Bool
) -> CGFloat
```

逻辑：

```swift
guard !isCollapsed, !cards.isEmpty else { return 0 }
return cards.map { $0.estimatedHeight(in: self) }.reduce(0, +)
    + CGFloat(cards.count - 1) * stackSpacing
```

保留旧的 `visibleCardCount` 版本作为 fallback 或测试兼容，但 `TaskPanelOverlayView` 内部优先使用 cards 版本。

在 `rebuildCards(_:)` 设置 `topPlacementPetTopConstraint` 时，改用：

```swift
topPlacementPetTopConstraint?.constant = layout.petTopInset(
    placement: placement,
    cardStackHeight: layout.estimatedCardStackHeight(cards: cards, isCollapsed: isCollapsed),
    isTaskPanelVisible: isStatusPanelVisible
)
```

`makePlacementConstraints()` 中 initial constant 可继续用当前 `cardViews.compactMap(\.model)` 估算，避免约束重建时回到数量估算。

- [ ] **Step B4: 加强四行高度 view 测试**

保留现有 `cardHeightGrowsWhenDetailExpandsToFourLines`，并增加更直接断言：

```swift
#expect(expandedHeight >= layout.cardHeightWithDetail)
#expect(expandedHeight > shortHeight + 8)
```

可再补一个四行极限测试，确保 card frame 底部不压住 detail：

```swift
@Test("four line detail keeps text inside the card bounds")
@MainActor
func fourLineDetailKeepsTextInsideCardBounds() {
    let view = TaskPanelOverlayView(frame: NSRect(x: 0, y: 0, width: 720, height: 720))
    view.setLayout(TaskPanelOverlayLayout(petContentWidth: 212, taskPanelScale: 0.82))
    view.update(model: TaskPanelOverlayModel(cards: [longDetailCard], isCollapsed: false, visualState: .running))
    view.layoutSubtreeIfNeeded()

    let cardFrame = view.debugCardFrame
    let detailFrame = view.debugFirstCardDetailFrame
    #expect(detailFrame.minY >= cardFrame.minY + 6)
}
```

如果没有 `debugFirstCardDetailFrame`，新增只读 debug accessor，和现有 `debugFirstCardTitleFrame` 同风格。

- [ ] **Step B5: 运行窄测试**

Run:

```bash
swift test --filter TaskPanelOverlayModelTests/cardHeightGrowsWhenDetailExpandsToFourLines
swift test --filter TaskPanelOverlayModelTests/taskCardsPinTitleNearTopLeftAndAllowFourDetailLines
swift test --filter TaskPanelOverlayModelTests/fourLineDetailKeepsTextInsideCardBounds
```

Expected:

```text
Test Suite 'TaskPanelOverlayModelTests' passed
```

### Task C: 让外层窗口尺寸使用内容敏感卡片高度

**Files:**
- Modify: `Sources/OpenCodingDesktopPetCore/Overlay/TaskPanelOverlayView.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/Overlay/OverlayWindowController.swift`
- Test: `Tests/OpenCodingDesktopPetTests/OverlayWindowControllerTests.swift`

- [ ] **Step C1: 扩展 `TaskPanelOverlayLayout.estimatedWindowSize`**

当前签名只接收 `visibleCardCount`。新增一个兼容 overload 或可选参数：

```swift
func estimatedWindowSize(
    placement: StatusBubblePlacement,
    isCollapsed: Bool,
    isTaskPanelVisible: Bool = true,
    cards: [TaskPanelCardModel]? = nil,
    visibleCardCount: Int = 1
) -> NSSize
```

内部计算：

```swift
let cardHeight = cards.map {
    estimatedCardStackHeight(cards: $0, isCollapsed: isCollapsed)
} ?? estimatedCardStackHeight(
    visibleCardCount: visibleCardCount,
    isCollapsed: isCollapsed
)
```

这样 `adjusted(_:)` 等没有模型的初始化路径仍可用旧数量估算。

- [ ] **Step C2: Controller 保存当前卡片模型，而不是只保存数量**

在 `OverlayWindowController` 中将：

```swift
private var currentTaskPanelCardCount = 1
```

替换为：

```swift
private var currentTaskPanelCards: [TaskPanelCardModel] = []
```

在 `updateTaskPanel(model:isVisible:)` 中：

```swift
currentTaskPanelCards = model.cards
currentPreferences.isTaskPanelCollapsed = model.isCollapsed
```

`windowSize(for:placement:)` 改为传入：

```swift
cards: currentTaskPanelCards,
visibleCardCount: max(1, currentTaskPanelCards.count)
```

当 `isVisible == false` 或 `showStatusBubble == false` 时，`estimatedWindowSize` 仍走 pet-only 分支，不需要清空 cards。

- [ ] **Step C3: 保持 pet top-left anchor**

不要改掉 `updateTaskPanel` 已有流程：

```swift
let petAnchor = currentPetTopLeftScreenPoint()
containerView?.updateTaskPanel(...)
resizeWindowToCurrentLayout(anchor: petAnchor.map { .fixedPetTopLeft($0) } ?? .petTopLeft)
```

新增动态高度后，这段会先记住当前 pet 位置，再用新窗口尺寸重算 frame，正好覆盖“高度快速跟随但宠物不跳”的目标。

- [ ] **Step C4: 补窗口高度增长测试**

收紧现有 `singleCardDetailGrowthResizesWindowFromPetAnchor`：

```swift
#expect(controller.currentFrame.height > shortHeight + 8)
```

并增加“同样卡片数量但更长正文也会增长”的明确命名测试，防止未来又退化为 count-only：

```swift
@Test("single card window height follows text growth without card count changes")
func singleCardWindowHeightFollowsTextGrowthWithoutCardCountChanges() {
    // 先 update 一张短 detail 卡，再 update 同 id 长 detail 卡。
    // 断言 frame.height 增长，pet top-left x/y 变化 < 1。
}
```

- [ ] **Step C5: 运行窄测试**

Run:

```bash
swift test --filter OverlayWindowControllerTests/singleCardDetailGrowthResizesWindowFromPetAnchor
swift test --filter OverlayWindowControllerTests/singleCardWindowHeightFollowsTextGrowthWithoutCardCountChanges
swift test --filter OverlayWindowControllerTests/taskPanelUpdateResizesWindowForMultipleCards
```

Expected:

```text
Test Suite 'OverlayWindowControllerTests' passed
```

### Task D: AppController 隐藏链路回归

**Files:**
- Read/Verify: `Sources/OpenCodingDesktopPetCore/App/AppController.swift`
- Test: existing overlay/controller tests first; add app-level test only if current test harness already constructs `AppController` cheaply.

- [ ] **Step D1: 不改变 dismissed id 语义**

确认实现不改以下现有行为：

- `setTaskCardDismissHandler` 只插入 id，不删除 snapshot。
- `presentationFilteringDismissedCards(_:)` 做 `dismissedTaskCardIDs.intersection(currentIDs)`，源卡消失后自动清理。
- `updateHiddenStatusCardsMenuState()` 继续显示隐藏数量。

这保证“关闭我不想要的实时气泡”是临时隐藏当前状态卡，而不是永久屏蔽某个项目。

- [ ] **Step D2: 如有轻量入口，新增过滤测试**

如果现有测试可以直接访问 presentation filtering，新增测试目标：

```swift
// Given: presentation 有 running-a、running-b
// When: dismissedTaskCardIDs = ["running-a"]
// Then: TaskPanelOverlayModel 只包含 running-b，hidden count = 1
// When: restore hidden cards
// Then: 两张卡都恢复
```

如果 `AppController` 构造代价高，不为本任务强行重构；以 `OverlayWindowController` dismiss handler 测试和 `StatusMenuControllerTests` 的 restore hidden cards 测试作为链路证据。

### Task E: 最终验证与人工检查

- [ ] **Step E1: 运行 overlay 相关测试**

Run:

```bash
swift test --filter TaskPanelOverlayModelTests
swift test --filter OverlayWindowControllerTests
swift test --filter StatusMenuControllerTests
```

- [ ] **Step E2: 运行全量测试**

Run:

```bash
swift test
```

如果全量测试有与本任务无关的既有失败，记录失败测试名和错误原文；不要顺手修其他模块。

- [ ] **Step E3: 构建 app**

Run:

```bash
./scripts/build-app.sh
```

- [ ] **Step E4: 本地人工视觉检查**

Run:

```bash
pkill -x OpenCodingDesktopPet || true
.build/OpenCodingDesktopPet.app/Contents/MacOS/OpenCodingDesktopPet >/tmp/open-coding-pet-dev.log 2>&1 &
```

人工检查点：

- 标准运行卡 hover 到右上角后显示关闭按钮；等待 2 秒以上轮询刷新后按钮仍显示。
- quiet 卡 hover 后也显示关闭按钮。
- 点击关闭按钮后卡片立即消失，状态菜单的“恢复隐藏状态”数量增加。
- 恢复隐藏状态后卡片可重新出现。
- 单卡从短文本变成长文本或四行正文时，卡片高度和窗口高度同一轮刷新增长。
- 内容不会压到下一张卡，不会被卡片底部裁切。
- 顶部布局下宠物位置不因气泡变高而跳动。

## 风险与验证重点

- 高度估算要保守。宁可多留少量垂直空间，也不能低估导致正文裁切。
- `statusAccessoryLabel` 右上角占位会减少正文可用宽度，估算必须考虑它的最大 112pt 宽度。
- hover 状态必须存在于 `TaskPanelCardView` 内部；只在 `TaskPanelOverlayView` 维护 debug 状态无法代表真实鼠标行为。
- `CardDismissButtonView` 覆盖 `statusView` 同一中心点，显示 dismiss 时要隐藏 `statusView`，退出 hover 后要恢复状态图标和 accessory 文本。
- `OverlayWindowController.adjusted(_:)` 初始化时没有模型，只能使用 fallback 估算；真正内容敏感 resize 发生在第一次 `updateTaskPanel` 后。
- 用户如果开启 `isClickThrough`，整个浮窗不会接收鼠标事件；这属于设置语义，不在本任务中绕过。

## 验收清单

- [ ] `TaskPanelCardView.update(_:)` 不再无条件隐藏 hover 中的关闭按钮。
- [ ] quiet 卡片真实 hover 可以显示关闭按钮。
- [ ] dismiss 点击沿现有 handler 链路到达 `AppController`。
- [ ] `TaskPanelCardModel` 有内容敏感高度估算，正文最多四行。
- [ ] `TaskPanelOverlayView` 卡片 height constraint 使用估算高度。
- [ ] 顶部 pet inset 使用卡片堆叠高度，而不是只用卡片数量。
- [ ] `OverlayWindowController` 窗口尺寸使用当前卡片模型高度，而不是只用 `currentTaskPanelCardCount`。
- [ ] 窄测试、全量测试、build-app 和人工检查完成。
