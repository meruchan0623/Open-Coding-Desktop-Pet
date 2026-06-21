# Open Coding Desktop Pet 功能链路与实现路径

本文档面向继续开发和维护 Open Coding Desktop Pet 的工程视角，说明当前功能边界、数据流、状态流、UI 流和素材生产流。

## 1. 产品定位

Open Coding Desktop Pet 是一个 Coding Agent 状态桌宠。它以 macOS 原生 AppKit 应用形式运行，持续读取本机 Codex 和终端事件，把机器正在做的事情翻译成用户能一眼看懂的桌面反馈。

核心用户价值：

- 不切回 Codex，也能看到当前任务是否还在跑。
- 长命令和长输出被压缩成短状态，不干扰桌面。
- 等待用户输入、测试失败、高风险远程命令等状态会被突出显示。
- 设置窗口可以直接检查当前读取的数据源和 rollout，方便排障。
- 素材提示词和导入链路内置，用户可以自己生成新桌宠动画。

## 截图式任务面板

悬浮窗口由三层组成：

1. 上方任务卡片层：最多展示 3 个活动任务，完成态短暂保留。
2. 中部控制层：折叠按钮切换任务卡片显示。
3. 下方宠物层：渲染当前宠物包动画，右下角圆形按钮用于缩放。

任务卡片来自 `PetStatusPresentation.activityCards`，不是直接读取 Codex rollout。这样可以保持采集层和 UI 层解耦。

## 2. 总体架构

```text
App Entry
  Sources/OpenCodingDesktopPet/main.swift
    |
    v
AppController
  Sources/OpenCodingDesktopPetCore/App/AppController.swift
    |
    +-- CodexStatusAdapter
    |     +-- CodexPaths
    |     +-- CodexSQLiteReader
    |     +-- CodexRolloutParser
    |
    +-- ShellIntegrationAdapter
    |     +-- CommandClassifier
    |     +-- FailureMemory
    |
    +-- StateEngine
    |
    +-- PetStatusPresentation
    |
    +-- OverlayWindowController
    |     +-- AnimationEngine
    |     +-- SpritesheetAnimator / FrameSequenceAnimator / VideoLoopAnimator
    |
    +-- SettingsWindowController
    |
    +-- StatusMenuController
    |
    +-- WorkflowHintProvider
          +-- PetAssetRecipe
          +-- PetAssetPromptPack
```

## 3. 启动链路

入口文件：

```text
Sources/OpenCodingDesktopPet/main.swift
```

启动步骤：

1. 获取 `NSApplication.shared`。
2. 设置 activation policy 为 accessory，默认不显示 Dock 图标。
3. 调用 `finishLaunching()` 完成 AppKit 启动。
4. 创建并强引用 `AppController`。
5. 调用 `controller.start()`。
6. 注册 terminate observer，退出时调用 `controller.stop()`。
7. 如果启动参数包含 `--show-settings`，立即并延迟重试打开设置窗口。
8. 调用 `app.run()` 进入事件循环。

关键点：

- `AppController` 必须被强引用，否则桌宠、菜单栏和状态流会被释放。
- 设置窗口可通过 `--show-settings` 或环境变量 `OPEN_CODING_DESKTOP_PET_SHOW_SETTINGS=1` 打开。
- 设置窗口展示时会切换到 `.regular` activation policy，保证它可以成为普通窗口。

## 4. Codex 状态读取链路

入口：

```text
Sources/OpenCodingDesktopPetCore/Adapters/Codex/CodexStatusAdapter.swift
```

链路：

```text
CodexPaths
  -> CodexSQLiteReader.readRecentThreads()
  -> CodexRolloutParser.parse(fileURL:)
  -> CodexStatusAdapter.bestSnapshot()
  -> NormalizedSessionSnapshot + CodexStatusDiagnostic
```

### 4.1 数据库选择

实现：

```text
Sources/OpenCodingDesktopPetCore/Adapters/Codex/CodexPaths.swift
```

候选路径：

```text
~/.codex/state_5.sqlite
~/.codex/sqlite/state_5.sqlite
```

选择规则：

- 先读取 `CODEX_HOME`，否则使用 `~/.codex`。
- 两个数据库都存在时，选择修改时间最新的文件。
- 这样可以兼容 Codex 不同版本的 state DB 位置。

### 4.2 SQLite 读取

实现：

