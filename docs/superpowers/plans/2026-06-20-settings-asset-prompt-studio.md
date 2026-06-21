# Settings Asset Prompt Studio Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use `superpowers:subagent-driven-development` or `superpowers:executing-plans` to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 清除托盘区图标里的所有素材提示词/生成入口，把提示词生成、字段引导、Atlas 图片串提示词、循环视频提示词、动画 manifest 选择和可视化都收敛到设置界面中，并保持现有 CLI、宠物包加载和播放链路兼容。

**Architecture:** 保持现有边界：`StatusMenuController` 只保留运行态、窗口、诊断和 shell hook 这类即时操作；`SettingsWindowController` 承接素材与提示词工作台；`PetAssetPromptPack`/新增纯模型负责提示词生成；`PetPackage`/`AnimationManifest` 继续作为动画状态机事实来源；`AssetPackageWriter` 只负责把用户显式保存的 manifest 写入宠物包。

**Tech Stack:** Swift 6.3, SwiftPM, AppKit + SwiftUI settings window, Swift Testing, macOS UserDefaults, JSON `animation.json`, existing `petctl` commands.

---

## 当前代码事实

- `Sources/OpenCodingDesktopPetCore/App/StatusMenuController.swift`
  - 托盘菜单现在直接创建了 5 个素材/提示词入口：
    - `copyAssetRecipeCommand`
    - `copyAssetRecipeJSON`
    - `copyPromptTemplate`
    - `copyPromptPack`
    - `openPromptTemplates`
  - 这些入口有公开 invoke 方法和 `@objc` selector，测试也会直接调用。
- `Sources/OpenCodingDesktopPetCore/App/AppController.swift`
  - `SettingsWindowController` 已经接收 `onCopyAssetRecipeJSON`、`onCopyPromptTemplate`、`onCopyPromptPack`、`onOpenPromptTemplates`、`onImportPetPackage`。
  - `StatusMenuController` 同时也接收同一组素材/提示词回调，导致托盘区和设置区职责重复。
  - `copyAssetRecipeCommand()` 只服务托盘入口；`copyAssetRecipeJSON()`、`copyPromptTemplate()`、`copyPromptPack()`、`openPromptTemplates()` 可以继续服务设置界面。
- `Sources/OpenCodingDesktopPetCore/Settings/SettingsWindowController.swift`
  - 已有页面：overview、appearance、codex、pets、diagnostics。
  - `PetsAndAssetsSettingsPage` 现在包含宠物选择、素材按钮组和一个原始 prompt markdown 预览。
  - `SettingsWindowIntents` 已经有素材按钮 intent，但没有 Atlas/Video 双提示词、字段表单、prompt language 或 animation manifest 编辑 intent。
- `Sources/OpenCodingDesktopPetCore/Settings/OverlayPreferences.swift`
  - 设置持久化集中在 `OverlayPreferences`，通过 `PreferencesStore` JSON 编码到 `UserDefaults`。
  - 解码已经使用 `decodeIfPresent` 做默认迁移，适合新增子结构保存提示词工作台字段。
- `Sources/OpenCodingDesktopPetCore/Assets/PetAssetPromptPack.swift`
  - 当前只有一个 `markdown()`，每个 state 同时输出 `First / last frame prompt`、`Video prompt` 和 `Import command`。
  - 没有把 Atlas 图片串提示词和循环视频提示词拆成两个给不同模型使用的输出。
- `Sources/OpenCodingDesktopPetCore/Presentation/WorkflowHintProvider.swift`
  - 负责生成素材配方 JSON、prompt pack markdown、prompt template 路径和 workflow summary。
  - 适合继续作为 AppController 到素材提示词模型之间的 presentation 边界。
- `Sources/OpenCodingDesktopPetCore/Pets/PetPackage.swift`
  - 已有 `AnimationKind.spritesheet`、`.frameSequence`、`.videoLoop`、`.placeholder`。
  - `AnimationManifest` 已有 `file`、`fps`、`loopMode`、`crossfadeDurationMs`、`scaleMode`、`columns`、`rows`、`cellWidth`、`cellHeight`、`state`。
- `Sources/OpenCodingDesktopPetCore/Pets/PetPackageLoader.swift`
  - 会读取 `animations/<state>/animation.json`。
  - 如果存在 Codex 兼容 `spritesheetPath`，会用 spritesheet fallback 填满缺失状态。
- `Sources/OpenCodingDesktopPetCore/Animation/AnimationEngine.swift`
  - 已经根据 manifest type 分发到 spritesheet、video loop、frame sequence、placeholder。
  - 本计划不需要重写播放器，只需要把已有 manifest 能力在设置里显式展示和保存。
- `Sources/OpenCodingDesktopPetCore/Assets/AssetPackageWriter.swift`
  - 当前只支持写入 frame sequence manifest。
  - 设置界面若要保存视频循环或 atlas/spritesheet 选择，需要增加通用 manifest 写入方法。
- `Tests/OpenCodingDesktopPetTests/StatusMenuControllerTests.swift`
  - 当前断言托盘菜单包含 `Copy Asset Recipe Command`、`Copy Asset Recipe JSON`、`Copy Prompt Template`、`Copy Prompt Pack`、`Open Prompt Templates`。
  - 实现时必须反向修改为断言这些入口不存在。

