# Screenshot Style Task Panel Overlay Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking. When spawning any Codex subagent, pass `model = "gpt-5.3-codex-spark"`.

**Goal:** 把当前单气泡桌宠改成截图风格的透明悬浮面板：上方展示 Codex 任务卡片，右侧有折叠和缩放控件，下方展示桌宠角色动画。

**Architecture:** 继续保持 AppKit 原生实现，不引入 SwiftUI。`PetStatusPresentation` 负责产出展示数据，`OverlayWindowController` 只负责窗口和交互，新增独立 overlay view 文件渲染卡片、控件和宠物区域。完成态保留放在 AppController 的 UI 层缓存，不污染 Codex adapter 的事实采集。

**Tech Stack:** Swift 6.3, SwiftPM, AppKit, CALayer/NSView, Swift Testing.

---

## 文件结构

- Modify: `Sources/OpenCodingDesktopPetCore/Presentation/PetStatusPresentation.swift`
  - 给 `PetActivityCard` 增加 UI 所需状态：`isLoading`、`isComplete`、`statusKind`。
  - 保持 presenter 仍只从 snapshot/action 生成纯数据。
- Modify: `Sources/OpenCodingDesktopPetCore/App/AppController.swift`
  - 维护 recent completed card 缓存。
  - 生成 `TaskPanelOverlayModel` 并推给 overlay。
- Modify: `Sources/OpenCodingDesktopPetCore/Overlay/OverlayWindowController.swift`
  - 从单气泡 API 升级为 panel model API。
  - 保留拖拽、缩放、点击穿透和偏好保存。
- Create: `Sources/OpenCodingDesktopPetCore/Overlay/TaskPanelOverlayModel.swift`
  - 定义 overlay view 的纯 UI model，避免 view 依赖业务 presenter。
- Create: `Sources/OpenCodingDesktopPetCore/Overlay/TaskPanelOverlayView.swift`
  - 渲染截图风格：任务卡片栈、折叠按钮、宠物内容区域、圆形缩放按钮。
- Modify: `Sources/OpenCodingDesktopPetCore/Settings/OverlayPreferences.swift`
  - 调整默认窗口比例和尺寸，新增 `isTaskPanelCollapsed`。
- Modify: `Sources/OpenCodingDesktopPetCore/Settings/SettingsWindowController.swift`
  - 偏好读写兼容新增字段；设置页可暂不暴露折叠开关。
- Modify: `Sources/OpenCodingDesktopPetCore/Pets/PetPackageLoader.swift`
  - 保持当前加载策略；补充可诊断文案，不在本任务硬编码截图角色。
- Test: `Tests/OpenCodingDesktopPetTests/PetStatusPresentationTests.swift`
- Test: `Tests/OpenCodingDesktopPetTests/OverlayPreferencesTests.swift`
- Test: `Tests/OpenCodingDesktopPetTests/TaskPanelOverlayModelTests.swift`

## 非目标

- 不在本任务里生成截图中的具体角色图。程序侧先完成可承载真实资源的面板和宠物包路径；角色资源通过 `~/.codex/pets/<pet-id>` 或后续素材任务接入。
- 不重写 Codex SQLite/rollout 解析。
- 不重做设置页视觉。
- 不引入 SwiftUI 或第三方布局库。

## 验收标准

- 默认打开后窗口尺寸接近截图比例，上半部能显示 1-3 张白色圆角任务卡。
- 运行中任务卡右侧显示小 loading ring；完成卡右侧显示绿色勾。
- 折叠按钮能隐藏/显示任务卡区域，宠物区域仍可见。
- 右下角圆形缩放按钮继续支持拖拽缩放并保存窗口 frame。
- 没有真实宠物包时仍显示 fallback，但布局不会被 fallback 撑坏。
- `swift test` 通过。
- `swift build` 通过。

## 当前界面差距诊断

当前运行界面不是“接近目标但需要微调”，而是仍处在 debug placeholder 形态：

- 宠物资产缺失：当前红色椭圆来自 fallback placeholder，不是角色。目标截图需要透明角色/动画资源包；没有真实资源时，最终视觉只能验证布局，不能代表成品。
- 信息架构过窄：当前只有一个深色状态气泡，例如 `Terminal debugging / failed:/Us`；目标是多任务卡片栈，每张卡独立展示标题、摘要、状态图标和进度。
- 状态颜色用错层级：当前失败态把宠物本体染成大红色，视觉像错误警报。目标应该让宠物保持角色本体，失败/运行/完成通过卡片图标、边框和小状态控件表达。
- 布局没有面板结构：当前是“椭圆 + 气泡 + resize 线条”堆在空白窗口里；目标需要固定层级：上方任务卡、中部折叠按钮、下方宠物、右下角圆形缩放按钮。
- 控件仍是开发占位：右下角几条灰线不像成品控件；目标需要独立圆形按钮、明确命中区、折叠按钮和状态 indicator。
- 文案仍偏机器日志：`failed:/Us` 这类截断路径不可读。目标文案应是用户能理解的短标题，例如“终端命令失败”“正在排查失败”，细节再做一行摘要截断。
- 视觉语言不一致：当前深红气泡、红色椭圆、灰色线条混在一起。目标是轻量桌面伴侣，使用白色卡片、软阴影、清晰状态图标和角色主视觉。

因此本计划的优先级不是单纯调 CSS/AppKit 参数，而是先完成三层替换：

1. View 层：用 `TaskPanelOverlayView` 替换 `StatusBubbleView` 的主展示职责。
2. Model 层：把 `PetStatusPresentation.activityCards` 真正渲染成任务卡片，而不是压成一行气泡。
3. Asset 层：接入真实宠物包路径并保留 fallback 诊断，避免把 placeholder 误认为最终视觉。

---

### Task 1: 扩展任务卡展示模型

**Files:**
- Modify: `Sources/OpenCodingDesktopPetCore/Presentation/PetStatusPresentation.swift`
- Test: `Tests/OpenCodingDesktopPetTests/PetStatusPresentationTests.swift`

- [ ] **Step 1: 写失败测试，覆盖完成态和 loading 态**

在 `Tests/OpenCodingDesktopPetTests/PetStatusPresentationTests.swift` 添加：

```swift
@Test
func activityCardsExposeVisualStatusFlags() {
    let presenter = PetStatusPresenter()
    let now = Date()
    let snapshots = [
        NormalizedSessionSnapshot(
            id: "done",
            title: "AI提示-功能",
            state: .jumping,
            updatedAt: now,
            summary: "就绪"
        ),
        NormalizedSessionSnapshot(
            id: "running",
            title: "完善 Codex Pet 功能",
            state: .running,
            updatedAt: now.addingTimeInterval(1),
            summary: "README.md 已重写完成。现在我会新增 FEATURE.md"
        )
    ]

    let presentation = presenter.presentation(
        snapshots: snapshots,
        resolvedState: .running,
        language: .zhHans
    )

    #expect(presentation.activityCards.count == 2)
    #expect(presentation.activityCards.first { $0.id == "done" }?.isComplete == true)
    #expect(presentation.activityCards.first { $0.id == "done" }?.isLoading == false)
    #expect(presentation.activityCards.first { $0.id == "running" }?.isLoading == true)
    #expect(presentation.activityCards.first { $0.id == "running" }?.isComplete == false)
}
```