```text
Sources/OpenCodingDesktopPetCore/Adapters/Codex/CodexSQLiteReader.swift
```

读取 `threads` 表，字段包括：

- `id`
- `rollout_path`
- `title`
- `cwd`
- `updated_at`
- `preview`
- `model`
- `agent_role`
- `recency_at_ms`

关键设计：

- 使用 `sqlite3 -json` 输出并用 `JSONSerialization` 解析。
- 不使用 tab/newline 分隔解析，因为 Codex 的 title/preview 可能包含换行、附件路径和 Markdown。
- 兼容旧 schema：没有 `preview`、`model`、`agent_role`、`recency_at_ms` 时使用 fallback。

### 4.3 rollout 解析

实现：

```text
Sources/OpenCodingDesktopPetCore/Adapters/Codex/CodexRolloutParser.swift
```

解析目标：

- 识别 task started / task complete。
- 识别等待用户输入或审批。
- 识别错误、失败、中断。
- 识别 review 语义。
- 识别 function_call 中的工具名、命令和文件路径。
- 从 agent message 或 tool arguments 中提取活跃文件语言。

关键防误判规则：

- `task_complete` 只认结构化 event type，不认工具输出里的同名文本。
- `review/diff` 在已有活跃命令时不会覆盖 running 状态。
- 语义搜索只基于 event type 和结构化 message，不扫整行 JSON，避免 base64、测试日志、截图数据污染状态。

## 5. 终端事件链路

入口：

```text
Sources/OpenCodingDesktopPetCore/Adapters/Terminal/ShellIntegrationAdapter.swift
```

事件文件：

```text
~/.open-coding-pet/events.jsonl
```

安装 hook：

```bash
./scripts/install-shell-hook.sh
source ~/.zshrc
```

事件字段：

- `source`
- `sessionId`
- `cwd`
- `command`
- `phase`
- `startedAt`
- `endedAt`
- `exitCode`

处理流程：

```text
events.jsonl
  -> ShellIntegrationAdapter.readEvents()
  -> CommandClassifier.classify()
  -> FailureMemory
  -> NormalizedSessionSnapshot
```

安全处理：

- 命令展示前会脱敏 token/password/secret/api-key 等参数。
- 读取时只 tail 最近日志，避免大文件拖慢 UI。
- 重复失败会被记录，后续状态可升级为 debugging/blocked。

## 6. 命令分类链路

实现：

```text
Sources/OpenCodingDesktopPetCore/Interaction/CommandClassifier.swift
```

分类输出：

- `testing`
- `building`
- `installing`
- `linting`
- `review`
- `shipping`
- `remoteRisk`
- `debugging`
- `success`
- `running`

典型映射：

```text
swift test / pytest / vitest       -> testing
swift build / npm run build        -> building
npm install / pip install          -> installing
eslint / ruff / prettier           -> linting
git diff / git status              -> review
git push / deploy / release        -> shipping
ssh / scp / rsync / remote sudo    -> remoteRisk
```

这些分类会影响：

- 宠物动作。
- 状态气泡标题。
- 状态气泡小字。
- 严重程度颜色。
- 设置页当前活动。

## 7. 状态机链路

标准状态模型：

```text
Sources/OpenCodingDesktopPetCore/State/NormalizedState.swift
```

核心结构：

```swift
NormalizedSessionSnapshot
NormalizedPetState
```

状态优先级：

```text
dragging-left / dragging-right
waiting
failed
review
waving / jumping
running
idle
```

归并实现：

```text
Sources/OpenCodingDesktopPetCore/State/StateEngine.swift
```

职责：

- 将 Codex snapshot 和 terminal snapshot 合并。
- 处理短暂成功、失败、拖拽等表达性状态。
- 过期 running 自动回落 idle。
- waiting/failed 等重要状态优先展示。

## 8. 气泡展示链路

实现：

```text
Sources/OpenCodingDesktopPetCore/Presentation/PetStatusPresentation.swift
Sources/OpenCodingDesktopPetCore/Overlay/OverlayWindowController.swift
```

输入：

```text
[NormalizedSessionSnapshot] + resolvedState + language
```

输出：

- 主标题。
- 小字 detail。
- 严重程度。
- 建议动作。
- running/waiting/review loading 状态。
- 会话计数。

显示规则：

- 标题优先显示对话名称或用户可读状态。
- 小字优先显示命令语义或当前明文输出摘要。
- 长输出会被压缩成短语义，例如 `跑测试`、`构建中`、`写Swift`。
- loading spinner 显示在气泡右上角。
- 严重程度影响边框、背景和文本颜色。

