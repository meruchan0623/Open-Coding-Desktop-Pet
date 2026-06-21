# Asset Prompt Field Guides and Chinese Mock Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use `superpowers:subagent-driven-development` or `superpowers:executing-plans` to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 给素材提示词工作台里的每个填写项增加可见标题和用途说明，并提供一组中文 Mock 预填充数据，让用户可以一键填入可直接预览和复制的中文示例提示词。

**Architecture:** 在现有 `PetAssetPromptDraft` 和 `AssetPromptStudioSettingsPage` 基础上做窄扩展：纯数据层提供中文 mock draft，设置 presentation 层提供字段标题/说明/示例值，SwiftUI 页面只渲染这些模型并更新 `OverlayPreferences.assetPromptPreferences`。不新增外部模型调用，不改动画播放、宠物包加载和托盘菜单行为。

**Tech Stack:** Swift 6.3, SwiftPM, SwiftUI settings page, Swift Testing, existing `OverlayPreferences`, `Localizer`, `PetAssetPromptStudio`, `PetAssetPromptPack`.

---

## 当前代码事实

- `Sources/OpenCodingDesktopPetCore/Assets/PetAssetPromptStudio.swift`
  - 已有 `PetAssetPromptKind`、`PetAssetPromptLanguage`、`PetAssetPromptDraft` 和 `PetAssetPromptStudio`。
  - `PetAssetPromptDraft` 当前默认值是英文：
    - `characterDescription`
    - `styleGuide`
    - `backgroundColor`
    - `outputCanvas`
    - `negativePrompt`
    - `packagePath`
  - 还没有中文 Mock draft，也没有字段枚举或字段说明。
- `Sources/OpenCodingDesktopPetCore/Settings/OverlayPreferences.swift`
  - `OverlayPreferences.AssetPromptPreferences` 已保存同一组 prompt 字段。
  - `promptDraft` computed property 已经能在 preferences 和 `PetAssetPromptDraft` 之间转换。
  - `normalizedBackgroundColor` 已处理 `#00ff00` 到 `00FF00` 的规范化。
- `Sources/OpenCodingDesktopPetCore/Settings/SettingsWindowController.swift`
  - `AssetPromptStudioSettingsPage` 已经存在。
  - 当前页面直接使用 `Picker`、`TextField`、`TextEditor`：
    - `promptTarget`
    - `promptLanguage`
    - `characterDescription`
    - `styleGuide`
    - `backgroundColor`
    - `outputCanvas`
    - `negativePrompt`
  - 其中 `TextField` 只有 placeholder，没有独立标题和说明。
  - `negativePrompt` 有一个小标题，但没有说明这个字段的用途。
  - `fieldGuides` 当前展示的是每个动画 state 的 motion/duration/background，不是 prompt 输入字段说明。
- `Sources/OpenCodingDesktopPetCore/Settings/Localizer.swift`
  - 已有 prompt 字段标题 key：
    - `.promptTarget`
    - `.promptLanguage`
    - `.characterDescription`
    - `.styleGuide`
    - `.backgroundColor`
    - `.outputCanvas`
    - `.negativePrompt`
  - 没有这些字段的说明 key，也没有“填入中文 Mock”的按钮文案。
- `Tests/OpenCodingDesktopPetTests/SettingsWindowModelTests.swift`
  - 只测试了 atlas/video prompt preview 能生成。
  - 没有测试 prompt 字段列表、字段说明、中文 mock。
- `Tests/OpenCodingDesktopPetTests/LocalizerTests.swift`
  - 只抽样检查部分 settings key，不覆盖新增 prompt 字段说明。

## 非目标

- 不重新设计整个设置窗口导航。
- 不改变 `PetAssetPromptPack` 输出格式，除非测试证明中文 Mock 生成的 preview 无法包含新字段值。
- 不删除现有英文默认值；中文 Mock 是可选预填充，不是全局默认迁移。
- 不新增“恢复默认英文示例”按钮；本轮只增加中文 Mock 预填充。
- 不把中文 Mock 写死到 prompt preview 文本之外；它必须走 `PetAssetPromptDraft` 和现有 preferences 更新链路。
- 不改 `AnimationManifestSettingsRow` 的保存逻辑；动画配置字段不是本轮的主要目标。