- [ ] **Step 2: 运行测试，确认失败**

Run:

```bash
swift test --filter PetStatusPresentationTests/activityCardsExposeVisualStatusFlags
```

Expected:

```text
error: value of type 'PetActivityCard' has no member 'isComplete'
```

- [ ] **Step 3: 修改 `PetActivityCard`**

在 `Sources/OpenCodingDesktopPetCore/Presentation/PetStatusPresentation.swift` 中把 `PetActivityCard` 改成：

```swift
public enum PetActivityCardStatusKind: String, Codable, Equatable, Sendable {
    case idle
    case loading
    case complete
    case warning
    case critical
}

public struct PetActivityCard: Equatable, Sendable {
    public var id: String
    public var title: String
    public var state: NormalizedPetState
    public var sourceApp: String
    public var detail: String?
    public var activeLanguage: String?
    public var severity: PetStatusSeverity
    public var updatedAt: Date
    public var statusKind: PetActivityCardStatusKind

    public var isLoading: Bool {
        statusKind == .loading
    }

    public var isComplete: Bool {
        statusKind == .complete
    }

    public init(
        id: String,
        title: String,
        state: NormalizedPetState,
        sourceApp: String,
        detail: String? = nil,
        activeLanguage: String? = nil,
        severity: PetStatusSeverity,
        updatedAt: Date,
        statusKind: PetActivityCardStatusKind
    ) {
        self.id = id
        self.title = title
        self.state = state
        self.sourceApp = sourceApp
        self.detail = detail
        self.activeLanguage = activeLanguage
        self.severity = severity
        self.updatedAt = updatedAt
        self.statusKind = statusKind
    }
}
```

- [ ] **Step 4: 增加 status 映射**

在 `PetStatusPresenter` 内新增：

```swift
private func cardStatusKind(state: NormalizedPetState, severity: PetStatusSeverity) -> PetActivityCardStatusKind {
    if severity == .critical {
        return .critical
    }
    if severity == .warning {
        return .warning
    }

    switch state {
    case .running, .waiting, .review:
        return .loading
    case .jumping:
        return .complete
    case .idle, .waving, .draggingLeft, .draggingRight:
        return .idle
    case .failed:
        return .critical
    }
}
```

修改 `activityCards(from:language:)` 中的 `PetActivityCard(...)`：

```swift
let cardSeverity = severity(for: snapshot.state, activity: activity)
return PetActivityCard(
    id: snapshot.id,
    title: snapshot.title.isEmpty ? Localizer.text(localizerKey(for: snapshot.state), language: language) : snapshot.title,
    state: snapshot.state,
    sourceApp: snapshot.sourceApp,
    detail: detail,
    activeLanguage: snapshot.activeLanguage,
    severity: cardSeverity,
    updatedAt: snapshot.updatedAt,
    statusKind: cardStatusKind(state: snapshot.state, severity: cardSeverity)
)
```

- [ ] **Step 5: 运行测试**

Run:

```bash
swift test --filter PetStatusPresentationTests
```

Expected:

```text
Test run ... passed
```

- [ ] **Step 7: Commit**

```bash
git add Sources/OpenCodingDesktopPetCore/Presentation/PetStatusPresentation.swift Tests/OpenCodingDesktopPetTests/PetStatusPresentationTests.swift
git commit -m "feat: expose pet activity card visual status"
```

---

### Task 2: 定义截图式 overlay UI model

**Files:**
- Create: `Sources/OpenCodingDesktopPetCore/Overlay/TaskPanelOverlayModel.swift`
- Create: `Tests/OpenCodingDesktopPetTests/TaskPanelOverlayModelTests.swift`

- [ ] **Step 1: 写 model 测试**

创建 `Tests/OpenCodingDesktopPetTests/TaskPanelOverlayModelTests.swift`：

```swift
import Foundation
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("TaskPanelOverlayModel")
struct TaskPanelOverlayModelTests {
    @Test
    func buildsCardsFromPresentationAndLimitsToThree() {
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
            isCollapsed: false,
            maxCards: 3
        )

        #expect(model.cards.count == 3)
        #expect(model.cards[0].title == "Task 0")
        #expect(model.cards[0].statusKind == .loading)
        #expect(model.isCollapsed == false)
    }
}
```

- [ ] **Step 2: 运行测试，确认失败**

Run:

```bash
swift test --filter TaskPanelOverlayModelTests
```

Expected:

```text
error: cannot find 'TaskPanelOverlayModel' in scope
```

- [ ] **Step 3: 创建 model 文件**

创建 `Sources/OpenCodingDesktopPetCore/Overlay/TaskPanelOverlayModel.swift`：

```swift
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
        maxCards: Int = 3
    ) {
        let sourceCards = presentation.activityCards.isEmpty
            ? [
                PetActivityCard(
                    id: "presentation-fallback",
                    title: presentation.bannerTitle,
                    state: presentation.visualState,
                    sourceApp: "open-coding-pet",
                    detail: presentation.bannerDetail,
                    severity: presentation.severity,
                    updatedAt: Date(),
                    statusKind: presentation.isLoading ? .loading : .idle
                )
            ]
            : presentation.activityCards

        self.cards = sourceCards.prefix(max(0, maxCards)).map(TaskPanelCardModel.init(card:))
        self.isCollapsed = isCollapsed
        self.visualState = presentation.visualState
    }
}

public struct TaskPanelCardModel: Equatable, Sendable {
    public var id: String
    public var title: String
    public var detail: String?
    public var statusKind: PetActivityCardStatusKind
    public var severity: PetStatusSeverity

    public init(
        id: String,
        title: String,
        detail: String?,
        statusKind: PetActivityCardStatusKind,
        severity: PetStatusSeverity
    ) {
        self.id = id
        self.title = title
        self.detail = detail
        self.statusKind = statusKind
        self.severity = severity
    }

    public init(card: PetActivityCard) {
        self.init(
            id: card.id,
            title: card.title,
            detail: card.detail,
            statusKind: card.statusKind,
            severity: card.severity
        )
    }
}
```

- [ ] **Step 4: 运行测试**

Run:

```bash
swift test --filter TaskPanelOverlayModelTests
```

Expected:

```text
Test run ... passed
```

- [ ] **Step 5: Commit**

```bash
git add Sources/OpenCodingDesktopPetCore/Overlay/TaskPanelOverlayModel.swift Tests/OpenCodingDesktopPetTests/TaskPanelOverlayModelTests.swift
git commit -m "feat: add task panel overlay model"
```

---

### Task 3: 实现截图式 AppKit overlay view