## 非目标

- 不改动画播放核心：`AnimationEngine`、`SpritesheetAnimator`、`VideoLoopAnimator` 只在暴露设置时被使用，不重写。
- 不删除 `petctl recipe`、`petctl prompts`、`petctl import-video`；CLI 仍可作为高级路径使用。
- 不把外部图片/视频模型调用集成进 App，本轮只生成可复制提示词和可保存本地 manifest。
- 不自动重写第三方宠物包的 `pet.json`；只有用户点击保存 state manifest 时才写 `animations/<state>/animation.json`。
- 不处理上一轮“完成气泡生命周期”需求；那是独立计划 `2026-06-19-task-bubble-lifecycle-and-dismissal.md`。

## 文件结构

- Modify: `Sources/OpenCodingDesktopPetCore/App/StatusMenuController.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/App/AppController.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/Settings/SettingsWindowController.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/Settings/Localizer.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/Settings/OverlayPreferences.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/Presentation/WorkflowHintProvider.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/Assets/PetAssetPromptPack.swift`
- Add: `Sources/OpenCodingDesktopPetCore/Assets/PetAssetPromptStudio.swift`
- Add: `Sources/OpenCodingDesktopPetCore/Assets/AnimationManifestSettings.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/Assets/AssetPackageWriter.swift`
- Modify: `Sources/PetCtl/PrintPromptsCommand.swift`
- Modify: `README.md`
- Modify: `FEATURE.md`
- Test: `Tests/OpenCodingDesktopPetTests/StatusMenuControllerTests.swift`
- Test: `Tests/OpenCodingDesktopPetTests/OverlayPreferencesTests.swift`
- Test: `Tests/OpenCodingDesktopPetTests/PetAssetPromptPackTests.swift`
- Test: `Tests/OpenCodingDesktopPetTests/WorkflowHintProviderTests.swift`
- Test: `Tests/OpenCodingDesktopPetTests/SettingsWindowModelTests.swift`
- Test: `Tests/OpenCodingDesktopPetTests/PetAssetRecipeTests.swift`
- Add: `Tests/OpenCodingDesktopPetTests/AnimationManifestSettingsTests.swift`

---

## Task 1: 从托盘区移除所有素材提示词入口

**Files:**
- Modify: `Sources/OpenCodingDesktopPetCore/App/StatusMenuController.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/App/AppController.swift`
- Modify: `Tests/OpenCodingDesktopPetTests/StatusMenuControllerTests.swift`
- Modify: `README.md`

- [ ] **Step 1: 先改测试，定义托盘区新契约**

`StatusMenuControllerTests.callbacks()` 删除这些计数器和 invoke 调用：

```swift
copyRecipeCalls
copyRecipeJSONCalls
copyPromptTemplateCalls
copyPromptPackCalls
openPromptCalls
invokeCopyAssetRecipeCommand()
invokeCopyAssetRecipeJSON()
invokeCopyPromptTemplate()
invokeCopyPromptPack()
invokeOpenPromptTemplates()
```

保留这些即时操作断言：

```swift
invokeToggle()
invokeToggleTaskPanel()
invokeOpenSettings()
invokeReload()
invokeResetPetSize()
invokeResetWindowLayout()
invokeRestoreHiddenStatusCards()
invokeCopyCurrentStatus()
invokeCopyDiagnostics()
invokeCopyShellHookCommand()
```

新增英文菜单反向断言：

```swift
#expect(!controller.installedMenuTitles().contains("Copy Asset Recipe Command"))
#expect(!controller.installedMenuTitles().contains("Copy Asset Recipe JSON"))
#expect(!controller.installedMenuTitles().contains("Copy Prompt Template"))
#expect(!controller.installedMenuTitles().contains("Copy Prompt Pack"))
#expect(!controller.installedMenuTitles().contains("Open Prompt Templates"))
```

- [ ] **Step 2: 收窄 `StatusMenuController` 构造器**

删除这些 stored properties、init 参数和默认空闭包：

```swift
onCopyAssetRecipeCommand
onCopyAssetRecipeJSON
onCopyPromptTemplate
onCopyPromptPack
onOpenPromptTemplates
```

删除对应公开 invoke 方法和 private selector：

```swift
invokeCopyAssetRecipeCommand()
invokeCopyAssetRecipeJSON()
invokeCopyPromptTemplate()
invokeCopyPromptPack()
invokeOpenPromptTemplates()

copyAssetRecipeCommand(_:)
copyAssetRecipeJSON(_:)
copyPromptTemplate(_:)
copyPromptPack(_:)
openPromptTemplates(_:)
```

- [ ] **Step 3: 删除托盘菜单中的素材提示词 item**

在 `installMenu(language:)` 中删除从 `copyRecipeItem` 到 `openPromptTemplatesItem` 的 5 个 `NSMenuItem`。菜单保留顺序应为：

1. 显示/隐藏桌宠
2. 显示/隐藏任务面板
3. 打开设置
4. 重载宠物
5. 重置尺寸/布局/恢复隐藏卡片
6. 复制当前状态
7. 复制诊断
8. 复制 shell hook
9. 退出

