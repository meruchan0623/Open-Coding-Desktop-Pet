# Codex Pet 贴近度改造文档

## 目标

让 `OpenCodingDesktopPet` 在功能实现、启动方式、窗口行为、状态响应和动画表现上尽可能接近 Codex Desktop Pet。

当前项目已经具备可运行的 Swift/AppKit MVP：能读取 Codex 本地 SQLite 与 rollout JSONL、显示透明悬浮窗口、加载 Codex 兼容宠物包，并支持 spritesheet、帧序列和视频循环。后续改造目标不是推翻现有实现，而是在保留“状态持续时持续播放动画”和“视频/帧序列扩展能力”的前提下，把默认体验尽量贴近 Codex Pet。

## 对齐原则

1. Codex 兼容路径优先：当用户使用 Codex 宠物包时，默认渲染、尺寸、状态行和动画节奏应尽量像 Codex。
2. 原生体验优先：窗口、菜单、启动、退出、设置、状态持久化应符合 macOS 原生应用习惯。
3. 状态真实性优先：状态切换必须来自可验证的 Codex 会话状态，不应只靠宽泛关键词猜测。
4. 保留明确改进：Codex 当前非 idle 动画容易回 idle；本项目应保留“任务状态仍有效时持续播放对应动画”的改进。
5. 新格式不破坏旧格式：新 manifest、视频、帧序列能力只能扩展体验，不能让 Codex `pet.json + spritesheet` 兼容性退化。

## 当前贴近度

### 已接近 Codex Pet

- AppKit accessory 应用入口已存在。
- 使用透明 `NSPanel` 承载宠物视图。
- 支持拖动和基础缩放。
- 支持 Codex 兼容宠物包：`~/.codex/pets/<pet-id>/pet.json + spritesheetPath`。
- 支持 Codex 默认 spritesheet 几何：8 列 x 9 行，单格 192 x 208。
- 已实现主要状态行：
  - `idle`: row 0
  - `running-right`: row 1
  - `running-left`: row 2
  - `failed`: row 5
  - `waiting`: row 6
  - `running`: row 7
  - `review`: row 8
- 读取 Codex 本地状态数据库和 rollout 文件，映射为 `idle / running / waiting / failed / review`。

### 还不够贴近 Codex Pet

- 还不是 `.app` bundle，默认启动方式仍是 `swift run OpenCodingDesktopPet`。
- 没有菜单栏状态项和设置窗口。
- 没有读取 Codex 当前选择的宠物配置，只是选择 `~/.codex/pets` 下第一个包或环境变量指定包。
- 没有内置 Codex 默认宠物资产 fallback，目前 fallback 是占位图形。
- 状态解析仍偏启发式，未与 Codex 内部真实 UI 状态完全一致。
- 未覆盖 Codex 的 `waving`、`jumping` 等表现型状态。
- 窗口位置、尺寸、点击穿透、屏幕边界约束、开机启动等运行行为尚未持久化。
- 未做真实 Codex live 验证：打开 Codex、执行任务、等待授权、失败、完成时宠物是否准确切换。
- 未做像素级或截图级视觉比对，不能证明 spritesheet 行列方向、尺寸和滤镜完全一致。

## 目标运行表现

### 启动

默认用户体验应是：

```text
双击 OpenCodingDesktopPet.app
  -> 菜单栏出现宠物图标
  -> 桌面出现透明悬浮宠物
  -> 自动读取 Codex Home
  -> 自动加载 Codex 当前宠物或第一个可用宠物
  -> 无 Codex 状态时进入 idle
```

需要实现：

- 生成 `.app` bundle。
- `Info.plist` 配置 `LSUIElement = true`，默认不显示 Dock 图标。
- 单实例运行，重复启动时聚焦或唤起已有实例。
- 启动失败不崩溃：Codex 不存在、数据库不存在、宠物包损坏时都进入 idle/placeholder，并在菜单中显示原因。
- 菜单栏状态项：
  - Show/Hide Pet
  - Select Pet
  - Open Settings
  - Reload Codex State
  - Quit

### 窗口

目标行为：

- 默认尺寸保持 Codex 宠物比例 `192:208`。
- 默认窗口在屏幕右下或上次位置。
- 拖动时窗口不激活主应用、不抢焦点。
- 拖动方向能触发 `draggingLeft / draggingRight`。
- 支持点击穿透开关。
- 支持屏幕边界约束，避免拖到完全不可见。
- 位置、尺寸、点击穿透、最后使用屏幕应持久化。

建议实现：

- 新增 `OverlayPreferences`，使用 `UserDefaults` 保存：
  - `windowFrame`
  - `isClickThrough`
  - `alwaysOnTop`
  - `selectedPetID`
  - `scale`
- 拖动中根据 `delta.x` 设置 `draggingLeft / draggingRight`，拖动结束后回到状态引擎当前状态。
- 缩放时保持 `192:208` 比例，除非用户在设置中关闭比例锁定。