## 文件结构

- Modify: `Sources/OpenCodingDesktopPetCore/Assets/PetAssetPromptStudio.swift`
  - 增加 `PetAssetPromptDraft.zhHansMock`。
  - 增加只覆盖可编辑 prompt 字段的 helper。
- Add: `Sources/OpenCodingDesktopPetCore/Settings/AssetPromptFieldPresentation.swift`
  - 定义 prompt 工作台字段 id、字段 row、字段说明 builder。
- Modify: `Sources/OpenCodingDesktopPetCore/Settings/Localizer.swift`
  - 增加字段说明和中文 Mock 按钮文案。
- Modify: `Sources/OpenCodingDesktopPetCore/Settings/SettingsWindowController.swift`
  - 用带标题/说明的 field view 替换裸 `TextField`。
  - 增加“填入中文 Mock”按钮。
- Modify: `Sources/OpenCodingDesktopPetCore/Settings/OverlayPreferences.swift`
  - 增加把中文 Mock 应用到 `AssetPromptPreferences` 的方法。
- Test: `Tests/OpenCodingDesktopPetTests/PetAssetPromptStudioTests.swift`
  - 测试中文 Mock draft 和生成 prompt。
- Add: `Tests/OpenCodingDesktopPetTests/AssetPromptFieldPresentationTests.swift`
  - 测试每个字段都有标题、说明和当前值。
- Modify: `Tests/OpenCodingDesktopPetTests/SettingsWindowModelTests.swift`
  - 测试 model 暴露字段 rows。
- Modify: `Tests/OpenCodingDesktopPetTests/OverlayPreferencesTests.swift`
  - 测试应用中文 Mock 不覆盖 `selectedKind` 和 `packagePath`。
- Modify: `Tests/OpenCodingDesktopPetTests/LocalizerTests.swift`
  - 测试新增字段说明 key 中英文都有文案。
- Modify: `README.md`
  - 记录设置页的中文 Mock 预填充能力。

---

## Task 1: 给 prompt draft 增加中文 Mock 数据

**Files:**
- Modify: `Sources/OpenCodingDesktopPetCore/Assets/PetAssetPromptStudio.swift`
- Test: `Tests/OpenCodingDesktopPetTests/PetAssetPromptStudioTests.swift`

- [ ] **Step 1: 写中文 Mock draft 测试**

新增 `Tests/OpenCodingDesktopPetTests/PetAssetPromptStudioTests.swift`：

```swift
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("PetAssetPromptStudio")
struct PetAssetPromptStudioTests {
    @Test("Chinese mock draft is ready for prompt preview")
    func chineseMockDraftIsReadyForPromptPreview() {
        let draft = PetAssetPromptDraft.zhHansMock

        #expect(draft.language == .zhHans)
        #expect(draft.backgroundColor == "00FF00")
        #expect(draft.characterDescription.contains("桌面编程伙伴"))
        #expect(draft.styleGuide.contains("3D"))
        #expect(draft.outputCanvas.contains("角色完整居中"))
        #expect(draft.negativePrompt.contains("不要文字"))
        #expect(draft.packagePath == "/absolute/path/to/pet-package")
    }

    @Test("Chinese mock draft renders into atlas and video previews")
    func chineseMockDraftRendersIntoPreviews() {
        let studio = PetAssetPromptStudio(
            recipe: .codingAgentDefault(petId: "meru", backgroundColor: "00FF00"),
            draft: .zhHansMock
        )

        let atlas = studio.copyText(for: .atlasImageSequence)
        let video = studio.copyText(for: .loopingVideo)

        #expect(atlas.contains("Atlas 图片串提示词包"))
        #expect(atlas.contains("桌面编程伙伴"))
        #expect(atlas.contains("角色完整居中"))
        #expect(video.contains("循环视频提示词包"))
        #expect(video.contains("不要文字"))
    }
}
```

- [ ] **Step 2: 运行测试确认失败**

```bash
swift test --filter PetAssetPromptStudioTests
```

Expected failure:

```text
type 'PetAssetPromptDraft' has no member 'zhHansMock'
```

- [ ] **Step 3: 增加 `zhHansMock`**

