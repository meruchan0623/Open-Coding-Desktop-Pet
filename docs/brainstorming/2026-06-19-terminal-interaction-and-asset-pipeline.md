# Open Coding Desktop Pet 互动与素材管线头脑风暴

日期：2026-06-19

## 摘要

当前项目已经具备桌宠框架的关键骨架：Codex 状态源、统一状态模型、动画播放层、宠物包加载、透明悬浮 overlay。下一阶段最有价值的方向不是单纯增加更多动画，而是把它升级成“编程活动的状态外显层”和“可持续生产角色素材的管线”。

我建议把后续能力拆成两条主线并行推进：

1. **互动性主线**：让桌宠理解终端、编译、测试、Git、包管理、远程连接、危险命令、等待用户输入等编程活动，并以持续动画、提示气泡、轻交互动作反馈出来。
2. **素材主线**：建立从角色设定、首尾帧、绿幕视频、抠像、循环检测、宠物包导入到预览验证的一条自动化链路，并提供一个 Codex skill 生成素材需求和外部模型调用/导入清单。

长期目标是让桌宠从“播放状态动画的小窗口”变成一个本地、可扩展、低侵入的编程 companion：它不抢控制权，不上传终端内容，但能读懂当前工作节奏并给予可见反馈。

## 当前项目基线

已存在能力：

- `SessionStateAdapter`：统一状态适配器接口。
- `CodexStatusAdapter`：读取 Codex SQLite 和 rollout JSONL。
- `StateEngine`：状态优先级和保持策略。
- `AnimationEngine`：在 spritesheet、frame sequence、video loop 和 placeholder 之间切换。
- `VideoLoopAnimator`：支持视频循环和 crossfade。
- `PetPackageLoader`：兼容 Codex `pet.json + spritesheet`，也支持 `animations/<state>/animation.json`。
- `OverlayWindowController`：透明悬浮窗口，支持拖动和缩放。

这些模块已经形成了不错的扩展点。后续不应把所有新功能塞进 `AppController`，而应该继续保持“状态采集 -> 归一化 -> 策略决策 -> 动画/交互渲染”的分层。

## 外部能力调研要点

以下信息来自官方或一手文档，适合作为素材管线设计依据：