### 状态源

目标行为：

```text
Codex SQLite threads
  -> 找到最近活跃会话
  -> 读取 rollout JSONL
  -> 解析最近事件
  -> 归一化状态
  -> 状态保持策略
  -> 动画切换
```

需要增强：

- 不要把数据库缺失直接显示为 failed；Codex 未运行或未配置时应为 idle/unavailable。
- 区分“工具执行中”“等待用户授权”“等待输入”“失败”“任务完成”。
- 记录每个 thread 的最近状态，不要只依赖单条最新记录。
- 为状态源加诊断输出：
  - 当前 Codex Home
  - 当前数据库路径
  - 当前 active thread id/title
  - 最近 rollout path
  - 最近匹配事件
  - 当前归一状态
- 状态优先级保持：

```text
draggingLeft / draggingRight
waiting
failed
review
running
idle
```

需要 live 验证的状态：

- Codex 空闲：显示 idle。
- Codex 正在执行 shell 命令：显示 running。
- Codex 等待 approval：显示 waiting。
- Codex 工具失败或任务失败：显示 failed。
- Codex 任务完成：回到 idle 或 review，取决于最后状态。

### 宠物选择和资源加载

目标行为：

- 优先读取用户明确选择的宠物。
- 其次读取 Codex 当前自定义宠物。
- 再其次读取 `~/.codex/pets` 下第一个可用宠物。
- 最后使用内置默认宠物。

需要实现：

- `PetRegistry`：
  - 扫描 `~/.codex/pets`
  - 读取每个 `pet.json`
  - 校验 spritesheet 文件存在
  - 为菜单/设置页提供列表
- `SelectedPetStore`：
  - 保存用户选择
  - 支持重载
- 内置 fallback：
  - 不再只用占位圆形
  - 至少提供一个项目内默认 spritesheet 或生成的默认资源

Codex 兼容包必须支持：

```json
{
  "displayName": "Meru",
  "description": "A custom Codex companion pet.",
  "spritesheetPath": "spritesheet.png"
}
```

新格式包可以继续支持：

```text
animations/
  idle/animation.json
  running/animation.json
  waiting/animation.json
  failed/animation.json
  review/animation.json
  dragging-left/animation.json
  dragging-right/animation.json
```

### 动画

Codex 兼容 spritesheet 默认配置：

```text
columns: 8
rows: 9
cellWidth: 192
cellHeight: 208
aspectRatio: 192 / 208
filter: nearest
```

状态行：

```text
idle          row 0, 6 frames
runningRight  row 1, 8 frames
runningLeft   row 2, 8 frames
waving        row 3, 4 frames
jumping       row 4, 5 frames
failed        row 5, 8 frames
waiting       row 6, 6 frames
running       row 7, 6 frames
review        row 8, 6 frames
```

需要补齐：

- `waving`：用于启动、点击、菜单触发或短暂提示。
- `jumping`：用于启动成功、状态切换、用户点击。
- 状态切换转场：
  - 高优先级状态立即切换。
  - 同状态持续循环。
  - 低优先级状态切换可等待当前帧结束，不需要等完整循环。
- spritesheet 行列方向需要截图验证。如果 `CALayer.contentsRect` 的 y 方向与 CSS background-position 不一致，必须修正。
- Codex 包默认走 spritesheet，视频和帧序列只在新 manifest 明确指定时启用。
- 视频 loop crossfade 保留为增强能力，但不改变 Codex 兼容包的默认表现。

### 设置界面

最小设置页应包含：

- Codex Home 路径。
- 当前状态源诊断。
- 宠物选择。
- 窗口大小。
- Always on Top。
- Click Through。
- Launch at Login。
- 动画类型说明。
- Reload Pet Package。

设置页可以先用 AppKit `NSWindowController`，不需要 SwiftUI。

## 开发阶段

### P0：运行方式贴近 Codex

目标：从“SwiftPM 可运行”变成“真实桌面应用”。

- 添加 `.app` bundle 生成脚本。
- 添加 `Info.plist` 和 app icon placeholder。
- 添加菜单栏状态项。
- 添加单实例运行保护。
- 添加窗口位置/尺寸持久化。
- 添加基础设置入口。

验收：

```bash
swift build
swift test
./scripts/build-app.sh
open .build/OpenCodingDesktopPet.app
```

手工确认：

- 双击 app 能启动。
- Dock 不出现主图标或符合 accessory 行为。
- 菜单栏可退出。
- 退出后再次启动能恢复窗口位置。

### P1：Codex 状态贴近

目标：真实 Codex 会话状态驱动动画，而不是只靠宽泛关键词。

