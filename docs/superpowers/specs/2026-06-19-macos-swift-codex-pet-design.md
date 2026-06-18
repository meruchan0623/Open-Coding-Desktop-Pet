# macOS Swift Codex Pet 复刻设计

## 目标

创建一个 macOS 原生 Swift 应用，用来复刻并改进 Codex Desktop 的宠物功能。首版优先接入 Codex 本地状态源，读取 `~/.codex` 下的线程数据库和 rollout JSONL，把真实任务状态映射成持续的宠物动画。架构上保留插件式适配器，后续可接入 Claude Code、当前编辑语言、终端脚本和项目上下文。

首版项目路径为：

```text
/Users/tashima_meru/Develop/Open-Coding-Desktop-Pet
```

## 已确认范围

- 原生 macOS Swift/AppKit 实现，不依赖 Electron。
- 首版状态源只做 Codex。
- 状态适配器使用协议抽象，预留 Claude Code 和语言识别。
- 动画层不完全照搬 Codex 现有限制，需要支持更高帧率和持续状态动画。
- 动画资源支持三类：spritesheet、帧序列、视频循环。
- 视频循环需要支持淡出淡入或交叉溶解，避免循环硬切。
- 兼容 Codex 宠物包：`pet.json + spritesheet.webp/png`。

## Codex 现有实现观察

本机 `/Applications/Codex.app` 是 Electron 应用，宠物 UI 的渲染逻辑在 `app.asar` 的 webview bundle 里，原生窗口合成逻辑在 `Contents/Resources/native/avatar-overlay.node`。

已确认的 Codex 宠物契约：

- 内置和自定义宠物使用 spritesheet。
- 默认图集是 8 列 x 9 行。
- 单格尺寸为 `192x208`。
- CSS 使用 `background-size: 800% 900%`。
- 状态行：
  - `idle`: row 0，6 帧
  - `running-right`: row 1，8 帧
  - `running-left`: row 2，8 帧
  - `waving`: row 3，4 帧
  - `jumping`: row 4，5 帧
  - `failed`: row 5，8 帧
  - `waiting`: row 6，6 帧
  - `running`: row 7，6 帧
  - `review`: row 8，6 帧

Codex 当前 renderer 对非 idle 状态通常播放三轮后回到慢速 idle。新应用要修正这个体验：只要任务状态仍有效，就持续播放对应状态动画。

Codex 自定义宠物包位于 `~/.codex/pets/<pet-id>/`，最小结构：

```text
pet.json
spritesheet.webp 或 spritesheet.png
```

`pet.json` 至少包含：

```json
{
  "displayName": "Meru",
  "description": "A custom Codex companion pet.",
  "spritesheetPath": "spritesheet.png"
}
```

## 架构

应用分为六个模块：

```text
CodexPetApp
PetOverlayKit
AnimationKit
SessionAdapterKit
CodexAdapter
PetPackageKit
```

### CodexPetApp

负责应用生命周期、菜单栏、设置窗口、启动和关闭宠物。首版使用 SwiftPM executable target，运行后启动 `NSApplication` 并显示透明悬浮宠物窗口。

### PetOverlayKit

负责 macOS 窗口和交互：

- 透明 `NSPanel` 或 `NSWindow`
- always-on-top
- 拖拽移动
- 缩放
- 点击穿透开关
- 屏幕边界约束

该层只关心窗口行为，不关心 Codex 状态。

### AnimationKit

负责动画资源和播放：

- `AnimationManifest`
- `AnimationPlayer`
- `SpritesheetPlayer`
- `FrameSequencePlayer`
- `VideoLoopPlayer`
- `TransitionCoordinator`

首版优先实现 `SpritesheetPlayer` 和 `VideoLoopPlayer` 的核心能力。帧序列 manifest 解析先具备，播放器可与 spritesheet 共用定时渲染模型。

### SessionAdapterKit

定义外部状态源协议：

```swift
protocol SessionStateAdapter {
    var id: String { get }
    func start() async throws
    func stop() async
    var snapshots: AsyncStream<NormalizedSessionSnapshot> { get }
}
```

统一状态模型：

```swift
enum NormalizedPetState {
    case idle
    case running
    case waiting
    case failed
    case review
    case draggingLeft
    case draggingRight
}
```

二期预留上下文字段：

```swift
activeLanguage
activeTool
activeCommand
projectPath
sourceApp
```

### CodexAdapter

读取 Codex 状态源：