**Files:**
- Create: `Sources/OpenCodingDesktopPetCore/Overlay/TaskPanelOverlayView.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/Overlay/OverlayWindowController.swift`

- [ ] **Step 1: 创建 `TaskPanelOverlayView.swift`**

创建 `Sources/OpenCodingDesktopPetCore/Overlay/TaskPanelOverlayView.swift`：

```swift
import AppKit

@MainActor
final class TaskPanelOverlayView: NSView {
    let petContentContainer = NSView()
    let resizeButton = RoundIconButtonView(kind: .resize)
    let collapseButton = RoundIconButtonView(kind: .collapse)

    private let cardStack = NSStackView()
    private var cardViews: [TaskPanelCardView] = []
    private var isCollapsed = false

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
        isCollapsed = model.isCollapsed
        cardStack.isHidden = model.isCollapsed
        collapseButton.setCollapsed(model.isCollapsed)
        rebuildCards(model.cards)
    }

    private func configure() {
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor

        cardStack.orientation = .vertical
        cardStack.alignment = .leading
        cardStack.spacing = 14

        addSubview(cardStack)
        addSubview(petContentContainer)
        addSubview(collapseButton)
        addSubview(resizeButton)

        cardStack.translatesAutoresizingMaskIntoConstraints = false
        petContentContainer.translatesAutoresizingMaskIntoConstraints = false
        collapseButton.translatesAutoresizingMaskIntoConstraints = false
        resizeButton.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            cardStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 18),
            cardStack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -42),
            cardStack.topAnchor.constraint(equalTo: topAnchor, constant: 18),

            collapseButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -28),
            collapseButton.topAnchor.constraint(equalTo: cardStack.bottomAnchor, constant: 12),
            collapseButton.widthAnchor.constraint(equalToConstant: 54),
            collapseButton.heightAnchor.constraint(equalToConstant: 54),

            petContentContainer.widthAnchor.constraint(equalTo: widthAnchor, multiplier: 0.46),
            petContentContainer.heightAnchor.constraint(equalTo: petContentContainer.widthAnchor, multiplier: 1.15),
            petContentContainer.centerXAnchor.constraint(equalTo: centerXAnchor, constant: 94),
            petContentContainer.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -74),

            resizeButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -28),
            resizeButton.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -36),
            resizeButton.widthAnchor.constraint(equalToConstant: 38),
            resizeButton.heightAnchor.constraint(equalToConstant: 38)
        ])
    }

    private func rebuildCards(_ cards: [TaskPanelCardModel]) {
        cardViews.forEach { $0.removeFromSuperview() }
        cardViews = cards.map { card in
            let view = TaskPanelCardView()
            view.update(card)
            view.translatesAutoresizingMaskIntoConstraints = false
            view.widthAnchor.constraint(equalTo: cardStack.widthAnchor).isActive = true
            view.heightAnchor.constraint(greaterThanOrEqualToConstant: card.detail == nil ? 92 : 126).isActive = true
            cardStack.addArrangedSubview(view)
            return view
        }
    }
}

@MainActor
private final class TaskPanelCardView: NSView {
    private let titleLabel = NSTextField(labelWithString: "")
    private let detailLabel = NSTextField(labelWithString: "")
    private let statusView = CardStatusIndicatorView()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        configure()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func update(_ card: TaskPanelCardModel) {
        titleLabel.stringValue = card.title
        detailLabel.stringValue = card.detail ?? ""
        detailLabel.isHidden = (card.detail ?? "").isEmpty
        statusView.update(kind: card.statusKind, severity: card.severity)
    }

    private func configure() {
        wantsLayer = true
        layer?.backgroundColor = NSColor.windowBackgroundColor.withAlphaComponent(0.96).cgColor
        layer?.cornerRadius = 28
        layer?.borderWidth = 1
        layer?.borderColor = NSColor.separatorColor.withAlphaComponent(0.35).cgColor
        layer?.shadowColor = NSColor.black.cgColor
        layer?.shadowOpacity = 0.12
        layer?.shadowRadius = 4
        layer?.shadowOffset = CGSize(width: 0, height: -2)

        titleLabel.font = .systemFont(ofSize: 26, weight: .bold)
        titleLabel.lineBreakMode = .byTruncatingTail
        detailLabel.font = .systemFont(ofSize: 25, weight: .regular)
        detailLabel.lineBreakMode = .byTruncatingTail
        detailLabel.maximumNumberOfLines = 2

        let textStack = NSStackView()
        textStack.orientation = .vertical
        textStack.alignment = .leading
        textStack.spacing = 4
        textStack.addArrangedSubview(titleLabel)
        textStack.addArrangedSubview(detailLabel)

        addSubview(textStack)
        addSubview(statusView)
        textStack.translatesAutoresizingMaskIntoConstraints = false
        statusView.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            textStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 40),
            textStack.trailingAnchor.constraint(equalTo: statusView.leadingAnchor, constant: -18),
            textStack.centerYAnchor.constraint(equalTo: centerYAnchor),
            statusView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -22),
            statusView.topAnchor.constraint(equalTo: topAnchor, constant: 22),
            statusView.widthAnchor.constraint(equalToConstant: 26),
            statusView.heightAnchor.constraint(equalToConstant: 26)
        ])
    }
}

@MainActor
private final class CardStatusIndicatorView: NSView {
    private var kind: PetActivityCardStatusKind = .idle
    private var severity: PetStatusSeverity = .normal
    private let spinner = NSProgressIndicator()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        spinner.style = .spinning
        spinner.controlSize = .small
        spinner.isDisplayedWhenStopped = false
        addSubview(spinner)
        spinner.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            spinner.centerXAnchor.constraint(equalTo: centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func update(kind: PetActivityCardStatusKind, severity: PetStatusSeverity) {
        self.kind = kind
        self.severity = severity
        if kind == .loading {
            spinner.startAnimation(nil)
        } else {
            spinner.stopAnimation(nil)
        }
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard kind != .loading else { return }
        let rect = bounds.insetBy(dx: 2, dy: 2)
        switch kind {
        case .complete:
            NSColor.systemGreen.setFill()
            NSBezierPath(ovalIn: rect).fill()
            NSColor.white.setStroke()
            let path = NSBezierPath()
            path.lineWidth = 3
            path.lineCapStyle = .round
            path.lineJoinStyle = .round
            path.move(to: NSPoint(x: rect.minX + 6, y: rect.midY))
            path.line(to: NSPoint(x: rect.midX - 1, y: rect.minY + 7))
            path.line(to: NSPoint(x: rect.maxX - 6, y: rect.maxY - 7))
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
        case .loading:
            break
        }
    }
}

@MainActor
final class RoundIconButtonView: NSView {
    enum Kind {
        case collapse
        case resize
    }

    private let kind: Kind
    private var isCollapsed = false

    init(kind: Kind) {
        self.kind = kind
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = NSColor.windowBackgroundColor.withAlphaComponent(0.94).cgColor
        layer?.cornerRadius = kind == .collapse ? 27 : 12
        layer?.shadowColor = NSColor.black.cgColor
        layer?.shadowOpacity = 0.10
        layer?.shadowRadius = 4
        layer?.shadowOffset = CGSize(width: 0, height: -2)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func setCollapsed(_ collapsed: Bool) {
        isCollapsed = collapsed
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.secondaryLabelColor.setStroke()
        let path = NSBezierPath()
        path.lineWidth = 3
        path.lineCapStyle = .round
        path.lineJoinStyle = .round

        switch kind {
        case .collapse:
            let midY = bounds.midY + (isCollapsed ? -2 : 2)
            path.move(to: NSPoint(x: bounds.midX - 10, y: midY + (isCollapsed ? 0 : 4)))
            path.line(to: NSPoint(x: bounds.midX, y: midY + (isCollapsed ? 8 : -4)))
            path.line(to: NSPoint(x: bounds.midX + 10, y: midY + (isCollapsed ? 0 : 4)))
        case .resize:
            path.move(to: NSPoint(x: bounds.minX + 11, y: bounds.maxY - 11))
            path.line(to: NSPoint(x: bounds.minX + 11, y: bounds.midY + 1))
            path.move(to: NSPoint(x: bounds.minX + 11, y: bounds.maxY - 11))
            path.line(to: NSPoint(x: bounds.midX - 1, y: bounds.maxY - 11))
            path.move(to: NSPoint(x: bounds.maxX - 11, y: bounds.minY + 11))
            path.line(to: NSPoint(x: bounds.maxX - 11, y: bounds.midY - 1))
            path.move(to: NSPoint(x: bounds.maxX - 11, y: bounds.minY + 11))
            path.line(to: NSPoint(x: bounds.midX + 1, y: bounds.minY + 11))
        }

        path.stroke()
    }
}
```