- [ ] **Step 4: 调整 `AppController` wiring**

在创建 `StatusMenuController` 的位置删除这些参数：

```swift
onCopyAssetRecipeCommand: { ... }
onCopyAssetRecipeJSON: { ... }
onCopyPromptTemplate: { ... }
onCopyPromptPack: { ... }
onOpenPromptTemplates: { ... }
```

保留 `SettingsWindowController` 初始化里的同名或后续拆分 intent，因为素材提示词入口会全部移到设置界面。

`copyAssetRecipeCommand()` 如果没有其他引用，直接删除。`copyAssetRecipeJSON()`、`copyPromptTemplate()`、`copyPromptPack()`、`openPromptTemplates()` 保留给设置界面使用。

- [ ] **Step 5: 更新文档**

在 `README.md` 的托盘菜单/常用动作描述里移除 prompt/template/recipe 相关条目；在设置界面章节补一句：素材配方、Atlas 提示词、视频提示词和模板入口在 Settings 的 Asset Prompt Studio 中。

**Verification:**

```bash
swift test --filter StatusMenuControllerTests
rg -n "Copy Prompt Pack|Copy Prompt Template|Copy Asset Recipe Command|Open Prompt Templates" Sources/OpenCodingDesktopPetCore/App Tests/OpenCodingDesktopPetTests/StatusMenuControllerTests.swift
```

第二条命令预期：`StatusMenuController.swift` 和 `StatusMenuControllerTests.swift` 不再出现这些菜单入口字符串；`Localizer.swift` 可以继续保留，因为设置界面仍会使用。

---

## Task 2: 拆分 Atlas 图片串提示词和循环视频提示词模型

**Files:**
- Modify: `Sources/OpenCodingDesktopPetCore/Assets/PetAssetPromptPack.swift`
- Add: `Sources/OpenCodingDesktopPetCore/Assets/PetAssetPromptStudio.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/Presentation/WorkflowHintProvider.swift`
- Modify: `Sources/PetCtl/PrintPromptsCommand.swift`
- Test: `Tests/OpenCodingDesktopPetTests/PetAssetPromptPackTests.swift`
- Test: `Tests/OpenCodingDesktopPetTests/WorkflowHintProviderTests.swift`

- [ ] **Step 1: 新增提示词类型和语言模型**

在 `PetAssetPromptStudio.swift` 增加纯模型：

```swift
public enum PetAssetPromptKind: String, Codable, CaseIterable, Sendable {
    case atlasImageSequence
    case loopingVideo
}

public enum PetAssetPromptLanguage: String, Codable, CaseIterable, Sendable {
    case zhHans
    case en
}

public struct PetAssetPromptDraft: Codable, Equatable, Sendable {
    public var selectedKind: PetAssetPromptKind
    public var language: PetAssetPromptLanguage
    public var characterDescription: String
    public var styleGuide: String
    public var backgroundColor: String
    public var outputCanvas: String
    public var negativePrompt: String
    public var packagePath: String
}
```

默认值使用现有 CLI 默认文案，减少行为漂移：

```swift
characterDescription = "a compact coding desktop pet companion with a tiny laptop"
styleGuide = "cute 3D chibi, clean silhouette, readable at small size"
backgroundColor = "00FF00"
outputCanvas = "square or portrait, centered full body"
negativePrompt = "no text, no logos, no shadows, no reflections, no extra limbs, no cropped body"
packagePath = "/absolute/path/to/pet-package"
```

`language` 默认使用 `.en`。理由：大多数图片/视频模型英文 prompt 稳定性更好；设置 UI 仍按 `OverlayPreferences.language` 显示中文。

- [ ] **Step 2: 让 `PetAssetPromptPack` 输出三种 markdown**

保留现有 initializer，新增可选参数：

```swift
public var language: PetAssetPromptLanguage
public var outputCanvas: String
public var negativePrompt: String
```

新增方法：

```swift
public func atlasMarkdown() -> String
public func videoMarkdown() -> String
public func markdown(kind: PetAssetPromptKind) -> String
```

保留 `markdown()`，作为兼容输出：

```swift
public func markdown() -> String {
    [combinedHeader(), atlasMarkdownBody(), videoMarkdownBody(), importNotes()].joined(separator: "\n\n") + "\n"
}
```

Atlas 输出只描述图片串/图集生成，不出现 video 模型导入指令。每个 state 包含：

```text
State
Motion
Atlas target: one clean frame sequence or sprite atlas for this state
Frame requirements: first frame equals final frame when loop is true
Frame count guidance: 8-16 clean frames unless the model supports more
Canvas
Background
Negative prompt
```

Video 输出只描述循环视频生成，不出现 spritesheet/atlas 指令。每个 state 包含：

```text
State
Motion
Duration
Frame rate target
Loop requirement
Canvas
Background
Negative prompt
```

- [ ] **Step 3: 增加 prompt builder，避免 UI 里拼字符串**

`PetAssetPromptStudio.swift` 增加：