在 `Sources/OpenCodingDesktopPetCore/Assets/PetAssetPromptStudio.swift` 的 `PetAssetPromptDraft` 内加入：

```swift
public static let zhHansMock = PetAssetPromptDraft(
    selectedKind: .atlasImageSequence,
    language: .zhHans,
    characterDescription: "一个迷你桌面编程伙伴，圆润 Q 版比例，抱着小笔记本电脑，表情机灵但不夸张",
    styleGuide: "温暖的 3D 黏土质感，干净轮廓，适合 192x208 小尺寸显示，动作清晰，边缘利落",
    backgroundColor: "00FF00",
    outputCanvas: "竖版或正方形画布，角色完整居中，头顶和脚底留出安全边距，纯绿色背景便于抠像",
    negativePrompt: "不要文字、logo、水印、字幕、复杂背景、阴影、反光、额外肢体、身体裁切、镜头推拉、画面漂移",
    packagePath: "/absolute/path/to/pet-package"
)
```

- [ ] **Step 4: 增加只复制可编辑字段的 helper**

同一个 struct 内新增：

```swift
public mutating func applyPromptFieldValues(from mock: PetAssetPromptDraft) {
    language = mock.language
    characterDescription = mock.characterDescription
    styleGuide = mock.styleGuide
    backgroundColor = mock.backgroundColor
    outputCanvas = mock.outputCanvas
    negativePrompt = mock.negativePrompt
}
```

这个 helper 不改 `selectedKind` 和 `packagePath`，因为用户可能已经选了 Atlas/Video 目标和真实宠物包路径。

- [ ] **Step 5: 运行测试确认通过**

```bash
swift test --filter PetAssetPromptStudioTests
```

Expected:

```text
Test Suite 'PetAssetPromptStudio' passed
```

---

## Task 2: 建立字段标题、说明和当前值 presentation model

**Files:**
- Add: `Sources/OpenCodingDesktopPetCore/Settings/AssetPromptFieldPresentation.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/Settings/Localizer.swift`
- Test: `Tests/OpenCodingDesktopPetTests/AssetPromptFieldPresentationTests.swift`
- Modify: `Tests/OpenCodingDesktopPetTests/LocalizerTests.swift`

- [ ] **Step 1: 写字段 presentation 测试**

新增 `Tests/OpenCodingDesktopPetTests/AssetPromptFieldPresentationTests.swift`：

```swift
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("AssetPromptFieldPresentation")
struct AssetPromptFieldPresentationTests {
    @Test("builds rows for every prompt draft fillable field")
    func buildsRowsForEveryPromptDraftFillableField() {
        let draft = PetAssetPromptDraft.zhHansMock
        let rows = AssetPromptFieldPresentation.rows(draft: draft, language: .zhHans)

        #expect(rows.map(\.id) == [
            .characterDescription,
            .styleGuide,
            .backgroundColor,
            .outputCanvas,
            .negativePrompt
        ])
        #expect(rows.allSatisfy { !$0.title.isEmpty })
        #expect(rows.allSatisfy { !$0.detail.isEmpty })
        #expect(rows.first { $0.id == .characterDescription }?.value.contains("桌面编程伙伴") == true)
        #expect(rows.first { $0.id == .negativePrompt }?.isMultiline == true)
    }

    @Test("control help explains prompt target and prompt language")
    func controlHelpExplainsPromptTargetAndPromptLanguage() {
        let rows = AssetPromptFieldPresentation.controlRows(language: .zhHans)

        #expect(rows.map(\.id) == [.promptTarget, .promptLanguage])
        #expect(rows.allSatisfy { !$0.title.isEmpty })
        #expect(rows.allSatisfy { !$0.detail.isEmpty })
        #expect(rows.first?.detail.contains("模型") == true)
    }
}
```

- [ ] **Step 2: 写 Localizer 覆盖测试**

在 `Tests/OpenCodingDesktopPetTests/LocalizerTests.swift` 增加：