- [ ] **Step 2: 在 `OverlayWindowController` 中使用新 view**

把 `DraggableContainerView` 的 `statusBubble` 替换为 `taskPanelView`：

```swift
private let taskPanelView = TaskPanelOverlayView()
```

在 init 中：

```swift
addSubview(taskPanelView)
taskPanelView.translatesAutoresizingMaskIntoConstraints = false
taskPanelView.installPetContent(content)

NSLayoutConstraint.activate([
    taskPanelView.leadingAnchor.constraint(equalTo: leadingAnchor),
    taskPanelView.trailingAnchor.constraint(equalTo: trailingAnchor),
    taskPanelView.topAnchor.constraint(equalTo: topAnchor),
    taskPanelView.bottomAnchor.constraint(equalTo: bottomAnchor)
])
```

删除旧的 `addSubview(content)`、`addSubview(statusBubble)` 以及旧 content/statusBubble constraints。

- [ ] **Step 3: 添加 model 更新 API**

在 `OverlayWindowController` 新增：

```swift
public func updateTaskPanel(model: TaskPanelOverlayModel, isVisible: Bool) {
    containerView?.updateTaskPanel(model: model, isVisible: isVisible && currentPreferences.showStatusBubble)
}
```

在 `DraggableContainerView` 新增：

```swift
fileprivate func updateTaskPanel(model: TaskPanelOverlayModel, isVisible: Bool) {
    taskPanelView.update(model: model)
    taskPanelView.isHidden = !isVisible
}
```

保留旧 `updateStatusBubble(...)` 一个提交周期，内部桥接到 fallback model，避免 AppController 同时改动过大：

```swift
public func updateStatusBubble(
    title: String,
    detail: String?,
    isLoading: Bool = false,
    severity: PetStatusSeverity = .normal,
    isVisible: Bool
) {
    let card = TaskPanelCardModel(
        id: "legacy-status-bubble",
        title: title,
        detail: detail,
        statusKind: isLoading ? .loading : .idle,
        severity: severity
    )
    updateTaskPanel(
        model: TaskPanelOverlayModel(cards: [card], isCollapsed: false, visualState: .running),
        isVisible: isVisible
    )
}
```

- [ ] **Step 4: 运行构建**

Run:

```bash
swift build
```

Expected:

```text
Build complete!
```

- [ ] **Step 5: Commit**

```bash
git add Sources/OpenCodingDesktopPetCore/Overlay/TaskPanelOverlayView.swift Sources/OpenCodingDesktopPetCore/Overlay/OverlayWindowController.swift
git commit -m "feat: render screenshot style task panel overlay"
```

---

### Task 4: 调整窗口尺寸、折叠偏好和交互区域

**Files:**
- Modify: `Sources/OpenCodingDesktopPetCore/Settings/OverlayPreferences.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/Overlay/OverlayWindowController.swift`
- Test: `Tests/OpenCodingDesktopPetTests/OverlayPreferencesTests.swift`

- [ ] **Step 1: 写偏好测试**

在 `Tests/OpenCodingDesktopPetTests/OverlayPreferencesTests.swift` 添加：

```swift
@Test
func defaultsUseTaskPanelWindowGeometry() {
    let preferences = OverlayPreferences.default

    #expect(preferences.frame.width == 586)
    #expect(preferences.frame.height == 630)
    #expect(preferences.lockAspectRatio == false)
    #expect(preferences.isTaskPanelCollapsed == false)
}

@Test
func decodeMigratesMissingTaskPanelCollapseFlag() throws {
    let data = """
    {
      "frame": { "x": 100, "y": 200, "width": 128, "height": 138.6666666667 },
      "alwaysOnTop": true,
      "isClickThrough": false,
      "lockAspectRatio": true,
      "language": "zhHans"
    }
    """.data(using: .utf8)!

    let preferences = try JSONDecoder().decode(OverlayPreferences.self, from: data)

    #expect(preferences.isTaskPanelCollapsed == false)
}
```

- [ ] **Step 2: 运行测试，确认失败**

Run:

```bash
swift test --filter OverlayPreferencesTests
```

Expected:

```text
error: value of type 'OverlayPreferences' has no member 'isTaskPanelCollapsed'
```

- [ ] **Step 3: 修改 `OverlayPreferences`**

在 struct 中新增：

```swift
public var isTaskPanelCollapsed: Bool
```

调整默认 frame：

```swift
public static let codexWindowAspectRatio: Double = 586.0 / 630.0
public static let defaultFrame = CodableRect(
    x: 240,
    y: 160,
    width: 586,
    height: 630
)
```

把默认偏好改为：

```swift
lockAspectRatio: false,
showStatusBubble: true,
showResizeHandle: true,
isTaskPanelCollapsed: false,
```

修改 initializer、`CodingKeys` 和 `init(from:)`：

```swift
case isTaskPanelCollapsed
```

```swift
self.isTaskPanelCollapsed = try container.decodeIfPresent(Bool.self, forKey: .isTaskPanelCollapsed) ?? false
```

- [ ] **Step 4: 让折叠按钮可点击**