```swift
public struct PetAssetPromptStudio {
    public var recipe: PetAssetRecipe
    public var draft: PetAssetPromptDraft

    public func pack() -> PetAssetPromptPack
    public func previewText() -> String
    public func copyText(for kind: PetAssetPromptKind) -> String
}
```

`previewText()` 使用 `draft.selectedKind` 返回单一路径预览，设置界面不直接调用 `PetAssetPromptPack.markdown()`。

- [ ] **Step 4: 扩展 `WorkflowHintProvider`**

新增方法：

```swift
public func promptPackMarkdown(
    petId: String,
    draft: PetAssetPromptDraft,
    kind: PetAssetPromptKind
) -> String
```

现有 `promptPackMarkdown(petId:)` 继续返回 combined pack，保证旧设置按钮和 `WorkflowHintProviderTests` 不破。

- [ ] **Step 5: 给 `petctl prompts` 加可选 kind，不破坏旧命令**

`PrintPromptsCommand` 新增参数：

```text
--kind all|atlas|video
--language en|zh-Hans
--canvas "<canvas guide>"
--negative "<negative prompt>"
```

默认 `--kind all`，输出仍等价当前 `pack.markdown()`。这不是设置界面必需项，但能保证文档、CLI 和设置模块使用同一个核心生成器。

- [ ] **Step 6: 写失败测试**

在 `PetAssetPromptPackTests.swift` 增加：

```swift
@Test("renders atlas prompt without video-only instructions")
func rendersAtlasPromptWithoutVideoInstructions() {
    let pack = samplePack()
    let markdown = pack.atlasMarkdown()

    #expect(markdown.contains("# Atlas Image Sequence Prompt Pack"))
    #expect(markdown.contains("Atlas target"))
    #expect(markdown.contains("Frame count guidance"))
    #expect(!markdown.contains("Video prompt"))
    #expect(!markdown.contains("swift run petctl import-video"))
}

@Test("renders video prompt without atlas-only instructions")
func rendersVideoPromptWithoutAtlasInstructions() {
    let pack = samplePack()
    let markdown = pack.videoMarkdown()

    #expect(markdown.contains("# Looping Video Prompt Pack"))
    #expect(markdown.contains("Create a seamless looping green-screen character animation"))
    #expect(markdown.contains("Duration: 5 seconds"))
    #expect(!markdown.contains("Atlas target"))
}

@Test("supports Chinese prompt labels")
func supportsChinesePromptLabels() {
    var pack = samplePack()
    pack.language = .zhHans

    #expect(pack.atlasMarkdown().contains("Atlas 图片串提示词包"))
    #expect(pack.videoMarkdown().contains("循环视频提示词包"))
}
```

在 `WorkflowHintProviderTests.swift` 增加：

```swift
#expect(hints.promptPackMarkdown(petId: "meru", draft: draft, kind: .atlasImageSequence).contains("Atlas"))
#expect(hints.promptPackMarkdown(petId: "meru", draft: draft, kind: .loopingVideo).contains("Looping Video"))
```

**Verification:**

```bash
swift test --filter PetAssetPromptPackTests
swift test --filter WorkflowHintProviderTests
swift run petctl prompts --pet-id meru --kind atlas | head -40
swift run petctl prompts --pet-id meru --kind video | head -40
```

---

## Task 3: 把提示词工作台字段持久化进设置

**Files:**
- Modify: `Sources/OpenCodingDesktopPetCore/Settings/OverlayPreferences.swift`
- Test: `Tests/OpenCodingDesktopPetTests/OverlayPreferencesTests.swift`

- [ ] **Step 1: 在 `OverlayPreferences` 增加子结构**

新增：

```swift
public struct AssetPromptPreferences: Codable, Equatable, Sendable {
    public var selectedKind: PetAssetPromptKind
    public var language: PetAssetPromptLanguage
    public var characterDescription: String
    public var styleGuide: String
    public var backgroundColor: String
    public var outputCanvas: String
    public var negativePrompt: String
    public var packagePath: String

    public static let `default` = AssetPromptPreferences(
        selectedKind: .atlasImageSequence,
        language: .en,
        characterDescription: "a compact coding desktop pet companion with a tiny laptop",
        styleGuide: "cute 3D chibi, clean silhouette, readable at small size",
        backgroundColor: "00FF00",
        outputCanvas: "square or portrait, centered full body",
        negativePrompt: "no text, no logos, no shadows, no reflections, no extra limbs, no cropped body",
        packagePath: "/absolute/path/to/pet-package"
    )
}
```

在 `OverlayPreferences` 加：

```swift
public var assetPromptPreferences: AssetPromptPreferences
```

`default` 和 `init(...)` 默认传 `.default`。

- [ ] **Step 2: 做 Codable 迁移**

`CodingKeys` 增加：

```swift
case assetPromptPreferences
```

`init(from:)` 中：

```swift
self.assetPromptPreferences = try container.decodeIfPresent(
    AssetPromptPreferences.self,
    forKey: .assetPromptPreferences
) ?? .default
```

不改变旧配置里窗口尺寸、语言、宠物选择等字段。

- [ ] **Step 3: 增加输入规范化**