- Luma Ray 当前公开页面强调 Multi-Keyframe，可以在一个 clip 中设置最多 16 个 keyframe，适合控制循环动画的开始、过程和结尾：[Luma Ray](https://lumalabs.ai/ray)。
- AWS Bedrock 的 Luma Ray 2 文档明确给出 `loop` 参数，并说明 image-to-video 可以提供 start frame、end frame 或两者；同时也列出常见延迟和输入限制：[AWS Bedrock Luma AI model parameters](https://docs.aws.amazon.com/bedrock/latest/userguide/model-parameters-luma.html)。
- FFmpeg 官方 filters 文档提供 `colorkey`，可把指定 RGB 颜色范围内的像素 alpha 设为 0，并支持 `similarity` 和 `blend` 参数；这适合绿幕素材的本地抠像：[FFmpeg filters documentation](https://ffmpeg.org/ffmpeg-filters.html)。
- Runway 有公开 API 文档和图像位置参数，但具体起止帧能力需要按模型版本逐项确认；因此在架构里应该把它作为可替换 provider，而不是写死某一个外部供应商：[Runway API Reference](https://docs.dev.runwayml.com/api/)。
- Kling Open Platform 有 image-to-video API 文档入口，但动态文档抓取不稳定；建议后续按实际 API schema 做 provider 适配，而不是依赖网页结构：[KlingAI Open Platform Image to Video](https://kling.ai/document-api/apiReference/model/imageToVideo)。

结论：素材链路应该设计成 **provider-agnostic**。我们只定义“需要首帧、末帧、绿幕背景、循环质量、输出格式”的内部契约，外部模型通过 adapter 接入。

## 推荐总路线

### 方案 A：只增强现有状态动画

在现有 Codex 状态基础上继续扩展更多状态，例如 `testing`、`building`、`installing`、`git`、`ssh`、`danger`。实现简单，风险低，但桌宠仍然主要是“状态显示器”，互动性有限。

适合短期修补，但不建议作为主路线。

### 方案 B：终端事件总线 + 可配置互动策略

新增一个本地 `InteractionEventBus`。Codex、Claude Code、shell hook、进程观察器、Git watcher、语言识别器都只负责发事件；`InteractionPolicyEngine` 负责把事件映射成桌宠状态、动画、提示和轻交互。

这是我推荐的核心路线。它保留当前项目架构，边界清晰，适合逐步接入不同来源。

### 方案 C：素材工厂 + 互动编排平台

在方案 B 基础上，加入 `Pet Asset Studio` 和 `pet-asset-factory` Codex skill。用户可以输入角色设定，模型生成首尾帧，外部视频模型生成绿幕循环，项目本地自动抠像、检测循环、打包成宠物包。

这是最有差异化的方向，但要分阶段做。建议先做离线 CLI 和 skill，再做 GUI。

推荐组合：**B 作为底座，C 作为可见增值能力，A 的状态扩展作为第一批落地样例。**

## 互动性功能建议

### 1. 终端语义状态

把终端命令和输出分成更细的语义状态，而不是只看 Codex 是否 running。

建议状态：

- `editing`：模型或用户正在修改文件。
- `runningCommand`：终端命令正在执行。
- `installing`：`npm install`、`pnpm install`、`pip install`、`go mod download`。
- `building`：`npm run build`、`swift build`、`go build`、`cargo build`、`xcodebuild`。
- `testing`：`pytest`、`vitest`、`swift test`、`go test`、`cargo test`。
- `linting`：`eslint`、`ruff`、`swiftlint`、`prettier --check`。
- `debugging`：连续失败后进入分析状态。
- `gitReviewing`：`git diff`、`git status`、PR review、commit 前检查。
- `shipping`：`git push`、release、deploy。
- `remoteRisk`：SSH、生产环境、数据库迁移、删除类命令。
- `blocked`：等待用户确认、权限、外部登录、网络失败。
- `success`：测试或构建通过后的短反馈。

实现路径：

```text
Terminal / Codex / Claude Code / shell hook
  -> RawActivityEvent
  -> CommandClassifier
  -> InteractionEvent
  -> InteractionPolicyEngine
  -> NormalizedPetState + PetAction
  -> AnimationEngine / Overlay UI
```

这里的重点是不要让 `NormalizedPetState` 无限膨胀。可以新增一个更高层的 `PetAction`：

```swift
struct PetAction {
    var visualState: NormalizedPetState
    var semanticActivity: SemanticActivity
    var intensity: ActivityIntensity
    var message: String?
    var duration: TimeInterval?
}
```

动画层仍然只关心可播放状态，交互层关心语义。

### 2. Shell Integration 适配器

最可靠的终端互动不是 OCR，也不是只读进程列表，而是 shell hook。可以提供一个可选安装脚本，把 zsh/bash/fish 的命令生命周期写入本地 Unix domain socket 或 JSONL。

事件示例：

```json
{
  "source": "shell",
  "sessionId": "terminal-8A21",
  "cwd": "/Users/tashima_meru/Develop/Open-Coding-Desktop-Pet",
  "command": "swift test",
  "phase": "started",
  "startedAt": "2026-06-19T02:20:00+08:00"
}
```

结束事件：

```json
{
  "source": "shell",
  "sessionId": "terminal-8A21",
  "command": "swift test",
  "phase": "finished",
  "exitCode": 0,
  "durationMs": 8120
}
```

优点：

- 不需要截屏。
- 不需要读取完整终端输出。
- 隐私边界明确：默认只采集命令首词、退出码、cwd、耗时，不采集 stdout。

风险：

- 用户需要安装 shell hook。
- 命令里可能包含 secret，需要默认 redaction。

建议默认策略：

- 只记录命令分类，不完整保存命令文本。
- 对含 `token`、`key`、`password`、`secret`、`Authorization` 的命令做本地脱敏。
- 提供 `~/.open-coding-pet/config.toml` 开关。

### 3. 被动进程观察器

对不愿安装 shell hook 的用户，提供被动观察模式：

- 通过 `Process` 调用 `ps` 或 Swift System APIs 观察当前用户进程。
- 识别 `node`、`python`、`swift`、`go`、`cargo`、`xcodebuild`、`ssh`、`docker` 等高层活动。
- 只给出粗粒度状态，例如 `building`、`testing`、`remoteRisk`。

优点是零配置；缺点是看不到退出码和具体命令上下文。它适合作为 fallback，而不是主方案。

### 4. 语言和项目上下文感知

用户之前明确提到 React TypeScript、Python、Go、Java 等语言。建议做一个轻量 `LanguageContextAdapter`，输入来自：

- shell hook 的 `cwd`
- Codex/Claude snapshot 的 `projectPath`
- 最近变更文件列表
- `package.json`、`pyproject.toml`、`go.mod`、`pom.xml`、`build.gradle`、`Package.swift`

输出：

```swift
struct ProjectContext {
    var primaryLanguage: CodingLanguage
    var framework: String?
    var packageManager: String?
    var testRunner: String?
    var buildTool: String?
}
```

互动表现：

- React/TypeScript 项目：测试、构建、类型检查分别有不同动作。
- Python 项目：虚拟环境、pytest、ruff、mypy 识别。
- Go 项目：`go test`、`go mod tidy`、编译期错误识别。
- Java 项目：Maven/Gradle 生命周期识别。
- Swift 项目：`swift build`、`swift test`、Xcode license/toolchain 错误识别。

这个功能对“桌宠懂我现在在干什么”很关键。

### 5. 失败诊断陪伴

不要让桌宠只在失败时播放失败动画。更好的体验是分阶段：

```text
first failure -> 轻微困惑/查看日志
same command fails twice -> debugging
same failure signature repeats -> blocked / needs attention
test passes after previous failure -> recovery celebration
```

需要新增一个 `FailureMemory`：

```swift
struct FailureMemory {
    var commandFingerprint: String
    var lastExitCode: Int32
    var repeatedCount: Int
    var lastSeenAt: Date
    var briefSignature: String?
}
```

如果只靠 exit code，隐私更好；如果用户允许读取最后 N 行 stderr，则可以做更精确的 signature。

### 6. 危险命令守门

这是非常适合桌宠的轻交互：当检测到潜在高风险命令时，宠物不阻止执行，但显示高优先级提示或动画。

触发例：

- `rm -rf`
- `git push --force`
- `kubectl delete`
- `terraform apply`
- `docker system prune`
- 生产 SSH host
- 数据库迁移命令

实现可以先做只读提醒，不劫持命令。以后如果用户安装主动 shell wrapper，可以支持二次确认。

### 7. 桌宠作为轻量命令面板

点击或右键桌宠可以打开上下文菜单：

- 重新加载宠物包
- 切换当前状态预览
- 打开当前项目
- 打开最近失败日志
- 对当前失败调用 Codex/Claude 解释
- 暂停状态读取 10 分钟
- 隐私模式

这会让桌宠不只是显示层，也成为工作流入口。但初期不要做复杂聊天 UI；只做少量明确动作。

### 8. 多会话聚合

Codex 和 Claude Code 经常会同时开多个 session。建议支持：

- 多 session 排序：waiting > failed > active command > running > idle。
- 桌宠气泡显示“2 个任务运行中，1 个等待确认”。
- 按住 Option 点击桌宠打开 session 列表。

当前 `StateEngine` 已有多个 snapshot 合并的基础，后续可以扩展。

## 素材生成与导入功能建议

### 1. Pet Asset Recipe

定义一个和外部模型无关的素材生成配方：

```json
{
  "petId": "meru-coder",
  "character": {
    "description": "small coding assistant character, chibi, expressive",
    "style": "pixel-inspired 3D toon",
    "avoid": ["text", "logos", "extra limbs", "busy background"]
  },
  "states": [
    {
      "name": "running",
      "motion": "typing quickly, looking focused",
      "duration": 5,
      "loop": true,
      "background": "pure green #00FF00",
      "firstFrameEqualsLastFrame": true
    }
  ],
  "output": {
    "format": "video-loop",
    "fps": 30,
    "alpha": true,
    "scaleMode": "fit"
  }
}
```

这个 recipe 是之后所有自动化的核心。无论外部用 Luma、Kling、Runway、ComfyUI、本地模型，输入都先转成这个内部契约。

### 2. 首尾帧相同的循环视频策略

生成可循环视频最稳定的策略：

1. 先生成一张 canonical pose PNG。
2. 把同一张 PNG 作为 start frame 和 end frame。
3. prompt 要求“中间有动作，最后回到完全相同站姿和构图”。
4. 背景要求纯绿 `#00FF00` 或纯蓝 `#0000FF`，不要阴影、反光、透明物。
5. 生成 5 秒或 9 秒视频。
6. 本地检测第一帧和最后一帧差异。
7. 如果差异过大，自动生成修正 prompt 或让 provider retry。

AWS Bedrock 的 Luma Ray 2 文档说明 image-to-video 可以同时提供 `frame0` 和 `frame1`，并支持 `loop` 参数。这正好适合这个策略。Luma Ray 的 Multi-Keyframe 方向也适合更复杂动作。

### 3. 绿幕抠像本地化

建议不要依赖外部平台导出透明视频。更稳定的是要求模型生成绿幕素材，然后本地处理 alpha。

基础 FFmpeg 命令方向：

```bash
ffmpeg -i input.mp4 \
  -vf "colorkey=0x00FF00:0.28:0.12,format=rgba" \
  frames/%04d.png
```

原因：

- `colorkey` 可以按 RGB key color 设 alpha。
- `similarity` 控制绿色范围。
- `blend` 控制边缘半透明。
- 输出 PNG sequence 最稳定，AVFoundation 和自定义播放器都容易处理。

导出格式建议分三档：

- `frames/*.png`：最稳，体积大，但透明和调试最好。
- `mov` ProRes 4444：适合 macOS 原生透明视频播放和分发，但编码体积较大。
- `mp4 + green source`：作为原始备份，不作为最终宠物包默认播放。

### 4. 自动质量检测

素材导入不应该只看文件存在，而应该跑质量验证：

- **Loop seam score**：第一帧和最后一帧像素差异，超过阈值则警告。
- **Alpha coverage**：角色面积是否合理，避免整帧透明或整帧不透明。
- **Green spill score**：角色边缘是否残留绿色。
- **Bounding box stability**：角色是否跳动过大。
- **Frame count/FPS**：是否符合 manifest。
- **Safe area**：角色是否越界。

输出一个 `asset-report.json`：

```json
{
  "state": "running",
  "loopSeamScore": 0.08,
  "alphaCoverage": 0.31,
  "greenSpillScore": 0.04,
  "frameCount": 150,
  "fps": 30,
  "warnings": []
}
```

导入 UI 可以直接展示这些指标。

### 5. Pet Asset Studio

这是桌宠项目后续最适合做成 GUI 的部分。建议先做 CLI，再做 macOS 窗口。

第一版 CLI：

```bash
petctl import-video \
  --state running \
  --input ~/Downloads/running-green.mp4 \
  --key-color 00FF00 \
  --fps 30 \
  --package ~/.codex/pets/meru-coder
```

CLI 做这些事：

1. 抽帧。
2. 抠像。
3. 裁剪透明边界并保留 padding。
4. 检测 loop seam。
5. 写 `animations/running/animation.json`。
6. 生成 `preview.gif` 或 `contact-sheet.png`。

GUI 版再加入：

- 拖入视频。
- 调整 key color、similarity、blend。
- 左侧状态列表，右侧预览。
- 一键写入当前宠物包。
- 一键切换桌宠状态预览。

### 6. `pet-asset-factory` Codex Skill

这是用户提到的“直接生成一个 skill”的方向。建议新 skill 不直接硬编码某个外部视频网站，而是做三个层次：

#### 层 1：素材创意生成

输入：

- 角色设定
- 状态列表
- 风格
- 是否需要绿幕
- 输出比例

输出：

- `asset-recipe.json`
- 每个状态的 image prompt
- 每个状态的视频 prompt
- negative prompt
- 首尾帧一致说明
- 导入命令

#### 层 2：Provider Adapter

如果用户配置了 API key，skill 可以调用 provider：

- `luma-ray`
- `bedrock-luma`
- `kling`
- `runway`
- `comfyui`

每个 provider adapter 都只接受 `PetAssetRecipe`，返回本地视频路径和 metadata。

#### 层 3：本地后处理

不管 provider 来自哪里，统一走：

```text
download video
  -> chroma key / alpha extraction
  -> frame normalization
  -> loop validation
  -> package writing
  -> preview generation
```

这样做的好处是：外部模型随时会变，但本地宠物包格式和质量标准不变。

## 建议新增模块

### Swift App 模块

```text
Sources/OpenCodingDesktopPetCore/
  Interaction/
    InteractionEvent.swift
    InteractionEventBus.swift
    InteractionPolicyEngine.swift
    CommandClassifier.swift
    FailureMemory.swift
  Adapters/
    Terminal/
      ShellIntegrationAdapter.swift
      ProcessObserverAdapter.swift
    ClaudeCode/
      ClaudeCodeStatusAdapter.swift
    Project/
      LanguageContextAdapter.swift
  Assets/
    PetAssetRecipe.swift
    AssetPackageWriter.swift
    AssetQualityReport.swift
```

### CLI 模块

```text
Sources/PetCtl/
  main.swift
  ImportVideoCommand.swift
  ValidatePackageCommand.swift
  GenerateRecipeCommand.swift
```

CLI 能力：

- `petctl validate ~/.codex/pets/<pet-id>`
- `petctl import-video --state running --input video.mp4`
- `petctl contact-sheet --state running`
- `petctl recipe --character prompt.md`

### Skill 模块

建议放在项目内：

```text
skills/pet-asset-factory/
  SKILL.md
  templates/
    asset-recipe.schema.json
    prompts.md
  scripts/
    make_recipe.py
    validate_recipe.py
```

如果以后要装入全局 Codex skills，再从项目内迁移。

## 数据流设计

### 互动事件流

```mermaid
flowchart LR
    A["Codex / Claude / Terminal / Process"] --> B["Adapter"]
    B --> C["InteractionEventBus"]
    C --> D["CommandClassifier"]
    D --> E["InteractionPolicyEngine"]
    E --> F["PetAction"]
    F --> G["StateEngine"]
    F --> H["Overlay Message"]
    G --> I["AnimationEngine"]
```

### 素材生成流

```mermaid
flowchart LR
    A["Character Brief"] --> B["pet-asset-factory skill"]
    B --> C["PetAssetRecipe"]
    C --> D["Image Prompt / First Frame"]
    C --> E["Video Provider Adapter"]
    E --> F["Green Screen Video"]
    F --> G["Chroma Key Processor"]
    G --> H["Loop Validator"]
    H --> I["Pet Package Writer"]
    I --> J["OpenCodingDesktopPet Preview"]
```

## 分阶段实施路径

### Phase 1：终端互动最小闭环

目标：桌宠能响应真实命令生命周期。

实现：

- 新增 `InteractionEvent` 和 `InteractionEventBus`。
- 新增 `CommandClassifier`，用 regex/规则识别 build/test/install/git/ssh。
- 新增 shell hook 写 JSONL 到 `~/.open-coding-pet/events.jsonl`。
- 新增 `TerminalStatusAdapter` 读取事件。
- `StateEngine` 接收 Codex snapshot + terminal snapshot。
- README 增加 shell hook 安装说明。

成功标准：

- 执行 `swift test` 时桌宠进入 testing/running。
- 命令通过时播放 success 短反馈。
- 命令失败时进入 failed/debugging。
- 无 shell hook 时仍能继续使用 Codex 状态源。

### Phase 2：语言和项目上下文

目标：桌宠知道当前项目类型。

实现：

- `LanguageContextAdapter` 扫描 cwd 标志文件。
- `ProjectContext` 注入 `NormalizedSessionSnapshot`。
- `CommandClassifier` 使用项目上下文增强判断。
- 设置文件允许用户覆盖语言/框架。

成功标准：

- React TypeScript 项目能识别 `pnpm test`、`tsc`、`eslint`。
- Python 项目能识别 `pytest`、`ruff`。
- Go 项目能识别 `go test`、`go build`。
- Swift 项目能识别 `swift test`、`swift build`。

### Phase 3：素材导入 CLI

目标：把用户生成的视频可靠导入宠物包。

实现：

- 新增 `petctl import-video`。
- FFmpeg 抠像。
- PNG sequence 输出。
- 生成 `animation.json`。
- loop seam 检测。
- `asset-report.json`。

成功标准：

- 输入绿幕 mp4，输出可被当前 app 播放的 `frame-sequence` 或 `video-loop`。
- 第一帧/最后一帧差异超阈值时给出警告。
- 透明边缘明显残留时给出 key 参数建议。

### Phase 4：`pet-asset-factory` Skill

目标：让 Codex 能自动生成素材需求、提示词、导入脚本。

实现：

- 项目内新增 skill。
- 输出 `asset-recipe.json`。
- 生成首帧/末帧提示词。
- 生成 provider 调用说明。
- 生成 `petctl import-video` 命令。

成功标准：

- 用户给一句角色设定，skill 产出完整素材生产包。
- 可以不接外部 API，只生成人工可复制的模型提示词。
- 如果配置 provider key，可以自动调用并进入导入流程。

### Phase 5：Pet Asset Studio GUI

目标：降低素材导入门槛。

实现：

- SwiftUI 设置窗口。
- 拖入视频预览。
- 滑块调整 key 参数。
- 实时 alpha 预览。
- 状态映射。
- 一键写入宠物包。

成功标准：

- 用户无需命令行即可完成一个状态动画导入。
- 导入后桌宠能即时 reload 预览。

## 风险与约束

### 隐私风险

终端内容可能包含 secret。默认策略必须保守：

- 不保存 stdout。
- 不保存完整命令，或只保存 redacted command。
- 高风险命令只本地判断，不上传。
- 所有外部视频生成必须由用户明确配置 provider。

### 外部模型不稳定

视频模型可能改 API、改定价、改可用地区。解决方式：

- provider adapter 隔离。
- recipe 作为稳定内部格式。
- skill 可以先输出手动提示词，不强制 API。

### 绿幕边缘质量

AI 生成的绿幕可能有溢色、阴影、反光。解决方式：

- prompt 明确“flat pure green background, no shadows, no reflections”。
- 本地提供 key 参数调节。
- 把 PNG sequence 作为主输出，便于逐帧修复。

### 互动过度

桌宠如果每个小事件都弹提示，会打扰用户。解决方式：

- 状态变化节流。
- 提示分级。
- 用户可配置 quiet mode。
- 只有 waiting、failed、danger 默认显示气泡。

## 优先级建议

第一优先级：

1. `InteractionEventBus`
2. shell hook JSONL adapter
3. `CommandClassifier`
4. build/test/install/git/ssh 状态映射

第二优先级：

1. `petctl import-video`
2. FFmpeg 抠像
3. loop seam 检测
4. 宠物包验证

第三优先级：

1. `pet-asset-factory` skill
2. provider adapter
3. Pet Asset Studio GUI

## 最小下一步设计

如果要立即进入下一阶段，我建议先做一个小而完整的垂直切片：

```text
shell hook captures command lifecycle
  -> TerminalStatusAdapter reads event
  -> CommandClassifier maps `swift test` to testing
  -> StateEngine keeps testing state while command is active
  -> AnimationEngine plays running/testing-compatible animation
  -> command exit 0 triggers short success state
```

这个切片能马上验证“桌宠真的和终端互动起来了”，同时不会被外部视频模型、GUI、素材复杂度拖慢。

素材方向的最小切片可以并行但晚一步：

```text
input green-screen mp4
  -> petctl import-video
  -> FFmpeg colorkey
  -> PNG sequence
  -> animation.json
  -> app reload preview
```

完成这两个切片后，这个项目就会从“Codex 状态复刻”进入“可扩展编程 companion + 可生产素材平台”的阶段。