在 `OverlayWindowController` initializer 增加 callback 参数：

```swift
onCollapseToggled: @escaping (Bool) -> Void = { _ in }
```

保存为 property：

```swift
private let onCollapseToggled: (Bool) -> Void
```

在 `DraggableContainerView` 中给 `TaskPanelOverlayView.collapseButton` 添加 mouse handling。最小实现是在 `DraggableContainerView.mouseDown` 中识别 collapse button：

```swift
if taskPanelView.collapseButton.frame.contains(convert(event.locationInWindow, from: nil)) {
    interactionMode = .drag
    onCollapseToggle()
    return
}
```

把 `InteractionMode` 保持为 `.drag/.resize`，新增 `onCollapseToggle: () -> Void` 参数。

- [ ] **Step 5: 运行测试和构建**

Run:

```bash
swift test --filter OverlayPreferencesTests
swift build
```

Expected:

```text
Test run ... passed
Build complete!
```

- [ ] **Step 6: Commit**

```bash
git add Sources/OpenCodingDesktopPetCore/Settings/OverlayPreferences.swift Sources/OpenCodingDesktopPetCore/Overlay/OverlayWindowController.swift Tests/OpenCodingDesktopPetTests/OverlayPreferencesTests.swift
git commit -m "feat: add task panel window preferences"
```

---

### Task 5: AppController 接入 task panel model 和完成态保留

**Files:**
- Modify: `Sources/OpenCodingDesktopPetCore/App/AppController.swift`
- Test: `Tests/OpenCodingDesktopPetTests/TaskPanelOverlayModelTests.swift`

- [ ] **Step 1: 给 model 测试补 fallback 行为**

在 `TaskPanelOverlayModelTests.swift` 添加：

```swift
@Test
func presentationWithoutCardsUsesFallbackCard() {
    let presentation = PetStatusPresentation(
        visualState: .idle,
        title: "AI提示-功能",
        bannerDetail: "就绪",
        isLoading: false,
        severity: .notice
    )

    let model = TaskPanelOverlayModel(
        presentation: presentation,
        isCollapsed: false,
        maxCards: 3
    )

    #expect(model.cards.count == 1)
    #expect(model.cards[0].title == "AI提示-功能")
    #expect(model.cards[0].detail == "就绪")
}
```

- [ ] **Step 2: 在 AppController 增加完成态缓存**

在 `AppController` property 区添加：

```swift
private var recentCompletedCardsByID: [String: PetActivityCard] = [:]
private let completedCardHoldDuration: TimeInterval = 90
```

新增 helper：

```swift
private func presentationWithRecentCompletions(_ presentation: PetStatusPresentation) -> PetStatusPresentation {
    var merged = presentation
    let now = Date()

    for card in presentation.activityCards where card.isComplete {
        recentCompletedCardsByID[card.id] = card
    }

    recentCompletedCardsByID = recentCompletedCardsByID.filter { _, card in
        now.timeIntervalSince(card.updatedAt) <= completedCardHoldDuration
    }

    let existingIDs = Set(merged.activityCards.map(\.id))
    let retained = recentCompletedCardsByID.values
        .filter { !existingIDs.contains($0.id) }
        .sorted { $0.updatedAt > $1.updatedAt }

    merged.activityCards = Array((merged.activityCards + retained).prefix(3))
    return merged
}
```

- [ ] **Step 3: 替换 status bubble 更新**

把 `updateStatusBubbleFromCurrentSnapshots()` 改为：

```swift
private func updateStatusBubbleFromCurrentSnapshots() {
    let presentation = statusPresenter.presentation(
        snapshots: Array(snapshotsByID.values),
        resolvedState: currentResolvedState,
        language: preferences.language
    )
    let mergedPresentation = presentationWithRecentCompletions(presentation)
    let model = TaskPanelOverlayModel(
        presentation: mergedPresentation,
        isCollapsed: preferences.isTaskPanelCollapsed,
        maxCards: 3
    )
    overlayController.updateTaskPanel(
        model: model,
        isVisible: preferences.showStatusBubble
    )
}
```

- [ ] **Step 4: 接入折叠保存**

构造 `OverlayWindowController` 时传入：

```swift
onCollapseToggled: { [weak self] collapsed in
    guard let self else { return }
    self.preferences.isTaskPanelCollapsed = collapsed
    try? self.preferencesStore.save(self.preferences)
    self.updateStatusBubbleFromCurrentSnapshots()
}
```

如果 Task 4 的 `OverlayWindowController` initializer 参数顺序不同，保持现有 `preferences/onInteractionEnd/onDragStateChanged` 顺序，只追加 `onCollapseToggled`。

- [ ] **Step 5: 运行测试和构建**

Run:

```bash
swift test --filter TaskPanelOverlayModelTests
swift build
```

Expected:

```text
Test run ... passed
Build complete!
```

- [ ] **Step 6: Commit**

```bash
git add Sources/OpenCodingDesktopPetCore/App/AppController.swift Tests/OpenCodingDesktopPetTests/TaskPanelOverlayModelTests.swift
git commit -m "feat: connect task panel overlay to app state"
```

---

### Task 6: 视觉微调到截图尺寸

**Files:**
- Modify: `Sources/OpenCodingDesktopPetCore/Overlay/TaskPanelOverlayView.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/Overlay/OverlayWindowController.swift`

- [ ] **Step 1: 固定卡片圆角和字体比例**

在 `TaskPanelCardView.configure()` 中确认使用：

```swift
layer?.cornerRadius = 28
titleLabel.font = .systemFont(ofSize: 26, weight: .bold)
detailLabel.font = .systemFont(ofSize: 25, weight: .regular)
```

若中文长标题过宽，把 title 调整为最多两行：

```swift
titleLabel.maximumNumberOfLines = 2
titleLabel.lineBreakMode = .byTruncatingTail
```

- [ ] **Step 2: 调整宠物区域位置**

在 `TaskPanelOverlayView.configure()` 调整宠物约束到截图位置：

```swift
petContentContainer.widthAnchor.constraint(equalTo: widthAnchor, multiplier: 0.36),
petContentContainer.heightAnchor.constraint(equalTo: petContentContainer.widthAnchor, multiplier: 1.12),
petContentContainer.centerXAnchor.constraint(equalTo: centerXAnchor, constant: 92),
petContentContainer.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -88),
```

- [ ] **Step 3: 保证透明窗口不显示旧气泡黑底**

检查 `StatusBubbleView` 不再被加入 view hierarchy。保留类可以暂时存在，但 `DraggableContainerView` 不应再持有 `statusBubble` property。

- [ ] **Step 4: 运行构建**

Run:

```bash
swift build
```

Expected:

```text
Build complete!
```

- [ ] **Step 5: 人工视觉验收**

Run:

```bash
swift run OpenCodingDesktopPet
```

Expected:

```text
应用启动；桌面显示透明悬浮窗口，卡片区域是白色圆角卡，右下角有圆形缩放控件。
```