在 `AssetPromptPreferences` 提供：

```swift
public var normalizedBackgroundColor: String
```

规则：

- 去掉开头 `#`
- 转大写
- 仅接受 6 位 hex
- 非法时返回 `00FF00`

不要在用户输入时强制覆盖原字段；生成 prompt 和 recipe 时使用 normalized 值。

- [ ] **Step 4: 写设置迁移测试**

在 `OverlayPreferencesTests.swift` 增加：

```swift
@Test("decodes asset prompt preferences with defaults from old payload")
func decodesAssetPromptPreferencesWithDefaultsFromOldPayload() throws {
    let json = """
    {
      "language": "zhHans",
      "showStatusBubble": true
    }
    """.data(using: .utf8)!

    let preferences = try JSONDecoder().decode(OverlayPreferences.self, from: json)

    #expect(preferences.assetPromptPreferences.selectedKind == .atlasImageSequence)
    #expect(preferences.assetPromptPreferences.language == .en)
    #expect(preferences.assetPromptPreferences.normalizedBackgroundColor == "00FF00")
}

@Test("normalizes asset prompt background color")
func normalizesAssetPromptBackgroundColor() {
    var preferences = AssetPromptPreferences.default
    preferences.backgroundColor = "#00ff00"
    #expect(preferences.normalizedBackgroundColor == "00FF00")
    preferences.backgroundColor = "bad"
    #expect(preferences.normalizedBackgroundColor == "00FF00")
}
```

**Verification:**

```bash
swift test --filter OverlayPreferencesTests
```

---

## Task 4: 在设置界面新增 Asset Prompt Studio 模块

**Files:**
- Modify: `Sources/OpenCodingDesktopPetCore/Settings/SettingsWindowController.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/Settings/Localizer.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/App/AppController.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/Presentation/WorkflowHintProvider.swift`
- Test: `Tests/OpenCodingDesktopPetTests/SettingsWindowModelTests.swift`

- [ ] **Step 1: 增加设置页枚举和本地化**

`SettingsPage` 增加：

```swift
case assetStudio
```

导航顺序建议：

1. overview
2. appearance
3. codex
4. pets
5. assetStudio
6. diagnostics

`Localizer.Key` 增加这些键：

```swift
assetPromptStudio
assetPromptStudioSubtitle
promptTarget
atlasImageSequence
loopingVideo
promptLanguage
characterDescription
styleGuide
backgroundColor
outputCanvas
negativePrompt
fieldGuides
copyAtlasPrompt
copyVideoPrompt
selectedPromptPreview
animationStateSettings
saveStateManifest
```

中文文案使用：

```text
素材提示词工作台
生成 Atlas 图片串或循环视频提示词，并管理每个动画状态的素材来源。
提示词用途
Atlas 图片串
循环视频
提示词语言
角色描述
风格引导
背景键色
画布与构图
负面约束
字段引导
复制 Atlas 提示词
复制视频提示词
当前提示词预览
动画状态设置
保存状态配置
```

- [ ] **Step 2: 扩展 `SettingsWindowModel`**

新增计算数据：

```swift
public var assetPromptDraft: PetAssetPromptDraft
public var selectedPromptPreviewText: String
public var atlasPromptPreviewText: String
public var videoPromptPreviewText: String
```

实现方式不要在 model initializer 外部拼字符串。新增 helper：

```swift
private static func promptStudio(
    preferences: OverlayPreferences,
    selectedPetID: String?,
    selectedPackage: PetPackage
) -> PetAssetPromptStudio
```

使用：

```swift
let recipe = PetAssetRecipe.codingAgentDefault(
    petId: selectedPetID ?? selectedPackage.id,
    backgroundColor: preferences.assetPromptPreferences.normalizedBackgroundColor
)
```

- [ ] **Step 3: 扩展 `SettingsWindowIntents`**

增加：

```swift
var copyAtlasPrompt: () -> Void
var copyVideoPrompt: () -> Void
var copySelectedPrompt: () -> Void
```

保留：

```swift
copyAssetRecipeJSON
openPromptTemplates
importPetPackage
```

`copyPromptTemplate` 和 `copyPromptPack` 可以保留在工作台里的“高级/模板”区域；如果 UI 不再提供“完整提示词包”，对应 intent 可从视图中移除，但不要先删核心方法。

- [ ] **Step 4: 在 `AppController` 增加 copy 方法**

新增：

```swift
private func copyAtlasPrompt() {
    copyToPasteboard(
        workflowHints.promptPackMarkdown(
            petId: preferences.selectedPetID ?? petPackage.id,
            draft: preferences.assetPromptPreferences.promptDraft,
            kind: .atlasImageSequence
        )
    )
}

private func copyVideoPrompt() {
    copyToPasteboard(
        workflowHints.promptPackMarkdown(
            petId: preferences.selectedPetID ?? petPackage.id,
            draft: preferences.assetPromptPreferences.promptDraft,
            kind: .loopingVideo
        )
    )
}
```

如果 `AssetPromptPreferences` 和 `PetAssetPromptDraft` 是不同类型，提供：

```swift
public var promptDraft: PetAssetPromptDraft
```

作为转换属性。