```swift
@Test("asset prompt field guide copy is localized")
func assetPromptFieldGuideCopyIsLocalized() {
    let keys: [Localizer.Key] = [
        .promptTargetDetail,
        .promptLanguageDetail,
        .characterDescriptionDetail,
        .styleGuideDetail,
        .backgroundColorDetail,
        .outputCanvasDetail,
        .negativePromptDetail,
        .fillChineseMockPrompt
    ]

    for key in keys {
        #expect(!Localizer.text(key, language: .zhHans).isEmpty)
        #expect(!Localizer.text(key, language: .en).isEmpty)
        #expect(Localizer.text(key, language: .zhHans) != key.rawValue)
        #expect(Localizer.text(key, language: .en) != key.rawValue)
    }
}
```

- [ ] **Step 3: 运行测试确认失败**

```bash
swift test --filter AssetPromptFieldPresentationTests
swift test --filter LocalizerTests
```

Expected failure:

```text
cannot find 'AssetPromptFieldPresentation' in scope
type 'Localizer.Key' has no member 'promptTargetDetail'
```

- [ ] **Step 4: 增加 Localizer keys**

在 `Localizer.Key` 增加：

```swift
case promptTargetDetail
case promptLanguageDetail
case characterDescriptionDetail
case styleGuideDetail
case backgroundColorDetail
case outputCanvasDetail
case negativePromptDetail
case fillChineseMockPrompt
```

中文文案：

```swift
.promptTargetDetail: "选择当前要生成给哪类模型使用的提示词：Atlas 图片串用于图集/帧序列，循环视频用于视频生成模型。",
.promptLanguageDetail: "控制生成出来的提示词文本语言，不影响设置界面的显示语言。",
.characterDescriptionDetail: "固定角色身份和外观锚点，每个状态都会复用这段描述来保持角色一致。",
.styleGuideDetail: "描述画风、材质、比例和小尺寸可读性，帮助模型稳定生成同一套素材。",
.backgroundColorDetail: "用于绿幕抠像的 6 位十六进制颜色；默认 00FF00。",
.outputCanvasDetail: "描述画布比例、角色位置和安全边距，避免生成结果裁切身体或偏离中心。",
.negativePromptDetail: "列出必须避免的元素，用来减少文字、水印、复杂背景、阴影和多余肢体。",
.fillChineseMockPrompt: "填入中文 Mock"
```

英文文案：

```swift
.promptTargetDetail: "Choose which model path this prompt is for: atlas image sequences for frame assets, or looping video prompts for video models.",
.promptLanguageDetail: "Controls the language of generated prompt text without changing the settings UI language.",
.characterDescriptionDetail: "Defines the stable character identity and visual anchor reused across every animation state.",
.styleGuideDetail: "Describes visual style, material, proportions, and small-size readability for consistent assets.",
.backgroundColorDetail: "Six-digit chroma-key color used for green-screen removal. The default is 00FF00.",
.outputCanvasDetail: "Describes aspect ratio, character placement, and safe margins to avoid cropped or off-center output.",
.negativePromptDetail: "Lists elements the model must avoid, such as text, watermarks, complex backgrounds, shadows, and extra limbs.",
.fillChineseMockPrompt: "Fill Chinese Mock"
```

- [ ] **Step 5: 增加 presentation model**

新增 `Sources/OpenCodingDesktopPetCore/Settings/AssetPromptFieldPresentation.swift`：

