# Task Bubble Lifecycle and Dismissal Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 让终端/Codex 任务完成后状态气泡最多停留 5 秒并自动消失，关闭按钮可用，关闭/自动消失时有由上到下收缩的退出动画，同时移除完成态卡片中间的 `Codex · 完成` 小字。

**Architecture:** 保持采集、归一化、展示三层边界：`CodexRolloutParser` 和 `ShellIntegrationAdapter` 只修正事实状态，`PetStatusPresenter` 决定哪些 snapshot 仍应展示，`TaskPanelOverlayModel/View` 只负责卡片内容和动画。完成态展示窗口统一收敛到 5 秒；运行态必须来自仍有效的 running snapshot 或最新未结束终端事件，不允许旧 started 事件继续冒充运行中。

**Tech Stack:** Swift 6.3, SwiftPM, AppKit, Swift Testing, 本地 Codex SQLite/rollout JSONL, `~/.open-coding-pet/events.jsonl` shell hook.

---

## 当前代码事实

- `Sources/OpenCodingDesktopPetCore/App/AppController.swift`
  - `completedCardHoldDuration` 当前是 `90` 秒。
  - `updateStatusBubbleFromCurrentSnapshots()` 无条件把 `preferences.showStatusBubble` 传给 overlay，即使 model 已经没有值得展示的业务卡片。
  - `presentationWithRecentCompletions()` 会额外保留完成卡片，和“最多 5 秒”冲突。
- `Sources/OpenCodingDesktopPetCore/Presentation/PetStatusPresentation.swift`
  - `PetStatusPresenter.presentation(...)` 只过滤 `idle` 和超过 30 分钟的 terminal 结果。
  - Codex `.jumping` 完成态没有展示过期逻辑；terminal `.running` 老事件也可能继续进入 `activityCards`。
- `Sources/OpenCodingDesktopPetCore/Adapters/Terminal/ShellIntegrationAdapter.swift`
  - `recentSnapshots()` 当前把 started 和 finished 事件都转成独立 snapshot。
  - 同一个 `sessionId + cwd + command` 的 started 事件不会被后来的 finished 事件覆盖，所以 UI 可能同时拿到“运行中”和“已完成”。
- `Sources/OpenCodingDesktopPetCore/Adapters/Codex/CodexRolloutParser.swift`
  - 只识别 `function_call`，没有识别 `function_call_output` 的退出码。
  - `exec_command` 已经有输出并退出后，`activeCommand` 仍可能停在旧命令上，展示层继续显示“终端命令运行中”或工具运行中。
- `Sources/OpenCodingDesktopPetCore/Overlay/TaskPanelOverlayModel.swift`
  - 空闲且没有 activity card 时会生成 `AI提示-功能 / 就绪` fallback card。
  - `TaskPanelCardModel.init(card:)` 对 complete 卡片仍生成 `sourceApp · 完成 · 刚刚` metadata。
- `Sources/OpenCodingDesktopPetCore/Overlay/TaskPanelOverlayView.swift`
  - `rebuildCards(...)` 立即移除旧 arranged subviews，只对新增和移动做动画。
  - `CardDismissButtonView` 是自绘 `NSView`，在非激活 panel 和父级拖拽容器里需要补强 first mouse / hit test / controller 级测试。

## 非目标

- 不重做整体状态系统，不改宠物动画素材和 spritesheet 逻辑。
- 不删除等待确认、失败、高风险命令卡片；这些仍需要保留给用户处理。
- 不把完成态写入长期历史页；本轮只处理 overlay 气泡的即时展示。
- 不修改 `docs/codex-pet-parity-roadmap.md`，它是现有 roadmap 上下文。

## 文件结构

- Modify: `Sources/OpenCodingDesktopPetCore/App/AppController.swift`
  - 把完成态保留时间改成 5 秒。
  - 当 `TaskPanelOverlayModel.cards.isEmpty` 时隐藏状态面板。
- Modify: `Sources/OpenCodingDesktopPetCore/Presentation/PetStatusPresentation.swift`
  - 增加展示 freshness policy。
  - 让完成态和过期 running 不进入 activity cards。
- Modify: `Sources/OpenCodingDesktopPetCore/Adapters/Terminal/ShellIntegrationAdapter.swift`
  - 合并同一个终端命令生命周期，只暴露最新 phase。