人工检查：

- 卡片没有贴边。
- 折叠按钮在卡片下方右侧。
- 宠物或 placeholder 位于窗口右下偏中。
- 缩放按钮能拖动改变窗口尺寸。

- [ ] **Step 6: Commit**

```bash
git add Sources/OpenCodingDesktopPetCore/Overlay/TaskPanelOverlayView.swift Sources/OpenCodingDesktopPetCore/Overlay/OverlayWindowController.swift
git commit -m "style: tune task panel overlay layout"
```

---

### Task 7: 真实宠物包接入检查和文档

**Files:**
- Modify: `README.md`
- Modify: `FEATURE.md`

- [ ] **Step 1: 补 README 说明**

在 `README.md` 的“宠物包”段落后追加：

````markdown
### 截图式悬浮面板的宠物资源

截图式面板需要一个完整透明角色资源包。应用不会把角色硬编码进程序，仍从下面路径读取：

```text
~/.codex/pets/<pet-id>/pet.json
~/.codex/pets/<pet-id>/spritesheet.png
```

如果没有可用宠物包，应用会显示内置 fallback 图形；这只用于验证状态链路，不代表最终视觉效果。
````

- [ ] **Step 2: 补 FEATURE 说明**

在 `FEATURE.md` 的 UI 流章节追加：

```markdown
## 截图式任务面板

悬浮窗口由三层组成：

1. 上方任务卡片层：最多展示 3 个活动任务，完成态短暂保留。
2. 中部控制层：折叠按钮切换任务卡片显示。
3. 下方宠物层：渲染当前宠物包动画，右下角圆形按钮用于缩放。

任务卡片来自 `PetStatusPresentation.activityCards`，不是直接读取 Codex rollout。这样可以保持采集层和 UI 层解耦。
```

- [ ] **Step 3: 运行文档相关最小检查**

Run:

```bash
swift test
```

Expected:

```text
Test run ... passed
```

- [ ] **Step 4: Commit**

```bash
git add README.md FEATURE.md
git commit -m "docs: document screenshot style task panel overlay"
```

---

### Task 8: 最终验证

**Files:**
- Verify only.

- [ ] **Step 1: 跑完整测试**

Run:

```bash
swift test
```

Expected:

```text
Test run with ... tests ... passed
```

- [ ] **Step 2: 跑构建**

Run:

```bash
swift build
```

Expected:

```text
Build complete!
```

- [ ] **Step 3: 构建 app 包**

Run:

```bash
./scripts/build-app.sh
```

Expected:

```text
.build/OpenCodingDesktopPet.app
```

- [ ] **Step 4: 手动打开检查**

Run:

```bash
open .build/OpenCodingDesktopPet.app
```

Expected:

```text
显示截图式悬浮面板；没有可用宠物包时显示 fallback；有宠物包时显示宠物动画。
```

- [ ] **Step 5: 记录已知差距**

如果没有安装真实宠物包，在最终说明中明确写：

```text
当前程序视觉结构已接近截图，但角色资源仍依赖 ~/.codex/pets/<pet-id> 的真实宠物包；本机无宠物包时会显示 fallback。
```

- [ ] **Step 6: 对照当前简陋界面逐项确认**

检查当前界面中这三个旧问题是否已经消失：

```text
1. 不再把单个深色 StatusBubbleView 作为主 UI。
2. 不再把红色 placeholder 椭圆误当成宠物成品。
3. 不再显示 failed:/Us 这类不可读机器截断文案作为主标题。
```

Expected:

```text
主 UI 是白色任务卡片栈；状态图标在卡片右侧；fallback 只作为资源缺失时的临时宠物层。
```

- [ ] **Step 6: Commit**

```bash
git status --short
git log --oneline -5
```

Expected:

```text
工作区只剩用户已有的无关改动，或当前任务改动已全部提交。
```

---

## 执行顺序建议

1. 先做 Task 1-2，锁定数据结构。
2. 再做 Task 3-5，接入真实 overlay UI。
3. Task 6 单独做视觉微调，避免和状态逻辑混在一起。
4. Task 7-8 做文档和验收。

## 风险点

- 当前工作区已有大量未提交改动，执行前必须先确认哪些是用户改动，不能回滚。
- `OverlayWindowController.swift` 已经偏大，新增 UI 组件必须放进 `TaskPanelOverlayView.swift`，避免继续膨胀。
- AppKit 点击命中区容易和拖拽冲突；折叠按钮和缩放按钮必须优先于窗口拖拽判断。
- 真实截图角色需要外部资源包；代码只能提供加载和布局承载能力。

---

## 2026-06-19 执行记录

### 已完成

- 已把主展示从单个深色状态气泡推进到截图式白色任务卡片栈：
  - 卡片包含标题、摘要、来源/状态/时间元信息。
  - 运行中显示 loading indicator，完成态显示绿色勾，失败态显示红色描边状态点。
  - 长路径、长日志、多行文本会压缩成单行摘要并截断，避免再次出现 `failed:/Us` 这类不可读主标题。
- 已把默认面板几何调整到接近截图比例：
  - 默认窗口使用 `586x630`。
  - 卡片区域限制到可读宽度，避免窗口被历史保存的异常 frame 拉成超宽面板。
  - 支持折叠任务卡区域，保留宠物层和右下角缩放控件。
- 已保留并强化真实宠物资源加载：
  - 本轮真实运行 `.build/OpenCodingDesktopPet.app` 时已显示当前可用的真实角色素材，而不是红色椭圆 placeholder。
  - 没有宠物包时的内置 fallback 已从单个红/蓝椭圆改成多层简洁宠物轮廓，失败态不再把本体染成红色警报。
- 已补充测试覆盖：
  - 任务卡视觉状态、卡片模型、元信息、长文本压缩、异常 frame 迁移、本地化设置文案。
  - fallback placeholder 至少包含多层 shape，并确认失败态不使用红色本体。
- 已继续收敛默认真实 UI：
  - 默认运行时最多展示 2 张任务卡，降低调试面板感。
  - 宠物层在 top/bottom 布局中锚定到卡片栈右侧，而不是窗口中心；宽窗口下不再把角色漂到右侧大留白区域。
  - spritesheet fallback 会从图片尺寸推断 atlas 列数/行数，修复 `1536x1872`、8 列照片型素材被按 12 列切图的问题。
  - 对非 Codex 12 列专用素材，所有状态统一使用 idle 行；状态差异由卡片表达，避免照片型通用 spritesheet 的非 idle 行残片破坏角色主视觉。
- 已优化任务卡文案和信息层级：
  - shell 命令不再直接把 `cd '/Users/...' && ...` 暴露在卡片详情里。
  - running/failed/success 命令会转成“正在运行测试”“终端命令失败：测试未通过”“终端命令已完成”等用户可读短句。
  - 同一组任务里只有第一张 warning/critical 卡显示行动提示，避免多张失败卡重复出现“查看最近错误输出”。
  - terminal 卡片标题不再显示 `Terminal debugging` / `Terminal success`，改为“终端排错”“终端命令完成”等用户语义标题。