```swift
import Foundation

public enum AssetPromptControlID: String, Sendable {
    case promptTarget
    case promptLanguage
}

public enum AssetPromptDraftFieldID: String, CaseIterable, Sendable {
    case characterDescription
    case styleGuide
    case backgroundColor
    case outputCanvas
    case negativePrompt
}

public struct AssetPromptControlRow: Equatable, Identifiable, Sendable {
    public var id: AssetPromptControlID
    public var title: String
    public var detail: String
}

public struct AssetPromptFieldRow: Equatable, Identifiable, Sendable {
    public var id: AssetPromptDraftFieldID
    public var title: String
    public var detail: String
    public var value: String
    public var mockValue: String
    public var isMultiline: Bool
}

public enum AssetPromptFieldPresentation {
    public static func controlRows(language: AppLanguage) -> [AssetPromptControlRow] {
        [
            AssetPromptControlRow(
                id: .promptTarget,
                title: Localizer.text(.promptTarget, language: language),
                detail: Localizer.text(.promptTargetDetail, language: language)
            ),
            AssetPromptControlRow(
                id: .promptLanguage,
                title: Localizer.text(.promptLanguage, language: language),
                detail: Localizer.text(.promptLanguageDetail, language: language)
            )
        ]
    }

    public static func rows(draft: PetAssetPromptDraft, language: AppLanguage) -> [AssetPromptFieldRow] {
        let mock = PetAssetPromptDraft.zhHansMock
        return [
            AssetPromptFieldRow(
                id: .characterDescription,
                title: Localizer.text(.characterDescription, language: language),
                detail: Localizer.text(.characterDescriptionDetail, language: language),
                value: draft.characterDescription,
                mockValue: mock.characterDescription,
                isMultiline: false
            ),
            AssetPromptFieldRow(
                id: .styleGuide,
                title: Localizer.text(.styleGuide, language: language),
                detail: Localizer.text(.styleGuideDetail, language: language),
                value: draft.styleGuide,
                mockValue: mock.styleGuide,
                isMultiline: false
            ),
            AssetPromptFieldRow(
                id: .backgroundColor,
                title: Localizer.text(.backgroundColor, language: language),
                detail: Localizer.text(.backgroundColorDetail, language: language),
                value: draft.backgroundColor,
                mockValue: mock.backgroundColor,
                isMultiline: false
            ),
            AssetPromptFieldRow(
                id: .outputCanvas,
                title: Localizer.text(.outputCanvas, language: language),
                detail: Localizer.text(.outputCanvasDetail, language: language),
                value: draft.outputCanvas,
                mockValue: mock.outputCanvas,
                isMultiline: false
            ),
            AssetPromptFieldRow(
                id: .negativePrompt,
                title: Localizer.text(.negativePrompt, language: language),
                detail: Localizer.text(.negativePromptDetail, language: language),
                value: draft.negativePrompt,
                mockValue: mock.negativePrompt,
                isMultiline: true
            )
        ]
    }
}
```

- [ ] **Step 6: 运行测试确认通过**

```bash
swift test --filter AssetPromptFieldPresentationTests
swift test --filter LocalizerTests
```

Expected:

```text
Test Suite 'AssetPromptFieldPresentation' passed
Test Suite 'Localizer' passed
```

---

## Task 3: 让设置 model 暴露字段说明 rows

**Files:**
- Modify: `Sources/OpenCodingDesktopPetCore/Settings/SettingsWindowController.swift`
- Modify: `Tests/OpenCodingDesktopPetTests/SettingsWindowModelTests.swift`

- [ ] **Step 1: 写 model 测试**

在 `SettingsWindowModelTests.swift` 增加：

```swift
@Test("settings model exposes prompt field guide rows")
func settingsModelExposesPromptFieldGuideRows() {
    var preferences = OverlayPreferences.default
    preferences.assetPromptPreferences.promptDraft = .zhHansMock

    let model = SettingsWindowModel(
        preferences: preferences,
        pets: [],
        currentPetPackage: PetPackage(id: "meru", displayName: "Meru", description: ""),
        activityText: "",
        workflowText: "",
        promptPreviewText: "",
        diagnosticText: ""
    )

    #expect(model.assetPromptControlRows.map(\.id) == [.promptTarget, .promptLanguage])
    #expect(model.assetPromptFieldRows.map(\.id) == [
        .characterDescription,
        .styleGuide,
        .backgroundColor,
        .outputCanvas,
        .negativePrompt
    ])
    #expect(model.assetPromptFieldRows.allSatisfy { !$0.title.isEmpty })
    #expect(model.assetPromptFieldRows.allSatisfy { !$0.detail.isEmpty })
    #expect(model.assetPromptFieldRows.first { $0.id == .styleGuide }?.mockValue.contains("3D") == true)
}
```

- [ ] **Step 2: 运行测试确认失败**

```bash
swift test --filter SettingsWindowModelTests
```

Expected failure:

```text
value of type 'SettingsWindowModel' has no member 'assetPromptFieldRows'
```

- [ ] **Step 3: 扩展 `SettingsWindowModel`**

在 `SettingsWindowModel` stored properties 增加：

```swift
public var assetPromptControlRows: [AssetPromptControlRow]
public var assetPromptFieldRows: [AssetPromptFieldRow]
```

在 initializer 中 `self.assetPromptDraft = studio.draft` 后增加：