- [ ] **Step 5: 新建设置页视图**

在 `SettingsWindowController.swift` 内新增 `AssetPromptStudioSettingsPage`，先放同文件复用现有 private 组件，避免跨文件暴露一堆 SwiftUI helper。

页面结构：

1. `SettingsGroup(title: assetPromptStudio, symbolName: "wand.and.stars")`
   - `Picker` 选择 `.atlasImageSequence` / `.loopingVideo`
   - `Picker` 选择 prompt language
   - `TextField` character description
   - `TextField` style guide
   - `TextField` background color
   - `TextField` output canvas
   - `TextEditor` negative prompt
2. `SettingsGroup(title: fieldGuides, symbolName: "list.bullet.rectangle")`
   - 展示当前 recipe 的 state 列表：state name、motion、duration、loop、background。
   - 只读即可，作为填写引导。
3. `SettingsGroup(title: selectedPromptPreview, symbolName: "text.alignleft")`
   - `ReadableTextBlock(text: store.model.selectedPromptPreviewText, language: language)`
4. `SettingsGroup(title: assetTools, symbolName: "square.and.arrow.up")`
   - `copyAtlasPrompt`
   - `copyVideoPrompt`
   - `copyAssetRecipeJSON`
   - `openPromptTemplates`
   - `importPetPackage`

表单更新模式：

```swift
private func updateAssetPromptPreferences(_ mutate: (inout AssetPromptPreferences) -> Void) {
    var preferences = store.model.preferences
    mutate(&preferences.assetPromptPreferences)
    intents.updatePreferences(preferences)
}
```

- [ ] **Step 6: 收拢旧 `PetsAndAssetsSettingsPage`**

`PetsAndAssetsSettingsPage` 只保留：

- 宠物包选择
- 导入宠物包按钮
- 当前宠物健康状态

删除该页的 prompt preview 和提示词 copy 按钮，避免设置里重复出现两套入口。

- [ ] **Step 7: 写 model 测试**

在 `SettingsWindowModelTests.swift` 增加：

```swift
@Test("settings model builds separate atlas and video prompt previews")
func settingsModelBuildsSeparatePromptPreviews() {
    var preferences = OverlayPreferences.default
    preferences.selectedPetID = "meru"
    preferences.assetPromptPreferences.characterDescription = "Meru with a tiny laptop"
    preferences.assetPromptPreferences.styleGuide = "soft 3D"
    preferences.assetPromptPreferences.selectedKind = .atlasImageSequence

    let model = SettingsWindowModel(
        preferences: preferences,
        pets: [],
        currentPetPackage: PetPackage(id: "meru", displayName: "Meru", description: "", animations: [:]),
        activityText: "",
        workflowText: "",
        promptPreviewText: "",
        diagnosticText: "",
        reloadStatusText: ""
    )

    #expect(model.selectedPromptPreviewText.contains("Meru with a tiny laptop"))
    #expect(model.atlasPromptPreviewText.contains("Atlas"))
    #expect(model.videoPromptPreviewText.contains("Looping Video"))
}
```

如果当前 `SettingsWindowModel` initializer 没有 `currentPetPackage` 参数，先按现有 initializer 最小扩展，并同步所有测试调用点。

**Verification:**

```bash
swift test --filter SettingsWindowModelTests
swift test --filter WorkflowHintProviderTests
```

Manual verification:

1. 打开 Settings。
2. 左侧出现“素材提示词工作台”。
3. 托盘区不出现提示词/素材配方入口。
4. 设置页能切换 Atlas/Video，预览文字随字段变化。
5. 复制 Atlas 和复制视频得到不同 markdown。

---

## Task 5: 在设置界面显式化动画状态机和素材来源选择

**Files:**
- Add: `Sources/OpenCodingDesktopPetCore/Assets/AnimationManifestSettings.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/Assets/AssetPackageWriter.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/Settings/SettingsWindowController.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/App/AppController.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/Settings/Localizer.swift`
- Test: `Tests/OpenCodingDesktopPetTests/AnimationManifestSettingsTests.swift`
- Test: `Tests/OpenCodingDesktopPetTests/PetAssetRecipeTests.swift`
- Test: `Tests/OpenCodingDesktopPetTests/SettingsWindowModelTests.swift`

- [ ] **Step 1: 增加 manifest view model**

新增 `AnimationManifestSettings.swift`：

```swift
public struct AnimationManifestSettingsRow: Equatable, Identifiable, Sendable {
    public var id: String { state.rawValue }
    public var state: NormalizedPetState
    public var displayStateName: String
    public var type: AnimationKind
    public var file: String
    public var fps: Double
    public var loopMode: LoopMode
    public var crossfadeDurationMs: Int
    public var scaleMode: ScaleMode
    public var columns: Int
    public var rows: Int
    public var cellWidth: Int
    public var cellHeight: Int
    public var sourceDescription: String
    public var isFallback: Bool
}

public struct AnimationManifestSettingsBuilder {
    public func rows(for package: PetPackage) -> [AnimationManifestSettingsRow]
}
```

默认值：