- 已修复旧布局偏好导致的窄卡片问题：
  - 如果旧偏好保存了 `.left` 位置但窗口仍是默认窄宽度，启动时迁移回 `.top` 截图式布局。
  - left 布局仍保留，但要求有足够宽度；布局测试锁定卡片宽度不低于可读宽度。
- 已增加任务时间衰减：
  - 超过 30 分钟的 terminal 活动不再进入默认主卡片，包括 failed、success、running 等非 idle 状态。
  - 如果只剩陈旧 terminal 活动，presentation 回到 idle/空态，不再让旧失败长期占据桌宠主视觉。
  - 当前 Codex 任务会优先于陈旧 terminal 历史显示。
- 已增加 Codex 长标题摘要：
  - Codex 来源的长会话标题、`看一下...`/`帮我...` 这类用户请求式标题会转成短动作标题，例如“正在验证界面”。
  - 短的明确任务标题继续保留，例如“继续完善桌宠界面”，避免过度泛化。
  - 摘要规则会优先识别界面/截图、测试/验证、计划/文档、实现/修复/完善等上下文。
- 已修复 Atlas 滑动播放问题：
  - 根因是 `CALayer.contentsRect` 默认带隐式动画，帧切换时裁剪区域会从上一格滑到下一格，导致界面上出现相邻角色切片残影。
  - `SpritesheetLayerAnimator` 现在禁用 `contentsRect` 隐式动画，并在每次切帧赋值时使用无动画 transaction。
  - 真实运行 `.build/OpenCodingDesktopPet.app` 后确认角色只显示单个当前帧，不再横向滑过 atlas。
- 已压缩 Codex 卡片详情文案：
  - Codex 卡片不再直接回显“新构建已经启动。现在用 Computer Use...”这类过程日志。
  - 当上下文是界面/截图/Computer Use 验证时，详情显示为“正在检查真实界面”。
  - 测试/构建/文档类上下文也会压成更稳定的短状态，terminal 命令详情仍保留原有语义化逻辑。
- 已补齐布局尺寸偏好和 idle ready 卡片：
  - `petContentWidth`、`taskPanelScale` 偏好会实际驱动宠物区域宽度、卡片宽度、卡片高度和圆形控件尺寸。
  - left 布局强制保持可读卡片宽度，避免紧凑 scale 把并列卡片压窄。
  - 没有活动卡时，默认 fallback 从“空闲/灰色空心圆”改为“AI提示-功能 / 就绪 / 绿色完成勾”。
- 已修复 Codex 状态误报失败：
  - 旧失败事件后出现新的 tool call 时，状态会恢复为 running，不再因为历史失败一直显示红色失败卡。
  - TDD 场景下“先失败、再修复、再运行测试”的当前状态会正确反映正在运行。
- 已优化设置页 Overview 信息层级：
  - Current Activity 卡片不再显示 `running`、`[normal] ... / running` 这类内部状态行。
  - Overview 只显示短标题和用户可读详情，例如“正在写 Shell 脚本 / 正在完善功能”。
  - 完整原始活动仍保留在 Recent Activity，作为诊断信息使用。
- 已补强设置页空闲态：
  - Current Activity 空闲时显示“空闲 / 没有正在运行的任务”，避免大卡片只有一个孤立标题。
  - Recent Activity 空闲时显示“暂无近期任务。开始使用 Codex 后，这里会显示最近活动。”，不再只有一个大空框和“空闲”。
  - 中英文文案都进入 `Localizer`，由 `SettingsWindowModel` 统一派生展示文本。
- 已补齐动画内容缩放：
  - `AnimationEngine.applyContentScale(_:)` 会把 spritesheet、视频和帧序列内容围绕视图中心等比放大，减少透明边距带来的视觉过小问题。
  - 缩放恢复到 1.0 时动画层会回到视图 bounds。
- 已修复 spritesheet atlas 横向滑动播放：
  - `SpritesheetLayerAnimator` 不再依赖“整张 atlas + 动态移动 `contentsRect`”作为主播放路径。
  - 载入 spritesheet 后会按状态帧预切成单帧 `CGImage`，播放时替换 `layer.contents`，保持 `contentsRect` 为完整单元矩形。
  - 保留 atlas/`contentsRect` 作为裁切失败时的兜底路径，但正常宠物包会走单帧定格替换，避免 AppKit/CALayer 对 `contentsRect` 插值造成横向滑动。
- 已修复 task panel 布局验证和旧偏好迁移：
  - `TaskPanelOverlayModelTests` 标记为 `.serialized`，避免 AppKit Auto Layout 几何测试并发读数互相污染。
  - top placement 改成卡片明确挂在宠物上方，视觉顺序更接近目标截图。
  - 旧的窄窗口 `.bottom` 保存态会自动迁移到 `.top`，并恢复默认 `petContentWidth` 与 `taskPanelScale`，避免继续显示缩略版布局。
  - 最小 task panel scale 的卡片指标收紧，支持更密集、产品化的 prompt card。
- 已优化 ready/完成态卡片：
  - idle fallback ready card 不再显示 `open-coding-pet · 完成 · 刚刚` 或右上角 `完成 · 刚刚`，只保留“AI提示-功能 / 就绪”和完成勾。
  - 完成勾的绘制从固定像素坐标改成按圆形区域比例绘制，避免小尺寸下白色勾压成绿点。
  - 默认状态指示器尺寸略增，完成态在目标截图尺寸下更容易识别。
- 已优化 running/normal 卡片右上角信息密度：
  - 正常运行态不再显示 `运行中 · 刚刚` / `Running · just now`，只保留 spinner 表达状态。
  - warning/critical 卡片仍保留 `等待/失败 + 时间` 的右上角辅助文案，避免需要处理的状态被弱化。
  - metadata 与 accessibility label 仍保留来源、状态和时间，诊断与辅助功能不受影响。
- 已优化浮动控件视觉权重：
  - collapse/resize 圆形按钮尺寸收紧，默认态背景、边框和阴影透明度降低，避免抢走任务卡和角色的视觉焦点。
  - hover/press 仍提高可见性，保留可发现性与操作反馈。
  - resize 图标从双角线改成轻量对角箭头，小尺寸下不再像方块。

### 本轮验证

```bash
swift test --filter AnimationEngineTests
swift test --filter TaskPanelOverlayModelTests
swift test --filter SpritesheetAnimatorTests
swift test --filter PetPackageLoaderTests
swift test --filter PetStatusPresentationTests
swift test --filter OverlayPreferencesTests
swift test --filter SettingsWindowModelTests
swift test --filter CodexRolloutParserTests
swift test --filter CodexStatusDiagnosticTests
swift test --filter LocalizerTests
swift test --filter AnimationEngineTests
swift test --filter OverlayPreferencesTests
swift test
./scripts/build-app.sh
pkill -x OpenCodingDesktopPet || true
.build/OpenCodingDesktopPet.app/Contents/MacOS/OpenCodingDesktopPet >/tmp/open-coding-pet-dev.log 2>&1 &
```