```swift
self.assetPromptControlRows = AssetPromptFieldPresentation.controlRows(language: preferences.language)
self.assetPromptFieldRows = AssetPromptFieldPresentation.rows(
    draft: studio.draft,
    language: preferences.language
)
```

字段 rows 使用 `studio.draft`，因为 `promptStudio(...)` 已经规范化了 background color 和 package path。

- [ ] **Step 4: 运行测试确认通过**

```bash
swift test --filter SettingsWindowModelTests
```

Expected:

```text
Test Suite 'SettingsWindowModel' passed
```

---

## Task 4: 给 preferences 增加“应用中文 Mock”行为

**Files:**
- Modify: `Sources/OpenCodingDesktopPetCore/Settings/OverlayPreferences.swift`
- Modify: `Tests/OpenCodingDesktopPetTests/OverlayPreferencesTests.swift`

- [ ] **Step 1: 写 preferences 测试**

在 `OverlayPreferencesTests.swift` 增加：

```swift
@Test("applies Chinese mock prompt fields without replacing target or package path")
func appliesChineseMockPromptFieldsWithoutReplacingTargetOrPackagePath() {
    var preferences = OverlayPreferences.AssetPromptPreferences(
        selectedKind: .loopingVideo,
        language: .en,
        characterDescription: "old character",
        styleGuide: "old style",
        backgroundColor: "112233",
        outputCanvas: "old canvas",
        negativePrompt: "old negative",
        packagePath: "/tmp/real-pet"
    )

    preferences.applyChineseMockPromptFields()

    #expect(preferences.selectedKind == .loopingVideo)
    #expect(preferences.packagePath == "/tmp/real-pet")
    #expect(preferences.language == .zhHans)
    #expect(preferences.characterDescription.contains("桌面编程伙伴"))
    #expect(preferences.styleGuide.contains("3D"))
    #expect(preferences.backgroundColor == "00FF00")
    #expect(preferences.outputCanvas.contains("角色完整居中"))
    #expect(preferences.negativePrompt.contains("不要文字"))
}
```

- [ ] **Step 2: 运行测试确认失败**

```bash
swift test --filter OverlayPreferencesTests
```

Expected failure:

```text
value of type 'OverlayPreferences.AssetPromptPreferences' has no member 'applyChineseMockPromptFields'
```

- [ ] **Step 3: 实现 helper**

在 `OverlayPreferences.AssetPromptPreferences` 内增加：

```swift
public mutating func applyChineseMockPromptFields() {
    var draft = promptDraft
    draft.applyPromptFieldValues(from: .zhHansMock)
    promptDraft = draft
}
```

因为 `PetAssetPromptDraft.applyPromptFieldValues(from:)` 不改 `selectedKind` 和 `packagePath`，这里也不会覆盖用户当前目标和真实路径。

- [ ] **Step 4: 运行测试确认通过**

```bash
swift test --filter OverlayPreferencesTests
```

Expected:

```text
Test Suite 'OverlayPreferencesTests' passed
```

---

## Task 5: 设置页渲染字段标题、说明和中文 Mock 按钮

**Files:**
- Modify: `Sources/OpenCodingDesktopPetCore/Settings/SettingsWindowController.swift`
- Modify: `Sources/OpenCodingDesktopPetCore/Settings/Localizer.swift`

- [ ] **Step 1: 增加可复用字段标题组件**

在 `SettingsWindowController.swift` 中 `AssetPromptStudioSettingsPage` 附近增加：

```swift
private struct PromptFieldHeader: View {
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.primary)
            Text(detail)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct PromptTextField: View {
    let row: AssetPromptFieldRow
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            PromptFieldHeader(title: row.title, detail: row.detail)
            TextField(row.mockValue, text: $text)
                .textFieldStyle(.roundedBorder)
                .accessibilityLabel(row.title)
                .accessibilityHelp(row.detail)
        }
    }
}

private struct PromptTextEditor: View {
    let row: AssetPromptFieldRow
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            PromptFieldHeader(title: row.title, detail: row.detail)
            TextEditor(text: $text)
                .frame(minHeight: 100)
                .padding(8)
                .background(Color(nsColor: .textBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .accessibilityLabel(row.title)
                .accessibilityHelp(row.detail)
        }
    }
}
```