- `type`: manifest type 或 `.spritesheet`
- `file`: manifest file 或 `package.codexSpritesheetURL?.lastPathComponent` 或空字符串
- `fps`: manifest fps 或 `30`
- `loopMode`: manifest loop mode 或 `.loop`
- `crossfadeDurationMs`: manifest crossfade 或 `240`
- `scaleMode`: manifest scale mode 或 `.fit`
- `columns`: manifest columns 或 `8`
- `rows`: manifest rows 或 `9`
- `cellWidth`: manifest cell width 或 `192`
- `cellHeight`: manifest cell height 或 `208`
- `isFallback`: package 没有 state-specific manifest 且来自 codex spritesheet fallback 时为 true

- [ ] **Step 2: 扩展 `SettingsWindowModel`**

新增：

```swift
public var animationManifestRows: [AnimationManifestSettingsRow]
```

`AppController.currentSettingsModel()` 把当前 `petPackage` 传入 model。`SettingsWindowModel` 内部用 `AnimationManifestSettingsBuilder` 生成 rows。

- [ ] **Step 3: 设置页展示所有状态**

在 `AssetPromptStudioSettingsPage` 下方增加 `Animation State Settings` 组。每行展示：

- 状态名
- 素材类型 badge：Spritesheet / Atlas frames / Video loop / Placeholder
- 文件路径
- fps
- loop mode
- scale mode
- atlas geometry
- fallback 标记

第一阶段先做只读展示，确认现有配置“从文件里藏着”变成设置里可见。

- [ ] **Step 4: 增加单 state 编辑区**

在只读列表下面增加一个 state picker 和编辑表单：

```swift
Picker("State", selection: selectedAnimationState)
Picker("Type", selection: row.type)
TextField("File", text: row.file)
Stepper/TextField("FPS", value: row.fps)
Picker("Loop Mode", selection: row.loopMode)
Picker("Scale Mode", selection: row.scaleMode)
TextField("Columns", value: row.columns)
TextField("Rows", value: row.rows)
TextField("Cell Width", value: row.cellWidth)
TextField("Cell Height", value: row.cellHeight)
Button("Save State Manifest")
```

字段启用规则：

- `.videoLoop`: file、loopMode、crossfadeDurationMs、scaleMode 启用；atlas geometry 禁用。
- `.spritesheet`: file、fps、columns、rows、cellWidth、cellHeight、scaleMode 启用；crossfade 禁用。
- `.frameSequence`: file、fps、loopMode、scaleMode 启用；atlas geometry 禁用。
- `.placeholder`: 只保存 type/state，不要求 file。

UI 不需要做文件浏览器；先允许输入相对路径，和现有 manifest schema 保持一致。

- [ ] **Step 5: 扩展 `AssetPackageWriter`**

保留现有 frame sequence 方法，新增通用方法：

```swift
public func writeAnimationManifest(
    packageURL: URL,
    state: NormalizedPetState,
    manifest: AnimationManifest
) throws
```

实现：

1. 创建 `animations/<state>/`。
2. 强制 `manifest.state = state`。
3. pretty printed + sorted keys 写 `animation.json`。

现有：

```swift
writeAnimationManifest(packageURL:state:frameDirectory:fps:)
```

改为调用通用方法，确保旧 `petctl import-video` 不变。

- [ ] **Step 6: 增加保存 intent**

`SettingsWindowIntents` 增加：

```swift
var saveAnimationManifest: (AnimationManifestSettingsRow) -> Void
```

`AppController` 实现：

```swift
private func saveAnimationManifest(_ row: AnimationManifestSettingsRow) {
    guard let packageURL = petPackage.rootURL else {
        reloadStatusText = "No writable pet package selected"
        refreshSettingsWindow()
        return
    }

    do {
        try AssetPackageWriter().writeAnimationManifest(
            packageURL: packageURL,
            state: row.state,
            manifest: row.animationManifest
        )
        reloadPetPackage()
        reloadStatusText = "Saved animation manifest for \(row.displayStateName)"
    } catch {
        reloadStatusText = "Failed to save animation manifest: \(error)"
    }
    refreshSettingsWindow()
}
```

如果当前 app 没有 `refreshSettingsWindow()`，使用现有更新 settings model 的方法，不新增独立状态系统。

- [ ] **Step 7: 写测试**

`AnimationManifestSettingsTests.swift`：

```swift
@Test("builds rows for mixed animation manifests")
func buildsRowsForMixedAnimationManifests() {
    let package = PetPackage(
        id: "meru",
        displayName: "Meru",
        description: "",
        codexSpritesheetURL: URL(fileURLWithPath: "/tmp/spritesheet.png"),
        animations: [
            .idle: AnimationManifest(type: .spritesheet, file: "spritesheet.png", columns: 8, rows: 9, cellWidth: 192, cellHeight: 208),
            .running: AnimationManifest(type: .videoLoop, file: "animations/running/running.mp4", fps: 30, loopMode: .crossfade, crossfadeDurationMs: 240, scaleMode: .fit)
        ]
    )

    let rows = AnimationManifestSettingsBuilder().rows(for: package)

    #expect(rows.contains { $0.state == .idle && $0.type == .spritesheet })
    #expect(rows.contains { $0.state == .running && $0.type == .videoLoop && $0.loopMode == .crossfade })
}
```