## 9. 设置窗口链路

实现：

```text
Sources/OpenCodingDesktopPetCore/Settings/SettingsWindowController.swift
Sources/OpenCodingDesktopPetCore/Settings/OverlayPreferences.swift
Sources/OpenCodingDesktopPetCore/Settings/PreferencesStore.swift
Sources/OpenCodingDesktopPetCore/Settings/Localizer.swift
```

设置项：

- Language / 语言。
- Codex Home。
- 宠物选择。
- 置顶显示。
- 点击穿透。
- 锁定 192:208 比例。
- 显示状态气泡。
- 显示缩放手柄。
- 读取终端事件。
- 轮询间隔。

操作按钮：

- 重载 Codex 状态。
- 重载宠物包。
- 复制素材配置 JSON。
- 复制提示词模板。
- 复制完整提示词包。
- 打开素材提示词模板。

诊断内容：

- Codex Home。
- 当前宠物包。
- 当前窗口 frame。
- snapshot 数量。
- resolved state。
- presentation 结果。
- workflow hints。
- latest snapshot。
- latest diagnostic。
- database path。
- rollout path。

## 10. 菜单栏链路

实现：

```text
Sources/OpenCodingDesktopPetCore/App/StatusMenuController.swift
```

职责：

- 创建菜单栏图标。
- 切换桌宠可见性。
- 打开设置窗口。
- 复制 shell hook 命令。
- 复制素材配置 JSON。
- 复制提示词模板。
- 复制完整提示词包。
- 打开素材提示词模板。
- 退出应用。

菜单栏是无 Dock 模式下的主要入口，所以所有关键功能都要能从这里触达。

## 11. 桌宠包加载链路

实现：

```text
Sources/OpenCodingDesktopPetCore/Pets/PetRegistry.swift
Sources/OpenCodingDesktopPetCore/Pets/PetPackageLoader.swift
Sources/OpenCodingDesktopPetCore/Pets/SelectedPetStore.swift
```

查找顺序：

1. `OPEN_CODING_DESKTOP_PET_PACKAGE` 指定的包。
2. 设置中保存的 selected pet id。
3. `~/.codex/pets` 下可用宠物包。
4. 内置 placeholder 包。

支持格式：

Codex 兼容包：

```text
pet.json
spritesheet.png
```

新格式包：

```text
pet.json
animations/<state>/animation.json
```

动画类型：

- spritesheet。
- frame sequence。
- video loop。

## 12. 动画播放链路

实现：

```text
Sources/OpenCodingDesktopPetCore/Animation/AnimationEngine.swift
Sources/OpenCodingDesktopPetCore/Animation/SpritesheetAnimator.swift
Sources/OpenCodingDesktopPetCore/Animation/FrameSequenceAnimator.swift
Sources/OpenCodingDesktopPetCore/Animation/VideoLoopAnimator.swift
```

职责：

- 根据当前 `NormalizedPetState` 切换动画。
- 找不到目标状态时使用 fallback。
- 支持持续状态不强制回 idle。
- 支持 spritesheet atlas。
- 支持独立帧序列。
- 支持视频 loop 和 crossfade loop。

## 13. 素材生产链路

实现：

```text
Sources/OpenCodingDesktopPetCore/Assets/PetAssetRecipe.swift
Sources/OpenCodingDesktopPetCore/Assets/PetAssetPromptPack.swift
Sources/OpenCodingDesktopPetCore/Assets/FFmpegVideoImporter.swift
Sources/PetCtl/
skills/pet-asset-factory/templates/prompts.md
```

命令：

```bash
swift run petctl recipe --pet-id meru
swift run petctl prompts --pet-id meru --character "..." --style "..." --package /path/to/package
swift run petctl import-video --state running --input running.mp4 --package /path/to/package --key-color 00FF00 --fps 30
swift run petctl validate /path/to/package
```

生成策略：

- `recipe` 输出完整状态清单，适合自动化或外部工具读取。
- `prompts` 输出 Markdown 提示词包，适合 Luma、Kling、Runway、ComfyUI 等图文生视频模型。
- `import-video` 用 FFmpeg 处理绿幕视频并写入宠物包。
- `validate` 检查宠物包结构是否可加载。

内置状态动作包括：