这里用 `row.mockValue` 作为 placeholder，不在未点击 Mock 时修改真实 preferences。

- [ ] **Step 2: 增加 control header helper**

在 `AssetPromptStudioSettingsPage` 增加：

```swift
private func controlRow(_ id: AssetPromptControlID) -> AssetPromptControlRow {
    store.model.assetPromptControlRows.first { $0.id == id }
        ?? AssetPromptControlRow(id: id, title: id.rawValue, detail: "")
}

private func fieldRow(_ id: AssetPromptDraftFieldID) -> AssetPromptFieldRow {
    store.model.assetPromptFieldRows.first { $0.id == id }
        ?? AssetPromptFieldRow(id: id, title: id.rawValue, detail: "", value: "", mockValue: "", isMultiline: false)
}
```

- [ ] **Step 3: 给两个 picker 增加标题说明**

把现有：

```swift
Picker(Localizer.text(.promptTarget, language: language), selection: selectedKindBinding) { ... }
Picker(Localizer.text(.promptLanguage, language: language), selection: selectedLanguageBinding) { ... }
```

改成：

```swift
let target = controlRow(.promptTarget)
PromptFieldHeader(title: target.title, detail: target.detail)
Picker(target.title, selection: selectedKindBinding) {
    Text(Localizer.text(.atlasImageSequence, language: language)).tag(PetAssetPromptKind.atlasImageSequence)
    Text(Localizer.text(.loopingVideo, language: language)).tag(PetAssetPromptKind.loopingVideo)
}
.pickerStyle(.segmented)
.accessibilityHelp(target.detail)

let promptLanguage = controlRow(.promptLanguage)
PromptFieldHeader(title: promptLanguage.title, detail: promptLanguage.detail)
Picker(promptLanguage.title, selection: selectedLanguageBinding) {
    Text("中文").tag(PetAssetPromptLanguage.zhHans)
    Text("English").tag(PetAssetPromptLanguage.en)
}
.pickerStyle(.segmented)
.accessibilityHelp(promptLanguage.detail)
```

- [ ] **Step 4: 替换所有 prompt 填写项**

把现有 4 个裸 `TextField` 和 1 个 `TextEditor` 替换为：

```swift
PromptTextField(
    row: fieldRow(.characterDescription),
    text: characterDescriptionBinding
)

PromptTextField(
    row: fieldRow(.styleGuide),
    text: styleGuideBinding
)

PromptTextField(
    row: fieldRow(.backgroundColor),
    text: backgroundColorBinding
)
.textCase(.uppercase)

PromptTextField(
    row: fieldRow(.outputCanvas),
    text: outputCanvasBinding
)

PromptTextEditor(
    row: fieldRow(.negativePrompt),
    text: negativePromptBinding
)
```

每个输入现在都有独立可见标题和说明，不再只靠 placeholder。

- [ ] **Step 5: 增加中文 Mock 按钮**

在 prompt 输入组顶部、两个 picker 下方加入：

```swift
Button {
    applyChineseMockPromptFields()
} label: {
    Label(
        Localizer.text(.fillChineseMockPrompt, language: language),
        systemImage: "text.badge.checkmark"
    )
}
.buttonStyle(.bordered)
```

在 `AssetPromptStudioSettingsPage` 增加：

```swift
private func applyChineseMockPromptFields() {
    var preferences = store.model.preferences
    preferences.assetPromptPreferences.applyChineseMockPromptFields()
    intents.updatePreferences(preferences)
}
```

- [ ] **Step 6: 保留现有 field guides 区块但改名语义**

当前 `SettingsGroup(title: Localizer.text(.fieldGuides, ...))` 展示动画 state motion。为了避免和新的“字段说明”混淆，把它的标题改成现有或新增 key：

```swift
case animationStatePromptGuides
```

中文：

```swift
.animationStatePromptGuides: "动画状态提示词参考"
```

英文：

```swift
.animationStatePromptGuides: "Animation State Prompt Guides"
```

把 group 标题改为：

```swift
SettingsGroup(title: Localizer.text(.animationStatePromptGuides, language: language), symbolName: "list.bullet.rectangle") {
    ...
}
```

这样 `fieldGuides` 可以继续表示字段说明，也可以保留不用；不要让两个不同区域都叫“字段引导”。