- `~/.codex/sqlite/state_5.sqlite`
- fallback: `~/.codex/state_5.sqlite`
- `threads` 表中的 `id / rollout_path / title / cwd / updated_at`
- `rollout_path` 指向的 JSONL 事件

首版使用 1 秒轮询。读取最近 active thread 和最近 rollout 事件，映射为 `NormalizedSessionSnapshot`。

### PetPackageKit

负责加载宠物包：

- 新格式宠物包
- Codex 兼容包
- 内置默认宠物 fallback

新格式建议：

```text
Pets/<pet-id>/
  pet.json
  animations/
    idle/animation.json
    running/animation.json
    waiting/animation.json
    failed/animation.json
    review/animation.json
    dragging-left/animation.json
    dragging-right/animation.json
```

每个状态的 `animation.json`：

```json
{
  "type": "video-loop",
  "file": "loop.mov",
  "fps": 30,
  "loopMode": "crossfade",
  "crossfadeDurationMs": 240,
  "scaleMode": "fit"
}
```

## 状态数据流

```text
Codex SQLite / JSONL
  -> CodexStatusAdapter
  -> NormalizedSessionSnapshot
  -> StateEngine
  -> AnimationEngine
  -> PetOverlay
```

`StateEngine` 使用优先级合并：

```text
draggingLeft / draggingRight
waiting
failed
review
running
idle
```

保持策略：

- `running`: 只要最近活动仍在活动窗口内，持续运行。
- `waiting`: 直到用户响应或状态源消失。
- `failed`: 保留一段可配置时间，首版默认 10 分钟。
- `review`: 保留到下一次活动或用户清除。
- `idle`: 没有有效活动时进入。

## Codex 状态映射

JSONL rollout 事件解析规则：

- `task_started`、近期 `response_item`、近期 `event_msg`: `running`
- `waitingOnApproval`、`waitingOnUserInput`、approval/request/user input 相关事件: `waiting`
- `failed`、`error`、`interrupted`、工具失败: `failed`
- `review`、`diff`、`plan`、`pull request`、`ready for review`: `review`
- `task_complete` 且无待处理状态: `idle`

首版实现应保守：无法确定时优先使用最近活动时间判断 `running`，不要误报 `failed`。

## 动画播放器

### Spritesheet

支持 Codex 兼容配置：

```text
columns: 8
rows: 9
cellWidth: 192
cellHeight: 208
```

并允许在 manifest 中覆盖行列、帧时长、状态行。

### Frame Sequence

支持：

- `frames/0001.png`
- `fps`
- `loop`
- `pingPong`
- `holdLastFrame`

### Video Loop

使用 AVFoundation 播放：

- `.mov`
- `.mp4`
- 系统可解码的其他格式

透明视频首版建议优先使用带 alpha 的 ProRes 4444 `.mov`。循环策略：

- 单播放器硬循环作为 fallback。
- 双播放器交叉淡入淡出作为推荐模式。
- A 播到尾部前启动 B。
- A opacity 从 1 到 0，B opacity 从 0 到 1。
- B 接管后 A seek 到开头待命。

状态切换策略：

- 高优先状态立即切换，不等待 idle 播完。
- 同状态持续播放，不强制回 idle。
- 不同动画类型之间通过容器 opacity 淡切。

## 设置

首版设置项：

- Codex Home 路径显示和手动覆盖。
- 宠物包路径选择。
- 宠物大小。
- always-on-top 开关。
- 点击穿透开关。
- 持续状态动画开关。
- 状态切换淡入淡出时长。
- 视频循环 crossfade 时长。

## 测试

需要覆盖：

- Codex JSONL 事件到 `NormalizedPetState` 的映射。
- 状态优先级和保持策略。
- Codex 兼容宠物包解析。
- 新格式宠物包解析。
- spritesheet frame 计算。
- fixture SQLite/JSONL 集成映射。

手动验证：

- `swift run OpenCodingDesktopPet` 能启动透明宠物窗口。
- 无 Codex 状态时显示 idle。
- fixture 或真实 Codex 活动出现后能切换 running/waiting/failed/review。
- 状态保持期间不会自动回 idle。
- 视频循环不会硬切。

## 非目标

首版不实现：

- Claude Code 状态源。
- 当前编辑语言和脚本识别。
- 完整 `.app` 打包和签名。
- 视频扣色透明处理。
- 多显示器复杂吸附策略。

这些作为第二阶段。