- idle
- running
- editing
- testing
- building
- installing
- linting
- waiting
- failed
- debugging
- review
- shipping
- remote-risk
- success
- writing-swift
- writing-typescript
- writing-javascript
- writing-python
- writing-go
- writing-java
- writing-rust
- writing-markdown
- writing-json
- writing-yaml
- writing-shell

## 14. 重载链路

### 14.1 重载 Codex 状态

入口：

```text
AppController.reloadCodexState()
```

流程：

1. 取消现有 adapter task 和 diagnostic task。
2. stop 当前 `CodexStatusAdapter`。
3. 创建新的 `CodexStatusAdapter`。
4. 清空 snapshot 和 diagnostic。
5. 重启 adapter streams。
6. 将状态暂时回落 idle。
7. 更新气泡和设置窗口。

### 14.2 重载桌宠包

入口：

```text
AppController.reloadPetPackage()
```

流程：

1. 重新扫描 `PetRegistry`。
2. 按选中 pet id 或 fallback 选择包。
3. 重建 `AnimationEngine`。
4. 替换 overlay 中的 animation view。
5. 应用当前偏好。
6. 更新设置窗口和气泡。

## 15. 错误处理和降级

Codex 数据库缺失：

- 生成 `codex-unavailable` snapshot。
- 状态为 idle。
- diagnostic status 为 unavailable。

rollout 解析失败：

- 标记 diagnostic error。
- 但不会让 parse error 覆盖其他可正常解析的线程。

没有有效宠物包：

- 使用内置 placeholder。
- 设置窗口诊断显示 `built-in placeholder`。

终端事件读取失败：

- 写 stderr 日志。
- 不影响 Codex 状态流。

素材模板缺失：

- `WorkflowHintProvider` 使用内置 fallback template。
- 复制模板和提示词包仍保证非空。

## 16. 测试覆盖

测试目录：

```text
Tests/OpenCodingDesktopPetTests/
```

重点测试：

- `CodexSQLiteReaderTests`：schema 兼容、多行 title/preview、最新 DB 选择。
- `CodexRolloutParserTests`：结构化事件解析、防止工具输出误判、review 不覆盖 active command。
- `CodexStatusDiagnosticTests`：缺失 DB、parse error 优先级、最新线程优先。
- `CommandClassifierTests`：测试/构建/安装/发布/高风险命令分类和脱敏。
- `PetStatusPresentationTests`：横幅标题、小字、严重程度、loading。
- `WorkflowHintProviderTests`：提示词模板、命令、fallback 非空。
- `PetAssetPromptPackTests`：完整提示词包生成。
- `PetAssetRecipeTests`：素材状态清单。
- `PetRegistryTests` / `PetPackageLoaderTests`：宠物包查找和加载。
- `StatusMenuControllerTests`：菜单回调。
- `OverlayPreferencesTests`：设置持久化和迁移。

标准回归命令：

```bash
swift test
```

安装回归：

```bash
INSTALL_TO_APPLICATIONS=1 ./scripts/build-app.sh
open /Applications/OpenCodingDesktopPet.app
```

素材链路回归：

```bash
swift run petctl recipe --pet-id smoke
swift run petctl prompts \
  --pet-id smoke \
  --character "small coding desktop pet with expressive ears" \
  --style "clean pixel-art app companion" \
  --package /tmp/smoke-pet
```

## 17. 后续可扩展方向

高价值扩展：

- 增加真实通知中心提醒：等待输入、失败、高风险命令时发通知。
- 增加一键打开当前 Codex rollout、项目目录和最近命令日志。
- 增加宠物包管理器：导入、预览、验证、切换、删除。
- 增加状态录制回放，用于调试状态机和视觉 QA。
- 增加更多语言和框架识别：Ruby、PHP、Kotlin、C/C++、Docker、Terraform。
- 增加更细的 Codex 子代理状态：explorer/worker/reviewer 区分展示。
- 增加屏幕边缘吸附和多显示器策略。
- 增加对图片序列、透明 mov、webm、apng 的导入支持。

维护原则：

- 状态解析优先结构化字段，不扫整段原始 JSON。
- UI 展示要短，诊断区可以长，但必须可复制、可定位真实文件。
- 每个新状态都需要同时考虑：命令分类、状态机优先级、气泡文案、动画 fallback、测试。
- 素材生成链路必须保证按钮复制内容非空，即使仓库路径或模板文件缺失也要有 fallback。
