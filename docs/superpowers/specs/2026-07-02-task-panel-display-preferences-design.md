# Codex 桌宠任务气泡显示参数化设计

日期：2026-07-02

## 背景

当前任务气泡已经能展示 Codex/Claude/终端状态、稳定排序、隐藏卡片、折叠面板和运行态指示，但视觉上仍偏厚重，卡片元素堆叠明显。用户希望它更接近 Codex 桌宠当前轻气泡感觉，同时保留更多模型输出、工具调用和命令文本行数。

本设计只重构桌宠悬浮层的任务气泡 UI 与显示参数，不改 Codex 状态读取、任务排序、宠物动画状态机、菜单栏主逻辑、资源导入或 prompt studio。

## 已确认决策

- 视觉方向选择“近似 Codex 轻气泡”：多张轻量圆角气泡纵向堆叠，减少厚卡片、重边框和常驻按钮。
- 设置组织选择“全部平铺”：所有状态气泡显示参数直接放在现有外观/状态气泡设置页，不做折叠高级区，也不做预设优先。
- 不实现截图里的“回复”按钮。等待回复和等待确认只作为状态文案与轻高亮边框呈现。
- 所有显示参数需要可调节，包括卡片尺寸、间距、圆角、字号、最多卡片数、标题行数、模型输出行数、工具调用/命令文本行数、metadata/status 行数和是否允许展开。
- 单张卡片允许临时展开查看更多文本；展开态不影响卡片排序和 30 秒重排规则。

## 假设与取舍

- 参数很多会让设置页变长，但用户明确选择平铺，因此实现以清晰标签、数值范围和即时生效为目标，不额外隐藏参数。
- 现有 `taskPanelScale` 与 `petContentWidth` 继续保留；新增显示参数用于更细的卡片控制。实现时避免让同一个视觉维度被两个控件反复覆盖。
- 现有 `TaskPanelOverlayView.swift` 职责较多。实现可以拆出卡片视图或样式 helper，但只为降低当前改动复杂度服务，不做无关架构重写。
- 旧偏好文件必须继续可读。新增字段缺失时走默认值，并在 decode 后 clamp 到合法范围。

## 新增偏好结构

新增 `TaskPanelDisplayPreferences`，作为 `OverlayPreferences` 的子结构：

```swift
public struct TaskPanelDisplayPreferences: Codable, Equatable, Sendable {
    public var cardWidth: Double
    public var cardCornerRadius: Double
    public var cardSpacing: Double
    public var contentInset: Double
    public var titleFontSize: Double
    public var detailFontSize: Double
    public var metadataFontSize: Double
    public var statusIndicatorSize: Double
    public var maxVisibleCards: Int
    public var titleLineLimit: Int
    public var modelOutputLineLimit: Int
    public var expandedModelOutputLineLimit: Int
    public var toolCallLineLimit: Int
    public var expandedToolCallLineLimit: Int
    public var metadataLineLimit: Int
    public var showMetadata: Bool
    public var highlightAttentionBorder: Bool
    public var allowCardExpansion: Bool
}
```

默认值与范围：

| 参数 | 默认值 | 范围 |
| --- | ---: | ---: |
| cardWidth | 340 | 260...620 |
| cardCornerRadius | 22 | 10...34 |
| cardSpacing | 6 | 2...18 |
| contentInset | 16 | 8...28 |
| titleFontSize | 15 | 10...22 |
| detailFontSize | 13 | 9...20 |
| metadataFontSize | 11 | 8...16 |
| statusIndicatorSize | 16 | 8...28 |
| maxVisibleCards | 4 | 1...8 |
| titleLineLimit | 2 | 1...4 |
| modelOutputLineLimit | 5 | 1...14 |
| expandedModelOutputLineLimit | 14 | 4...40 |
| toolCallLineLimit | 4 | 1...12 |
| expandedToolCallLineLimit | 12 | 4...40 |
| metadataLineLimit | 1 | 1...3 |
| showMetadata | true | 布尔 |
| highlightAttentionBorder | true | 布尔 |
| allowCardExpansion | true | 布尔 |

实现时提供统一 clamp API，命名为 `TaskPanelDisplayPreferences.clamped(_:)`，并让 `OverlayPreferences.init(from:)`、默认值、设置页绑定和运行时应用都走同一套约束。

## 模型与文本分类

`TaskPanelOverlayModel` 继续接收 `PetStatusPresentation`，但初始化时增加显示偏好输入：

- `maxCards` 默认来自 `displayPreferences.maxVisibleCards`。
- `TaskPanelCardModel` 增加正文展示分类 `bodyKind`：
  - `.modelOutput`：普通模型输出、rollout 文本、状态说明。
  - `.toolCall`：活跃工具、命令、测试、构建、终端命令文本。
  - `.prompt`：等待回复、等待确认。
  - `.summary`：overflow 或 ready fallback。