- [ ] **Step 7: 运行窄测试**

```bash
swift test --filter LocalizerTests
swift test --filter SettingsWindowModelTests
swift test --filter OverlayPreferencesTests
swift test --filter PetAssetPromptStudioTests
swift test --filter AssetPromptFieldPresentationTests
```

Expected:

```text
All selected test suites passed
```

---

## Task 6: 文档和真实界面验收

**Files:**
- Modify: `README.md`

- [ ] **Step 1: 更新 README 设置页说明**

在素材提示词工作台说明里加入：

```markdown
Asset Prompt Studio now shows a title and usage description for every prompt input field. Use **填入中文 Mock** to populate the prompt language, character, style, background color, canvas, and negative prompt with a Chinese example while preserving the selected prompt target and current package path.
```

如果该段落周围是中文，使用中文版本：

```markdown
素材提示词工作台会为每个可填写字段显示标题和用途说明。点击 **填入中文 Mock** 可以把提示词语言、角色描述、风格引导、背景键色、画布与构图、负面约束填成一套中文示例，同时保留当前选择的 Atlas/Video 目标和真实宠物包路径。
```

- [ ] **Step 2: 构建和测试**

运行：

```bash
swift test --filter PetAssetPromptStudioTests
swift test --filter AssetPromptFieldPresentationTests
swift test --filter SettingsWindowModelTests
swift test --filter OverlayPreferencesTests
swift test --filter LocalizerTests
swift test
./scripts/build-app.sh
```

- [ ] **Step 3: 真实设置界面验收**

启动设置界面：

```bash
OPEN_CODING_DESKTOP_PET_SHOW_SETTINGS=1 open .build/OpenCodingDesktopPet.app
```

如果要验证已安装 app：

```bash
OPEN_CODING_DESKTOP_PET_SHOW_SETTINGS=1 open /Applications/OpenCodingDesktopPet.app
```

手动检查：

1. 打开 `素材提示词工作台`。
2. `提示词用途` 下方有一句说明它决定 Atlas/Video 模型路径。
3. `提示词语言` 下方有一句说明它只影响生成提示词语言，不影响设置界面语言。
4. 每个填写项都有标题和说明：
   - 角色描述
   - 风格引导
   - 背景键色
   - 画布与构图
   - 负面约束
5. 点击 `填入中文 Mock`。
6. 确认字段被填入中文示例。
7. 确认当前 Atlas/Video 选择没有被按钮改掉。
8. 复制当前提示词，粘贴后能看到中文角色、风格、画布和负面约束内容。

- [ ] **Step 4: 静态检查**

```bash
rg -n "TextField\\(\"\"" Sources/OpenCodingDesktopPetCore/Settings/SettingsWindowController.swift
rg -n "characterDescriptionBinding|styleGuideBinding|backgroundColorBinding|outputCanvasBinding|negativePromptBinding" Sources/OpenCodingDesktopPetCore/Settings/SettingsWindowController.swift
rg -n "promptTargetDetail|fillChineseMockPrompt|AssetPromptFieldPresentation" Sources Tests
git diff --check
```

Expected:

- 第一条命令只允许命中 animation manifest 编辑区的 `TextField("")`，不能命中 prompt draft 填写区。
- 第二条命令仍会命中 binding 定义和 `PromptTextField`/`PromptTextEditor` 调用。
- 第三条命令能命中新 Localizer key、presentation model 和测试。
- `git diff --check` 无输出。

---

## 实施顺序

1. 先加 `PetAssetPromptDraft.zhHansMock` 和纯数据测试，确保 Mock 内容能生成 prompt。
2. 再加 `AssetPromptFieldPresentation`，把标题/说明/Mock placeholder 从 UI 中抽出来。
3. 让 `SettingsWindowModel` 暴露 rows，方便 UI 和测试共享同一事实。
4. 给 preferences 加 `applyChineseMockPromptFields()`，保证按钮只走现有设置更新链路。
5. 最后改 SwiftUI 页面，替换裸输入框并加入按钮。
6. 运行窄测试、全量 `swift test`、构建 app，再做真实设置界面验收。

这个顺序可以确保 UI 改动之前，Mock 数据、字段说明和 preferences 行为都已经由单元测试锁住。