- 增强 rollout 事件解析，按事件类型和 payload 层级解析。
- 数据库缺失、rollout 缺失、Codex 未运行时进入 idle/unavailable，不进入 failed。
- 添加状态诊断模型和菜单可见诊断。
- 增加 fixture SQLite/JSONL 集成测试。
- 做真实 Codex live 验证记录。

验收：

- Codex idle -> pet idle。
- Codex running -> pet running。
- Codex waiting approval -> pet waiting。
- Codex failed -> pet failed。
- Codex completed -> pet idle/review。
- 状态持续期间不会自动退回 idle，除非状态源确实完成或超时。

### P2：视觉和动画贴近

目标：Codex 兼容 spritesheet 的默认视觉尽量一致。

- 添加 `waving`、`jumping` 状态。
- 验证 `contentsRect` y 方向。
- 固定默认尺寸和比例。
- 加入截图测试或像素采样测试。
- 调整每个状态的帧时长到更接近 Codex。
- 禁止 Codex 兼容包默认走视频/帧序列逻辑。

验收：

- 同一 spritesheet 下，本项目与 Codex Pet 的 idle/running/waiting/failed/review 行一致。
- 缩放后像素风格保持 nearest，不模糊。
- 切换状态时无白屏、黑屏、错帧。

### P3：宠物选择贴近

目标：用户能像使用 Codex Pet 一样切换和管理宠物。

- 添加 `PetRegistry`。
- 添加宠物选择菜单。
- 添加损坏宠物包提示。
- 添加内置默认宠物资源。
- 支持 reload package。

验收：

- `~/.codex/pets` 下多个宠物均可选择。
- 选择后重启仍保持。
- 损坏包不会导致应用崩溃。

### P4：增强但不破坏贴近度

目标：保留本项目相比 Codex 的增强能力。

- 视频 loop crossfade。
- 帧序列动画。
- 更高 FPS。
- 后续 Claude Code 状态源。
- 语言/脚本识别。

验收：

- 新 manifest 能启用增强能力。
- Codex 兼容包默认行为不受影响。

## 验证清单

### 自动验证

每次改动后运行：

```bash
swift test
swift build
```

新增 P0 后运行：

```bash
./scripts/build-app.sh
```

### 手工验证

1. 启动 app，确认宠物窗口出现。
2. 拖动窗口，确认窗口不抢焦点。
3. 调整窗口大小，确认比例和画质正常。
4. 打开 Codex，保持空闲，确认 idle。
5. 在 Codex 执行命令，确认 running。
6. 触发 approval，确认 waiting。
7. 触发失败，确认 failed。
8. 完成任务，确认回 idle 或 review。
9. 退出并重启，确认位置、尺寸、宠物选择恢复。

### 视觉验证

需要保存以下截图作为对比样本：

```text
artifacts/parity/
  codex-idle.png
  open-pet-idle.png
  codex-running.png
  open-pet-running.png
  codex-waiting.png
  open-pet-waiting.png
  codex-failed.png
  open-pet-failed.png
  codex-review.png
  open-pet-review.png
```

通过标准：

- 状态行一致。
- 单格裁剪无偏移。
- 透明背景正确。
- 缩放不模糊。
- 无一帧黑屏或空白。

## 不应做的事

- 不要为了贴近 Codex 而移除“状态持续时持续动画”的改进。
- 不要让新 manifest 格式覆盖 Codex 兼容包的默认行为。
- 不要把 Codex 未运行误报为 failed。
- 不要在没有真实 Codex live 验证时声称已经完全复刻。
- 不要把设置和诊断隐藏到只能看日志；桌面宠物需要可见的用户控制入口。

## 完成定义

可以称为“功能和运行表现已尽可能贴近 Codex Pet”的最低标准：

- `.app` bundle 可双击启动。
- 菜单栏可控制显示、退出、设置。
- 默认窗口行为接近 Codex overlay：透明、悬浮、不抢焦点、可拖动、位置持久化。
- Codex 兼容宠物包渲染正确。
- 状态源能在真实 Codex 会话中驱动 `idle/running/waiting/failed/review`。
- Codex spritesheet 行列、裁剪、比例、nearest 缩放经截图验证。
- `swift test`、`swift build`、app smoke test 均通过。
- 至少一轮真实 Codex live 验证记录已经写入 `artifacts/parity/` 或开发报告。

## Parity Gate Status

自动 parity gate 于 2026-06-19 通过，证据记录在 `artifacts/parity/parity-report.md`：

- `swift test`：通过，38 个测试 / 10 个 suite。
- `swift build`：通过。
- `./scripts/build-app.sh`：通过，已生成 `.build/OpenCodingDesktopPet.app`。
- `./scripts/parity-smoke.sh`：通过，已生成或保留 `artifacts/parity/manual-checklist.md`。

真实 Codex live 截图验收尚未完成，因此当前状态是“自动门禁通过，视觉 parity 待人工截图确认”，还不能声称完整复刻已通过。