- 如果分类不明确，默认按 `.modelOutput` 处理。
- 文本 compact 仍保留防止无限字符串进入 UI，但行数限制主要交给视图层渲染，不再过早把模型输出压成一两行。

`TaskPanelCardModel` 增加展开所需状态输入，但展开状态不写入持久化偏好：

- `isExpandable`
- `isExpanded`
- `collapsedLineLimit`
- `expandedLineLimit`

展开状态由 `TaskPanelOverlayView` 以卡片 id 维护；卡片消失时自动清理对应展开状态。

## 悬浮层视觉与交互

轻气泡样式：

- 标准卡片使用高透明白底、轻边框、轻阴影和大圆角。
- quiet 卡片进一步降低高度和边框存在感。
- waiting/failed 卡片只在 `highlightAttentionBorder` 打开时显示轻高亮边框，不使用厚重背景色。
- 状态指示器保持在右上角，但尺寸、位置和 metadata 不再挤压正文主列。
- hover 时才显示隐藏按钮；不 hover 时只显示状态指示器。

展开交互：

- 当正文超过当前行数，且 `allowCardExpansion` 为 true，显示轻量“展开/收起”控件。
- 展开只影响当前卡片高度。
- 展开态不改 `TaskCardOrderCoordinator` 的排序输入，不触发重排。
- `showMetadata` 关闭时，metadata/status 辅助文案不渲染，但 accessibility label 仍保留必要状态信息。
- 不新增回复、确认、提交类操作。

## 设置页

在 `AppearanceSettingsPage` 的状态气泡区域直接平铺显示参数。控件类型：

- 尺寸、间距、字号、行数、展开行数、最多卡片数：使用现有设置页风格的 slider 或 stepper 数字控件，并显示当前数值。
- 布尔项：使用现有 `ToggleCard`。
- 文案走 `Localizer`，中英文都补齐。

设置项应即时写入 `OverlayPreferences` 并触发 `OverlayWindowController.apply(preferences:)`，让悬浮层实时刷新。

## 实现边界

需要改动：

- `Sources/OpenCodingDesktopPetCore/Settings/OverlayPreferences.swift`
  - 新增 `TaskPanelDisplayPreferences`、默认值、decode fallback、clamp 和 reset 行为。
- `Sources/OpenCodingDesktopPetCore/Overlay/TaskPanelOverlayModel.swift`
  - 接收显示偏好，应用最多卡片数和正文分类。
- `Sources/OpenCodingDesktopPetCore/Overlay/TaskPanelOverlayView.swift`
  - 使用显示偏好驱动布局、字号、行数、轻气泡样式和单卡展开。
  - 必要时拆出卡片 view 或样式 helper，避免文件继续膨胀。
- `Sources/OpenCodingDesktopPetCore/Overlay/OverlayWindowController.swift`
  - 把显示偏好传入 layout/model 更新链路。
- `Sources/OpenCodingDesktopPetCore/App/AppController.swift`
  - 创建 `TaskPanelOverlayModel` 时传入显示偏好。
- `Sources/OpenCodingDesktopPetCore/Settings/SettingsWindowController.swift`
  - 外观页平铺显示参数。
- `Sources/OpenCodingDesktopPetCore/Settings/Localizer.swift`
  - 补设置项和展开/收起文案。
- `Tests/OpenCodingDesktopPetTests/...`
  - 增加偏好、模型、视图布局和设置页绑定回归测试。

不改动：

- Codex/Claude 状态读取。
- 任务排序协调器规则。
- 宠物动画状态机。
- 菜单栏主逻辑。
- 资源导入、动画 manifest 编辑、prompt studio。

## 测试与验收

自动化测试：

- `swift test`
- 覆盖新增偏好 decode fallback、clamp、reset。
- 覆盖 `maxVisibleCards` 来自显示偏好。
- 覆盖模型输出与工具调用使用不同默认行数。
- 覆盖展开态只改变单卡高度，不改变卡片顺序。
- 覆盖隐藏 metadata 后 UI 不显示 metadata，但 accessibility label 保留状态信息。
- 覆盖设置页修改显示参数会写回 `OverlayPreferences`。

构建与人工验证：

- `./scripts/build-app.sh`
- 运行 app 后检查悬浮层：
  - 默认视觉接近 Codex 轻气泡。
  - 不出现“回复”按钮。
  - 调整卡片宽度、字号、行数、最多卡片数后即时生效。
  - 长模型输出和工具调用文本可展开查看更多。
  - hover 隐藏按钮不常驻污染视觉。
  - waiting/failed 轻高亮但不过度抢眼。

## 成功标准

- 截图中的厚重堆叠感明显下降，默认状态读起来像轻量桌宠气泡。
- 用户能在设置页直接调节所有已列出的显示参数。
- 模型输出和工具调用文本能展示更多行，并支持单卡展开。
- 原有状态读取、排序、隐藏、折叠、窗口缩放和构建测试不回退。
