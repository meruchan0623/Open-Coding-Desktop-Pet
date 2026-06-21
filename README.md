# Open Coding Desktop Pet

Open Coding Desktop Pet 是一个 macOS 原生 Swift/AppKit 桌宠应用。它会读取本机 Codex 的会话状态、rollout 输出和可选终端命令事件，把 Coding Agent 当前在做什么转成桌面上的宠物动画、状态气泡和设置页诊断信息。

这个项目的目标不是做一个单纯的装饰物，而是做一个面向 Coding Agent 工作流的状态提示器：用户不用切回 Codex 窗口，也能看到当前任务是在运行、等待输入、执行测试、写代码、出错、复查、发布，还是需要人工确认。

## 快速开始

运行开发版：

```bash
swift run OpenCodingDesktopPet
```

构建并打开 `.app`：

```bash
./scripts/build-app.sh
open .build/OpenCodingDesktopPet.app
```

安装到 `/Applications`：

```bash
INSTALL_TO_APPLICATIONS=1 ./scripts/build-app.sh
open /Applications/OpenCodingDesktopPet.app
```

启动时直接打开设置窗口：

```bash
open /Applications/OpenCodingDesktopPet.app --args --show-settings
```

## 基本使用

应用启动后会显示一个透明悬浮桌宠窗口，并在菜单栏放置入口。常用操作在菜单栏和设置窗口中完成：

- 打开或隐藏桌宠。
- 打开设置窗口。
- 重载 Codex 状态。
- 重载桌宠包。
- 复制素材配置 JSON。
- 复制提示词模板。
- 复制完整提示词包。
- 打开素材提示词模板文件。

设置窗口默认中文，包含这些区域：

- 当前活动：用用户可读文本展示 Codex 当前状态。
- 通用设置：语言、Codex Home、宠物选择、置顶、点击穿透、比例锁定、状态气泡、缩放手柄、终端事件读取和轮询间隔。
- 素材与提示词：用于生成第三方图文生视频模型可用的绿幕循环素材提示词。
素材提示词工作台会为每个可填写字段显示标题和用途说明，点击「填入中文 Mock」可快速填充中文示例（角色描述、风格、背景键色、画布与构图、负面约束），同时保留当前 Atlas/Video 目标和当前宠物包路径设置。
- 快捷命令：显示 shell hook、素材 JSON、提示词包和视频导入命令。
- 提示词预览：直接展示模板内容，避免按钮复制为空。
- 诊断：显示当前读取的 Codex 数据库、rollout 路径、线程、命令、摘要和状态。

## Codex 状态来源

应用会自动从 `CODEX_HOME` 或默认 `~/.codex` 读取 Codex 本地状态：

```text
~/.codex/state_5.sqlite
~/.codex/sqlite/state_5.sqlite
```

如果两个数据库都存在，应用会选择修改时间更新的那个。读取到最近线程后，再解析线程对应的 rollout JSONL 文件，生成标准化状态。

当前支持的基础状态包括：

```text
idle
running
waiting
failed
review
```

在这些基础状态之上，应用还会根据命令、工具调用和文件语言识别更细的语义：

- 测试：`swift test`、`pytest`、`vitest`、`go test` 等。
- 构建：`swift build`、`npm run build`、`xcodebuild` 等。
- 安装：`npm install`、`pnpm install`、`pip install` 等。
- 检查：lint、format、typecheck。
- 发布：push、deploy、release。
- 高风险远程操作：ssh、scp、rsync、远程 sudo 等。
- 写代码语言：Swift、TypeScript、JavaScript、Python、Go、Java、Rust、Markdown、JSON、YAML、Shell。
- 重复失败：同一命令多次失败后会升级为 debugging/blocked 风险提示。

## 终端事件可选增强

除了 Codex rollout，应用还可以读取本地终端事件：

```text
~/.open-coding-pet/events.jsonl
```

安装 zsh hook：

```bash
./scripts/install-shell-hook.sh
source ~/.zshrc
```

hook 会记录命令、目录、开始/结束状态、退出码和耗时。展示前会自动脱敏常见的 `token`、`password`、`secret`、`api-key` 参数。

## 宠物包

应用优先读取 Codex 兼容宠物包：

```text
~/.codex/pets/<pet-id>/
  pet.json
  spritesheet.png
```

也支持新格式动画包：