`PetAssetRecipeTests.swift` 或新 writer test：

```swift
@Test("writes generic video loop animation manifest")
func writesGenericVideoLoopAnimationManifest() throws {
    let root = temporaryDirectory()
    let manifest = AnimationManifest(
        type: .videoLoop,
        file: "animations/running/running.mp4",
        fps: 30,
        loopMode: .crossfade,
        crossfadeDurationMs: 240,
        scaleMode: .fit
    )

    try AssetPackageWriter().writeAnimationManifest(packageURL: root, state: .running, manifest: manifest)

    let data = try Data(contentsOf: root.appendingPathComponent("animations/running/animation.json"))
    let decoded = try JSONDecoder().decode(AnimationManifest.self, from: data)
    #expect(decoded.type == .videoLoop)
    #expect(decoded.state == .running)
    #expect(decoded.loopMode == .crossfade)
}
```

**Verification:**

```bash
swift test --filter AnimationManifestSettingsTests
swift test --filter PetAssetRecipeTests
swift test --filter SettingsWindowModelTests
```

Manual verification:

1. 导入一个有 `spritesheet.png` 的 Codex 兼容包。
2. 设置页显示每个 state 走 spritesheet fallback。
3. 给 `running` 保存 `video-loop` manifest。
4. 重载宠物后设置页显示 `running` 为 Video loop。
5. 宠物进入 running 状态时仍由现有 `VideoLoopAnimator` 播放。

---

## Task 6: 文档、端到端验证和回归检查

**Files:**
- Modify: `README.md`
- Modify: `FEATURE.md`
- Optional Modify: `docs/brainstorming/2026-06-19-terminal-interaction-and-asset-pipeline.md`

- [ ] **Step 1: 更新 README**

需要明确：

- 托盘区不再放素材提示词入口。
- Settings -> Asset Prompt Studio 提供：
  - prompt language
  - Atlas 图片串提示词
  - 循环视频提示词
  - 字段引导
  - 素材配方 JSON
  - prompt template
  - animation state manifest 可视化/保存
- `petctl prompts --kind atlas|video|all` 是高级命令行路径。

- [ ] **Step 2: 更新 FEATURE**

在素材能力章节写清楚：

- Atlas 图片串和循环视频是两个独立 prompt target。
- 当前不调用外部模型，只生成可复制 prompt。
- 保存动画设置会写 `animations/<state>/animation.json`。

- [ ] **Step 3: 全量测试**

运行：

```bash
swift test --filter StatusMenuControllerTests
swift test --filter OverlayPreferencesTests
swift test --filter PetAssetPromptPackTests
swift test --filter WorkflowHintProviderTests
swift test --filter SettingsWindowModelTests
swift test --filter AnimationManifestSettingsTests
swift test --filter PetAssetRecipeTests
swift test
```

- [ ] **Step 4: 构建 app**

运行：

```bash
./scripts/build-app.sh
```

如果需要覆盖安装真实 app：

```bash
INSTALL_TO_APPLICATIONS=1 ./scripts/build-app.sh
```

- [ ] **Step 5: 真实界面验收**

1. 启动 app。
2. 点击托盘图标，确认不再出现这些条目：
   - 复制素材配方命令
   - 复制素材配置 JSON
   - 复制提示词模板
   - 复制完整提示词包
   - 打开素材提示词模板
3. 打开 Settings。
4. `Pets` 页面只负责宠物选择和导入。
5. `Asset Prompt Studio` 页面显示提示词用途、语言、角色、风格、背景、画布、负面约束字段。
6. 切换 Atlas/Video，预览内容随之改变。
7. 复制 Atlas prompt，粘贴后确认没有 video-only import command。
8. 复制 Video prompt，粘贴后确认没有 atlas-only frame sequence 指令。
9. Animation State Settings 显示当前 selected pet 的每个 state 和素材类型。
10. 保存一个 `video-loop` state manifest，重载后仍显示该选择。

- [ ] **Step 6: 静态检查**

```bash
rg -n "Copy Asset Recipe Command|Copy Prompt Pack|Open Prompt Templates" Sources/OpenCodingDesktopPetCore/App Tests/OpenCodingDesktopPetTests/StatusMenuControllerTests.swift
rg -n "TODO|TBD|先这样|后面再|临时" Sources Tests README.md FEATURE.md
git diff --check
```

第一条预期无输出；第二条不能出现本次新增的未处理占位；第三条不能有空白错误。

---

## 实施顺序

1. 先做 Task 1，保证托盘区马上清爽，且不会牵动设置页大改。
2. 再做 Task 2 和 Task 3，用纯模型和偏好迁移打底。
3. 做 Task 4，把提示词工作台接到设置界面。
4. 做 Task 5，把 animation manifest 显式化，并只在用户点击保存时写文件。
5. 最后做 Task 6 文档和完整验证。

这个顺序的关键点是：先移除重复入口，再建立可测试的纯模型，最后接 UI。这样即使 UI 调整较多，提示词拆分和动画 manifest 的核心行为也能被单元测试稳定覆盖。