- Modify: `Sources/OpenCodingDesktopPetCore/Adapters/Codex/CodexRolloutParser.swift`
  - 解析 `function_call_output` 里的退出码，清理已结束的 active command。
- Modify: `Sources/OpenCodingDesktopPetCore/Overlay/TaskPanelOverlayModel.swift`
  - idle 且无卡片时不再生成 fallback 气泡。
  - complete 卡片不生成中间 metadata。
- Modify: `Sources/OpenCodingDesktopPetCore/Overlay/TaskPanelOverlayView.swift`
  - 增加卡片移除/隐藏动画。
  - 补强关闭按钮 click/first-mouse 行为。
- Modify: `Sources/OpenCodingDesktopPetCore/Overlay/OverlayWindowController.swift`
  - 透出 controller 级关闭测试入口。
  - 调用 animated status panel hide。
- Test: `Tests/OpenCodingDesktopPetTests/PetStatusPresentationTests.swift`
- Test: `Tests/OpenCodingDesktopPetTests/TaskPanelOverlayModelTests.swift`
- Test: `Tests/OpenCodingDesktopPetTests/CommandClassifierTests.swift`
- Test: `Tests/OpenCodingDesktopPetTests/CodexRolloutParserTests.swift`
- Test: `Tests/OpenCodingDesktopPetTests/OverlayWindowControllerTests.swift`

---

## Task 1: 收敛完成态和空闲态气泡生命周期

**Files:**
- Modify: `Sources/OpenCodingDesktopPetCore/Presentation/PetStatusPresentation.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/Overlay/TaskPanelOverlayModel.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/App/AppController.swift`
- Test: `Tests/OpenCodingDesktopPetTests/PetStatusPresentationTests.swift`
- Test: `Tests/OpenCodingDesktopPetTests/TaskPanelOverlayModelTests.swift`

- [ ] **Step 1: 写完成态最多展示 5 秒的失败测试**

Add to `Tests/OpenCodingDesktopPetTests/PetStatusPresentationTests.swift`:

```swift
@Test("completed Codex cards expire after five seconds")
func completedCodexCardsExpireAfterFiveSeconds() {
    let completedAt = Date(timeIntervalSince1970: 1_000)
    let presenter = PetStatusPresenter(nowProvider: {
        completedAt.addingTimeInterval(6)
    })

    let presentation = presenter.presentation(
        snapshots: [
            NormalizedSessionSnapshot(
                id: "codex-done",
                title: "修复气泡关闭",
                state: .jumping,
                updatedAt: completedAt,
                sourceApp: "codex",
                summary: "done"
            )
        ],
        resolvedState: .idle,
        language: .zhHans
    )

    #expect(presentation.visualState == .idle)
    #expect(presentation.activityCards.isEmpty)
    #expect(presentation.title == "空闲")
}

@Test("fresh completed Codex cards remain briefly visible")
func freshCompletedCodexCardsRemainBrieflyVisible() {
    let completedAt = Date(timeIntervalSince1970: 1_000)
    let presenter = PetStatusPresenter(nowProvider: {
        completedAt.addingTimeInterval(4)
    })

    let presentation = presenter.presentation(
        snapshots: [
            NormalizedSessionSnapshot(
                id: "codex-done",
                title: "修复气泡关闭",
                state: .jumping,
                updatedAt: completedAt,
                sourceApp: "codex",
                summary: "done"
            )
        ],
        resolvedState: .jumping,
        language: .zhHans
    )

    #expect(presentation.visualState == .jumping)
    #expect(presentation.activityCards.map(\.id) == ["codex-done"])
}
```

Run:

```bash
swift test --filter PetStatusPresentationTests
```

Expected before implementation: FAIL because the 6-second completed Codex snapshot still produces an activity card.

- [ ] **Step 2: 写空闲无活动时不生成 fallback 气泡的失败测试**

Update `presentationWithoutCardsUsesFallbackCard` in `Tests/OpenCodingDesktopPetTests/TaskPanelOverlayModelTests.swift` to the new expected behavior:

```swift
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
```

Run:

```bash
swift test --filter TaskPanelOverlayModelTests
```

Expected before implementation: FAIL because current code creates `AI提示-功能 / 就绪`.

- [ ] **Step 3: 在 presenter 增加展示 freshness policy**

Modify `Sources/OpenCodingDesktopPetCore/Presentation/PetStatusPresentation.swift` near `PetStatusPresenter`:

```swift
public struct PetActivityFreshnessPolicy: Equatable, Sendable {
    public var runningActivityWindow: TimeInterval
    public var completedVisibleDuration: TimeInterval
    public var staleTerminalResultAge: TimeInterval

    public init(
        runningActivityWindow: TimeInterval = 180,
        completedVisibleDuration: TimeInterval = 5,
        staleTerminalResultAge: TimeInterval = 30 * 60
    ) {
        self.runningActivityWindow = runningActivityWindow
        self.completedVisibleDuration = completedVisibleDuration
        self.staleTerminalResultAge = staleTerminalResultAge
    }
}
```

Change presenter stored properties and initializer:

```swift
private let freshnessPolicy: PetActivityFreshnessPolicy

public init(
    classifier: CommandClassifier = CommandClassifier(),
    nowProvider: @escaping @Sendable () -> Date = Date.init,
    freshnessPolicy: PetActivityFreshnessPolicy = PetActivityFreshnessPolicy()
) {
    self.classifier = classifier
    self.nowProvider = nowProvider
    self.freshnessPolicy = freshnessPolicy
}
```

Replace the current `activeSnapshots` filter:

```swift
let now = nowProvider()
let activeSnapshots = snapshots.filter { snapshot in
    isDisplayRelevant(snapshot, now: now)
}
```

Add:

```swift
private func isDisplayRelevant(_ snapshot: NormalizedSessionSnapshot, now: Date) -> Bool {
    let age = now.timeIntervalSince(snapshot.updatedAt)
    switch snapshot.state {
    case .idle:
        return false
    case .running:
        return age <= freshnessPolicy.runningActivityWindow
    case .jumping, .waving:
        return age <= freshnessPolicy.completedVisibleDuration
    case .waiting, .failed:
        if isTerminalSnapshot(snapshot) {
            return age <= freshnessPolicy.staleTerminalResultAge
        }
        return true
    case .review:
        return age <= freshnessPolicy.runningActivityWindow
    case .draggingLeft, .draggingRight:
        return true
    }
}
```

Then make `isStaleTerminalResult(_:)` call `isDisplayRelevant` instead of carrying a separate hard-coded `staleTerminalCardAge`.

- [ ] **Step 4: 让 idle presentation 不再生成 fallback card**

Modify `TaskPanelOverlayModel.init(presentation:...)` before building `sourceCards`:

```swift
if presentation.visualState == .idle,
   !presentation.isLoading,
   presentation.activityCards.isEmpty {
    self.cards = []
    self.isCollapsed = isCollapsed
    self.visualState = .idle
    return
}
```

Keep `fallbackCard(...)` only for non-idle states that unexpectedly have no cards.

- [ ] **Step 5: AppController 只在有卡片时显示状态面板**

Modify `updateStatusBubbleFromCurrentSnapshots()` in `Sources/OpenCodingDesktopPetCore/App/AppController.swift`:

```swift
let model = TaskPanelOverlayModel(
    presentation: orderedPresentation,
    isCollapsed: preferences.isTaskPanelCollapsed,
    maxCards: 4,
    language: preferences.language
)
overlayController.updateTaskPanel(
    model: model,
    isVisible: preferences.showStatusBubble && !model.cards.isEmpty
)
```

Change:

```swift
private let completedCardHoldDuration: TimeInterval = 90
```

to:

```swift
private let completedCardHoldDuration: TimeInterval = 5
```

- [ ] **Step 6: 验证 Task 1**

Run:

```bash
swift test --filter PetStatusPresentationTests
swift test --filter TaskPanelOverlayModelTests
```

Expected after implementation: both commands PASS.

---

## Task 2: 合并终端命令生命周期，避免 finished 后仍显示 running

**Files:**
- Modify: `Sources/OpenCodingDesktopPetCore/Adapters/Terminal/ShellIntegrationAdapter.swift`
- Test: `Tests/OpenCodingDesktopPetTests/CommandClassifierTests.swift`

- [ ] **Step 1: 更新现有终端 recentSnapshots 测试**

In `readsRecentShellEventsAsSnapshots`, replace the final assertions:

```swift
#expect(snapshots.count == 1)
#expect(snapshots.first?.sourceApp == "terminal")
#expect(snapshots.first?.state == .jumping)
#expect(snapshots.first?.summary == "completed: swift test")
#expect(snapshots.first?.activeCommand == "swift test")
```

Add a second test in the same suite:

```swift
@Test("finished shell command replaces stale running event for same session command")
func finishedCommandReplacesStartedCommandForSameIdentity() throws {
    let root = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        .appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    let logURL = root.appendingPathComponent("events.jsonl")
    try """
    {"source":"shell","sessionId":"s1","cwd":"/tmp/project","command":"swift test","phase":"started","startedAt":"2026-06-19T00:00:00Z"}
    {"source":"shell","sessionId":"s1","cwd":"/tmp/project","command":"swift test","phase":"finished","finishedAt":"2026-06-19T00:00:02Z","exitCode":0}
    {"source":"shell","sessionId":"s2","cwd":"/tmp/project","command":"swift build","phase":"started","startedAt":"2026-06-19T00:00:03Z"}

    """.write(to: logURL, atomically: true, encoding: .utf8)

    let snapshots = try ShellIntegrationAdapter(eventLogURL: logURL).recentSnapshots(limit: 5)

    #expect(snapshots.map(\.activeCommand) == ["swift test", "swift build"])
    #expect(snapshots.map(\.state) == [.jumping, .running])
}
```

Run:

```bash
swift test --filter ShellIntegrationAdapterTests
```

Expected before implementation: FAIL because current code returns both started and finished snapshots for `swift test`.

- [ ] **Step 2: 在 ShellIntegrationAdapter 合并同一命令的最新事件**

Add private identity struct in `ShellIntegrationAdapter.swift`:

```swift
private struct ShellCommandIdentity: Hashable {
    var sessionId: String
    var cwd: String
    var commandFingerprint: String
}
```

Add helper:

```swift
private func identity(for event: ShellCommandEvent) -> ShellCommandIdentity {
    ShellCommandIdentity(
        sessionId: event.sessionId,
        cwd: event.cwd,
        commandFingerprint: redact(event.command)
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    )
}
```

Change `recentSnapshots(...)` so it decodes shell events, processes failure memory in chronological order, but only exposes the latest event per identity:

```swift
let shellEvents = try readShellEvents(maxBytes: maxBytes)
    .sorted { eventOccurredAt($0) < eventOccurredAt($1) }
    .suffix(limit)

let policy = InteractionPolicyEngine()
var failureMemory = FailureMemory()
var latestByIdentity: [ShellCommandIdentity: (event: InteractionEvent, action: PetAction)] = [:]

for shellEvent in shellEvents {
    guard let event = interactionEvent(from: shellEvent) else { continue }
    let outcome = failureMemory.record(event: event, exitCode: event.exitCode)
    let action = policy.resolve(event: event, memoryOutcome: outcome)
    latestByIdentity[identity(for: shellEvent)] = (event, action)
}

return latestByIdentity.values
    .sorted { $0.event.occurredAt < $1.event.occurredAt }
    .map { entry in
        NormalizedSessionSnapshot(
            id: "terminal-\(entry.event.id)",
            title: title(for: entry.action.semanticActivity),
            state: entry.action.visualState,
            updatedAt: entry.event.occurredAt,
            sourceApp: "terminal",
            projectPath: entry.event.projectPath,
            activeTool: "shell",
            activeCommand: entry.event.commandSummary,
            summary: entry.action.message
        )
    }
```

To avoid decoding twice, split current `readEvents(...)` into:

```swift
private func readShellEvents(maxBytes: Int = Self.defaultMaxReadBytes) throws -> [ShellCommandEvent]
private func interactionEvent(from shellEvent: ShellCommandEvent) -> InteractionEvent?
```

Keep public `readEvents(...)` returning `[InteractionEvent]` by mapping `readShellEvents(...)`.

- [ ] **Step 3: 验证 Task 2**

Run:

```bash
swift test --filter ShellIntegrationAdapterTests
swift test --filter PetStatusPresentationTests
```

Expected after implementation: PASS. `swift test` started+finished no longer leaves a separate running snapshot.

---

## Task 3: 解析 Codex exec_command 输出，清理已结束命令

**Files:**
- Modify: `Sources/OpenCodingDesktopPetCore/Adapters/Codex/CodexRolloutParser.swift`
- Test: `Tests/OpenCodingDesktopPetTests/CodexRolloutParserTests.swift`

- [ ] **Step 1: 写 Codex tool output 退出码测试**

Add to `CodexRolloutParserTests.swift`:

```swift
@Test("exec command output with exit code zero clears active command")
func execCommandOutputExitZeroClearsActiveCommand() {
    let jsonl = """
    {"type":"response_item","payload":{"type":"function_call","name":"exec_command","arguments":"{\\"cmd\\":\\"swift test\\"}"}}
    {"type":"response_item","payload":{"type":"function_call_output","output":"Process exited with code 0\\nTest Suite passed"}}
    """

    let status = CodexRolloutParser.parse(jsonl: jsonl)

    #expect(status.state == .jumping)
    #expect(status.matchedEvent == "function_call_output")
    #expect(status.activeTool == nil)
    #expect(status.activeCommand == nil)
    #expect(status.summary == "Command completed")
    #expect(status.lastToolCallSummary == "exec_command: swift test")
}

@Test("exec command output with nonzero exit code marks failure")
func execCommandOutputNonzeroMarksFailure() {
    let jsonl = """
    {"type":"response_item","payload":{"type":"function_call","name":"exec_command","arguments":"{\\"cmd\\":\\"swift test\\"}"}}
    {"type":"response_item","payload":{"type":"function_call_output","output":"Process exited with code 1\\n1 failure"}}
    """

    let status = CodexRolloutParser.parse(jsonl: jsonl)

    #expect(status.state == .failed)
    #expect(status.matchedEvent == "function_call_output")
    #expect(status.activeTool == nil)
    #expect(status.activeCommand == nil)
    #expect(status.summary == "Command failed")
}
```

Run:

```bash
swift test --filter CodexRolloutParserTests
```

Expected before implementation: FAIL because `function_call_output` does not clear `activeCommand`.

- [ ] **Step 2: 提取 function_call_output**

Add helper to `CodexRolloutParser.swift`:

```swift
private static func extractToolOutput(from line: String) -> String? {
    guard let data = line.data(using: .utf8),
          let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    else {
        return nil
    }
    let payload = object["payload"] as? [String: Any] ?? object
    let payloadType = (payload["type"] as? String)?.lowercased()
    guard payloadType == "function_call_output" else {
        return nil
    }
    return (payload["output"] as? String)
        ?? (payload["content"] as? String)
        ?? (payload["message"] as? String)
}

private static func exitCode(from toolOutput: String) -> Int? {
    let patterns = [
        #"(?i)process exited with code\s+(-?\d+)"#,
        #"(?i)exit code[:=]?\s*(-?\d+)"#,
        #""exitCode"\s*:\s*(-?\d+)"#,
        #""exit_code"\s*:\s*(-?\d+)"#
    ]
    for pattern in patterns {
        if let range = toolOutput.range(of: pattern, options: .regularExpression) {
            let matched = String(toolOutput[range])
            if let numberRange = matched.range(of: #"-?\d+"#, options: .regularExpression) {
                return Int(matched[numberRange])
            }
        }
    }
    return nil
}
```

In the parse loop, before waiting/failure/running keyword checks:

```swift
if let toolOutput = extractToolOutput(from: line) {
    matchedEvent = eventType ?? "function_call_output"
    if let code = exitCode(from: toolOutput) {
        activeTool = nil
        activeCommand = nil
        if code == 0 {
            state = .jumping
            summary = "Command completed"
        } else {
            state = .failed
            summary = "Command failed"
        }
    }
    continue
}
```

Keep `lastToolCallSummary` from the preceding `function_call` so the user can still see which command just ended, but stop using it as an active command.

- [ ] **Step 3: 防止后续 agent_message 重新把旧命令标成 active**

No additional code is needed if `activeCommand` is cleared on output and only a new `function_call` sets it again. Add this test to prove it:

```swift
@Test("agent message after completed command does not revive stale active command")
func agentMessageAfterCompletedCommandDoesNotReviveStaleCommand() {
    let jsonl = """
    {"type":"response_item","payload":{"type":"function_call","name":"exec_command","arguments":"{\\"cmd\\":\\"swift test\\"}"}}
    {"type":"response_item","payload":{"type":"function_call_output","output":"Process exited with code 0"}}
    {"type":"event_msg","payload":{"type":"agent_message","message":"测试已经结束，现在整理结果"}}
    """

    let status = CodexRolloutParser.parse(jsonl: jsonl)

    #expect(status.activeCommand == nil)
    #expect(status.activeTool == nil)
    #expect(status.lastPlaintextOutput == "测试已经结束，现在整理结果")
}
```

- [ ] **Step 4: 验证 Task 3**