结果：

- `AnimationEngineTests` 通过，2 个测试。
- `TaskPanelOverlayModelTests` 通过，包含宽窗口下宠物贴近卡片栈的几何断言。
- `TaskPanelOverlayModelTests` 通过，包含只有主关注卡显示行动提示的断言。
- `SpritesheetAnimatorTests` 通过，包含非 Codex fallback 全部使用 idle 行、且 `contentsRect` 切帧不会隐式滑动的断言。
- `PetPackageLoaderTests` 通过，包含从 PNG 尺寸推断 fallback atlas 列数/行数的断言。
- `PetStatusPresentationTests` 通过，包含 shell 命令卡片语义化摘要的断言。
- `PetStatusPresentationTests` 通过，包含陈旧 terminal 结果不挤占当前 Codex 任务、只剩陈旧 terminal 时回到 idle 的断言。
- `PetStatusPresentationTests` 通过，包含 Codex 长会话标题转成“正在验证界面”、并保留短任务标题的断言。
- `PetStatusPresentationTests` 通过，包含 Codex 过程日志详情转成“正在检查真实界面”的断言。
- `OverlayPreferencesTests` 通过，包含窄窗口 `.left` 旧偏好迁移到 `.top` 的断言。
- `OverlayPreferencesTests` 通过，包含面板尺寸偏好默认值、缺失迁移和越界 clamp 的断言。
- `TaskPanelOverlayModelTests` 通过，包含 idle fallback ready card、布局尺寸驱动宠物宽度、紧凑 scale 压缩卡片/控件、left 布局保持可读宽度的断言。
- `CodexRolloutParserTests` 通过，包含失败后新 tool call 恢复 running 状态的断言。
- `SettingsWindowModelTests` 通过，包含 Overview 活动摘要隐藏 raw debug 状态行的断言。
- `SettingsWindowModelTests` 通过，包含 Overview 空闲态 detail 和 Recent Activity 空态文案的断言。
- `AnimationEngineTests` 通过，包含动画内容围绕中心缩放和恢复 bounds 的断言。
- `SpritesheetAnimatorTests` 通过，新增断言确认播放时 layer 内容是裁切后的单帧 `CGImage`，不是整张 atlas 配合移动 `contentsRect`。
- `OverlayPreferencesTests` 通过，包含窄窗口 `.bottom` 旧偏好迁移到 `.top`，并恢复默认宠物宽度和卡片 scale 的断言。
- `TaskPanelOverlayModelTests` 通过，包含 AppKit 布局测试串行执行、top 卡片在宠物上方、右下 resize handle 跟随宠物右下角、最小 scale 使用紧凑卡片指标的断言。
- `TaskPanelOverlayModelTests` 通过，包含 idle fallback ready card 不生成 metadata/status accessory 文案的断言。
- `TaskPanelOverlayModelTests` 通过，包含 normal running card 不生成 status accessory、critical card 仍保留 `失败 · 时间` accessory 的断言。
- `TaskPanelOverlayModelTests` 通过，包含默认浮动控件保持次要视觉尺寸的断言。
- `swift test` 通过，156 个测试。
- `./scripts/build-app.sh` 成功生成 `.build/OpenCodingDesktopPet.app`。
- 通过 Computer Use 检查运行中的 `.build/OpenCodingDesktopPet.app`，确认当前真实 UI 会把 50 分钟以上的旧 terminal 卡移出主卡片，默认显示当前 Codex 任务；角色主体可见，卡片不再显示长路径命令或旧英文内部标题。
- 通过 Computer Use 再次检查新构建 app，确认当前卡片标题已从原始请求“看一下要实现成这个模样...”改为“正在验证界面”。
- 通过 Computer Use 检查修复后的 `.build/OpenCodingDesktopPet.app`，确认角色左侧的 atlas 相邻帧残影消失，动画不再以横向滑动方式播放。
- 通过 Computer Use 检查新构建 app，确认卡片详情已从过程日志压缩为“正在检查真实界面”。
- 通过 Computer Use 检查新构建 app，确认主面板不再误报历史失败，当前卡片显示“正在验证改动 / 正在验证构建结果”。
- 通过 Computer Use 打开设置页，确认 Overview 的 Current Activity 已显示“正在写 Shell 脚本 / 正在完善功能”，不再显示 `running` 或 `[normal] ... / running`。
- 通过 Computer Use 打开新构建设置页，确认 Overview 顶部卡片继续显示短摘要，例如“正在写 Shell 脚本 / 正在验证界面”；空闲态 empty state 由模型测试覆盖。
- 通过 Computer Use 检查当前运行进程路径，确认已从 `/Applications/OpenCodingDesktopPet.app` 切换为 `/Users/tashima_meru/Develop/Open-Coding-Desktop-Pet/.build/OpenCodingDesktopPet.app`；重启后的 overlay 正常显示当前任务卡和宠物。
- 通过 Computer Use 检查新构建 app，确认旧的窄 `.bottom` 保存态已迁移为卡片在上、宠物在下的布局，并恢复默认宠物/卡片尺寸。
- 通过 Computer Use 检查新构建 app，确认 running 状态仍保持卡片在上、宠物在下；ready 卡右上角文案清理由模型测试覆盖，当前真实状态处于 running 因此未显示 complete 勾。
- 通过 Computer Use 检查新构建 app，确认 running 卡右上角只剩 spinner；collapse/resize 控件更轻，resize 图标可识别。

### 与目标截图仍有差距

- 目标截图更紧凑：当前已将旧保存态迁移为卡片在上、角色在下，但卡片宽度、控件位置和角色重心仍可继续微调。
- 当前真实角色素材可用，但仍是通用 spritesheet fallback；后续可以补专门的 `animations/<state>/animation.json`，让运行/等待/失败/完成有更精确的动作节奏和帧范围。

### 下一轮建议

1. 做状态动作校准：给当前宠物包补 `animations/<state>/animation.json`，不再完全依赖通用 spritesheet 行，重点让 idle/running/waiting/failed 的动作语义更贴近任务状态。
2. 做微布局 polish：检查折叠按钮和缩放按钮的命中区，并微调角色与卡片的垂直间距。
3. 做状态栏/菜单 polish：把菜单里的诊断、宠物包、导入入口文案和当前面板术语对齐，降低“开发工具”感。
4. 做设置页视觉 polish：调整 Overview 卡片比例、Recent Activity 展示密度和右侧滚动条默认位置，让设置页更像产品设置而不是内部 dashboard。
5. 做 Recent Activity polish：把完整活动日志改成折叠式诊断视图，默认只显示最近 1-2 条用户可读摘要，需要排障时再展开原始文本。