```text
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

可以用环境变量指定单个宠物包：

```bash
OPEN_CODING_DESKTOP_PET_PACKAGE=/absolute/path/to/pet swift run OpenCodingDesktopPet
```

如果当前 `~/.codex/pets` 里没有可用包，应用会回退到内置 placeholder 包，保证桌宠和状态链路仍可运行。

### 截图式悬浮面板的宠物资源

截图式面板需要一个完整透明角色资源包。应用不会把角色硬编码进程序，仍从下面路径读取：

```text
~/.codex/pets/<pet-id>/pet.json
~/.codex/pets/<pet-id>/spritesheet.png
```

如果没有可用宠物包，应用会显示内置 fallback 图形；这只用于验证状态链路，不代表最终视觉效果。

## 生成绿幕素材

生成完整素材配置 JSON：

```bash
swift run petctl recipe --pet-id meru > asset-recipe.json
```

生成第三方图文生视频模型提示词包：

```bash
swift run petctl prompts \
  --pet-id meru \
  --character "a compact coding desktop pet companion with a tiny laptop" \
  --style "cute 3D chibi, clean silhouette, readable at small size" \
  --package /absolute/path/to/pet-package \
  > prompt-pack.md
```

导入绿幕循环视频：

```bash
swift run petctl import-video \
  --state running \
  --input /absolute/path/to/running.mp4 \
  --package /absolute/path/to/pet-package \
  --key-color 00FF00 \
  --fps 30
```

验证宠物包：

```bash
swift run petctl validate /absolute/path/to/pet-package
```

内置提示词模板位置：

```text
skills/pet-asset-factory/templates/prompts.md
```

## 简要实现路径

核心链路如下：

```text
Codex SQLite / rollout JSONL / terminal events
  -> SessionStateAdapter
  -> NormalizedSessionSnapshot
  -> StateEngine
  -> PetStatusPresentation
  -> OverlayWindowController + AnimationEngine + SettingsWindowController
```

主要代码入口：

- `Sources/OpenCodingDesktopPet/main.swift`：应用启动、控制器强引用、启动参数处理。
- `Sources/OpenCodingDesktopPetCore/App/AppController.swift`：主协调器，连接状态源、设置页、菜单栏、桌宠窗口。
- `Sources/OpenCodingDesktopPetCore/Adapters/Codex/`：Codex SQLite 和 rollout 读取解析。
- `Sources/OpenCodingDesktopPetCore/Adapters/Terminal/`：终端 JSONL 事件读取。
- `Sources/OpenCodingDesktopPetCore/State/StateEngine.swift`：把多个 session snapshot 归并成当前桌宠状态。
- `Sources/OpenCodingDesktopPetCore/Presentation/PetStatusPresentation.swift`：生成任务卡片、标题、小字、严重程度和 loading 状态。
- `Sources/OpenCodingDesktopPetCore/Overlay/`：透明桌宠窗口、截图式任务面板、缩放和拖拽。
- `Sources/OpenCodingDesktopPetCore/Settings/`：设置窗口、偏好保存、本地化文本。
- `Sources/OpenCodingDesktopPetCore/Assets/`：素材 recipe、提示词包、视频导入。
- `Sources/PetCtl/`：命令行工具 `petctl`。

更详细的功能链路见 `FEATURE.md`。

## 测试

```bash
swift test
```

当前测试覆盖：

- Codex SQLite schema 兼容和多行字段解析。
- rollout 状态解析。
- 命令分类和风险脱敏。
- 状态机优先级。
- 桌宠包 registry/loader。
- 设置偏好保存。
- 素材 recipe 和 prompt pack。
- 菜单栏回调。
- 任务面板展示语义。

## 常见问题

如果看不到当前 Codex 任务：

1. 确认 `~/.codex/state_5.sqlite` 或 `~/.codex/sqlite/state_5.sqlite` 存在。
2. 打开设置窗口，看诊断区的 `database` 和 `rollout` 是否指向当前线程。
3. 点击“重载 Codex 状态”。

如果提示词按钮复制为空：

1. 确认 app 是用最新 `scripts/build-app.sh` 构建。
2. 确认 bundle 内存在 `Contents/Resources/skills/pet-asset-factory/templates/prompts.md`。
3. 在设置窗口看“提示词预览”是否有内容。

如果桌宠包没有加载：

1. 确认 `~/.codex/pets/<pet-id>/pet.json` 存在。
2. 用 `swift run petctl validate /absolute/path/to/pet-package` 验证。
3. 点击“重载宠物包”。

如果 Swift 工具链报错：

```bash
xcode-select -p
xcodebuild -license check
swift --version
```