Run:

```bash
swift test --filter CodexRolloutParserTests
swift test --filter PetStatusPresentationTests
```

Expected after implementation: PASS. Codex tool command结束后不再继续显示为 active running command。

---

## Task 4: 移除完成态中间 metadata 小字

**Files:**
- Modify: `Sources/OpenCodingDesktopPetCore/Overlay/TaskPanelOverlayModel.swift`
- Test: `Tests/OpenCodingDesktopPetTests/TaskPanelOverlayModelTests.swift`

- [ ] **Step 1: 写 complete card metadata 为空的失败测试**

Add:

```swift
@Test
func completedCardsDoNotShowSourceStatusMetadata() {
    let now = Date(timeIntervalSince1970: 1_000)
    let presentation = PetStatusPresentation(
        visualState: .jumping,
        title: "执行成功",
        activityCards: [
            PetActivityCard(
                id: "codex-done",
                title: "Codex 任务完成",
                state: .jumping,
                sourceApp: "codex",
                detail: "可以继续下一步",
                severity: .notice,
                updatedAt: now,
                statusKind: .complete
            )
        ]
    )

    let model = TaskPanelOverlayModel(
        presentation: presentation,
        isCollapsed: false,
        language: .zhHans,
        now: now
    )

    #expect(model.cards[0].metadataText == nil)
    #expect(model.cards[0].statusAccessoryText == nil)
    #expect(model.cards[0].accessibilityLabel == "Codex 任务完成，可以继续下一步")
}
```

Run:

```bash
swift test --filter TaskPanelOverlayModelTests
```

Expected before implementation: FAIL because metadata is currently `codex · 完成 · 刚刚`.

- [ ] **Step 2: 在 TaskPanelCardModel 初始化时跳过完成态 metadata**

Modify `TaskPanelCardModel.init(card:language:now:displayMode:actionText:)`:

```swift
let metadataText: String?
let statusAccessoryText: String?
if card.statusKind == .complete {
    metadataText = nil
    statusAccessoryText = nil
} else {
    let ageText = Self.localizedAgeText(from: card.updatedAt, now: now, language: language)
    metadataText = [card.sourceApp, statusText, ageText]
        .filter { !$0.isEmpty }
        .joined(separator: " · ")
    statusAccessoryText = Self.shouldShowStatusAccessory(for: card)
        ? [statusText, ageText]
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
        : nil
}
```

Adjust accessibility input so complete cards only read title + detail/prompt/action:

```swift
let accessibilityParts: [String?] = card.statusKind == .complete
    ? [Self.compactDisplayText(card.title, limit: 72), promptText, card.detail, actionText]
    : [Self.compactDisplayText(card.title, limit: 72), card.sourceApp, statusText, ageText, promptText, actionText]
```

- [ ] **Step 3: 验证 Task 4**

Run:

```bash
swift test --filter TaskPanelOverlayModelTests
```

Expected after implementation: PASS. 完成态卡片不再显示 `Codex · 完成 · 刚刚` 这一行。

---

## Task 5: 修复关闭按钮，并加入由上到下收缩动画

**Files:**
- Modify: `Sources/OpenCodingDesktopPetCore/Overlay/TaskPanelOverlayView.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/Overlay/OverlayWindowController.swift`
- Test: `Tests/OpenCodingDesktopPetTests/TaskPanelOverlayModelTests.swift`
- Test: `Tests/OpenCodingDesktopPetTests/OverlayWindowControllerTests.swift`

- [ ] **Step 1: 写 controller 级关闭按钮测试**

Add to `OverlayWindowControllerTests.swift`:

```swift
@Test("task card dismiss press reaches controller handler")
func taskCardDismissPressReachesControllerHandler() {
    let controller = OverlayWindowController(preferences: .default)
    var dismissedID: String?
    controller.setTaskCardDismissHandler { dismissedID = $0 }
    controller.show(animationView: NSView(frame: NSRect(x: 0, y: 0, width: 100, height: 100)))
    controller.updateTaskPanel(
        model: TaskPanelOverlayModel(
            cards: [
                TaskPanelCardModel(
                    id: "running-codex",
                    title: "正在处理 Codex 任务",
                    detail: "执行 swift test",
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
    #expect(dismissedID == "running-codex")
}
```

Add test-only method to `OverlayWindowController`:

```swift
public func invokeTaskCardDismissAccessibilityPress() -> Bool {
    containerView?.performTaskCardDismissAccessibilityPress() ?? false
}
```

And in `DraggableContainerView`:

```swift
fileprivate func performTaskCardDismissAccessibilityPress() -> Bool {
    taskPanelView.debugPerformDismissFirstCard()
}
```

Run:

```bash
swift test --filter OverlayWindowControllerTests
```

Expected before implementation: FAIL until the new test method exists; after method wiring it should PASS.

- [ ] **Step 2: 补强关闭按钮真实鼠标点击**

In `CardDismissButtonView`, add:

```swift
override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
    true
}
```

Add the same to `RoundIconButtonView` to keep collapse/resize controls consistent:

```swift
override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
    true
}
```

If manual click still does not trigger because parent drag container receives the event, replace `CardDismissButtonView: NSView` with `CardDismissButtonView: NSButton`:

```swift
private final class CardDismissButtonView: NSButton {
    var onPress: (() -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        isBordered = false
        title = ""
        target = self
        action = #selector(press)
        wantsLayer = true
        setButtonType(.momentaryChange)
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel("隐藏这条实时状态")
        toolTip = "隐藏这条实时状态"
    }

    @objc private func press() {
        onPress?()
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }
}
```

Keep the existing `draw(_:)` body for the circular X icon.

- [ ] **Step 3: 写移除动画测试**

Add to `TaskPanelOverlayModelTests.swift`:

```swift
@Test("removed cards record vertical collapse animation intent")
@MainActor
func removedCardsRecordVerticalCollapseAnimationIntent() {
    let view = TaskPanelOverlayView(frame: NSRect(x: 0, y: 0, width: 720, height: 680))
    view.update(
        model: TaskPanelOverlayModel(
            cards: [
                TaskPanelCardModel(
                    id: "finished",
                    title: "终端命令完成",
                    detail: "测试已通过",
                    statusKind: .complete,
                    severity: .notice
                )
            ],
            isCollapsed: false,
            visualState: .jumping
        )
    )
    view.layoutSubtreeIfNeeded()

    view.update(
        model: TaskPanelOverlayModel(
            cards: [],
            isCollapsed: false,
            visualState: .idle
        )
    )

    #expect(view.debugLastRemovedCardIDs == ["finished"])
}
```

Add debug property to `TaskPanelOverlayView`:

```swift
private var lastRemovedCardIDs: [String] = []

var debugLastRemovedCardIDs: [String] {
    lastRemovedCardIDs
}
```

- [ ] **Step 4: 实现由上到下收缩关闭动画**

Modify `rebuildCards(_:, animated:)` so it computes removed IDs before clearing arranged subviews:

```swift
let nextIDs = Set(cards.map(\.id))
let removedViews = cardViews.compactMap { view -> (id: String, view: TaskPanelCardView)? in
    guard let id = view.model?.id, !nextIDs.contains(id) else { return nil }
    return (id, view)
}
lastRemovedCardIDs = removedViews.map(\.id)
```

For removed views, start a collapse animation before final removal:

```swift
for removed in removedViews {
    animateCardRemoval(removed.view)
}
```

Add:

```swift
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
```

Because arranged subviews are rebuilt immediately, this animation is primarily for visible close/hide transitions. If the immediate stack rebuild makes the animation imperceptible in manual validation, change the implementation to keep removed views in a temporary overlay layer until `0.22` seconds elapse, then remove them:

```swift
DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) { [weak view] in
    view?.removeFromSuperview()
}
```

The final implementation must keep layout stable: no card should remain interactable after dismissal, and the pet window should resize after the animation begins.

- [ ] **Step 5: Animate full panel hide**

Change `setStatusPanelVisible(_:)` to accept animation:

```swift
func setStatusPanelVisible(_ visible: Bool, animated: Bool = true) {
    guard isStatusPanelVisible != visible else { return }
    if !visible, animated {
        lastRemovedCardIDs = cardViews.compactMap(\.model?.id)
        cardViews.forEach { animateCardRemoval($0) }
    }
    isStatusPanelVisible = visible
    cardStack.isHidden = !visible || isCollapsed
    collapseButton.isHidden = !visible
    rebuildPlacementConstraints()
}
```

Update callers in `DraggableContainerView` to use the default animated path for normal updates and `animated: false` only during initial setup.

- [ ] **Step 6: 验证 Task 5**

Run:

```bash
swift test --filter TaskPanelOverlayModelTests
swift test --filter OverlayWindowControllerTests
```

Manual validation:

```bash
./scripts/build-app.sh
open .build/OpenCodingDesktopPet.app
```

Expected: hover card, click X once, card disappears; disappearance starts with vertical shrink/fade instead of instant removal.

---

## Task 6: 全链路验证和安装态检查

**Files:**
- No additional product files.

- [ ] **Step 1: 运行定向测试**

Run:

```bash
swift test --filter PetStatusPresentationTests
swift test --filter ShellIntegrationAdapterTests
swift test --filter CodexRolloutParserTests
swift test --filter TaskPanelOverlayModelTests
swift test --filter OverlayWindowControllerTests
```

Expected: all PASS.

- [ ] **Step 2: 运行完整测试**

Run:

```bash
swift test
```

Expected: all tests PASS. If local Xcode license/toolchain blocks compilation, record exact output and do not claim tests passed.

- [ ] **Step 3: 构建 app**

Run:

```bash
./scripts/build-app.sh
```

Expected:

```text
Built /Users/tashima_meru/Develop/Open-Coding-Desktop-Pet/.build/OpenCodingDesktopPet.app
```

- [ ] **Step 4: 验证终端 started -> finished 不再卡 running**

Write a controlled shell event file:

```bash
mkdir -p ~/.open-coding-pet
cat > ~/.open-coding-pet/events.jsonl <<'EOF'
{"source":"shell","sessionId":"manual1","cwd":"/Users/tashima_meru/Develop/Open-Coding-Desktop-Pet","command":"swift test","phase":"started","startedAt":"2026-06-19T00:00:00Z"}
{"source":"shell","sessionId":"manual1","cwd":"/Users/tashima_meru/Develop/Open-Coding-Desktop-Pet","command":"swift test","phase":"finished","finishedAt":"2026-06-19T00:00:02Z","exitCode":0}
EOF
open .build/OpenCodingDesktopPet.app
```

Expected:

- Within 0-5 seconds: one completion card may appear.
- After 5 seconds: no terminal running card remains.
- No card says `终端命令运行中` for the already finished `swift test`.

- [ ] **Step 5: 验证 Codex exec_command output 不再卡 running**

Use an existing rollout fixture or create a temporary parser fixture in tests with:

```jsonl
{"type":"response_item","payload":{"type":"function_call","name":"exec_command","arguments":"{\"cmd\":\"swift test\"}"}}
{"type":"response_item","payload":{"type":"function_call_output","output":"Process exited with code 0\nTest Suite passed"}}
```

Expected in diagnostics:

- `activeCommand: n/a` after output.
- State is `jumping` for at most 5 seconds, then idle/no bubble.

- [ ] **Step 6: 验证安装态 app**

Because this repo previously had dev-build and installed-app differences, validate installed app separately:

```bash
INSTALL_TO_APPLICATIONS=1 ./scripts/build-app.sh
open /Applications/OpenCodingDesktopPet.app
```

Expected:

- `/Applications/OpenCodingDesktopPet.app` shows the same close-button behavior.
- Completed task bubble disappears after at most 5 seconds.
- The completion card has no `Codex · 完成 · 刚刚` metadata line.

## Suggested commit split

- Commit 1: `fix: 收敛状态气泡完成态展示时间`
  - Presenter freshness policy, idle no fallback, AppController visibility.
- Commit 2: `fix: 终端和 Codex 命令结束后清理运行态`
  - Shell event lifecycle merge, Codex function_call_output exit parsing.
- Commit 3: `fix: 状态气泡关闭交互和退出动画`
  - Close button first-mouse/controller path, removal animation, metadata cleanup.

## Self-review checklist

- [ ] 完成态 Codex/terminal card 不超过 5 秒。
- [ ] 已 finished 的 terminal command 不再保留 started/running snapshot。
- [ ] Codex `exec_command` 输出退出码后不再保留 `activeCommand`。
- [ ] idle 且无活动时 overlay 不显示 fallback 气泡。
- [ ] complete card 没有 `Codex · 完成 · 刚刚` 中间行。
- [ ] 关闭按钮鼠标点击和 accessibility press 都能触发同一 dismiss handler。
- [ ] 自动隐藏和手动关闭都能触发由上到下收缩动画。
- [ ] 等待确认、失败、高风险命令仍然保留，不被 5 秒完成态规则误删。
