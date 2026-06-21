# Task Card Glanceability Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 让截图式任务卡片具备现代状态面板应有的可扫读信息：来源、状态、更新时间和无障碍描述。

**Architecture:** 保持采集层不变，只扩展 `TaskPanelOverlayModel` 的纯 UI 数据。`AppController` 传入当前语言，`TaskPanelOverlayView` 渲染一行轻量 metadata，不把格式化逻辑散落到 AppKit view 中。

**Tech Stack:** Swift 6.3, SwiftPM, AppKit, Swift Testing.

---

## 功能想法池

- 本轮落地：任务卡片增加 `source · status · relative time`，同时生成 accessibility label。
- 下一轮候选：失败卡片显示“建议动作”并支持点击打开设置诊断。
- 下一轮候选：设置页增加任务面板预览，用真实 model 渲染模拟卡片。
- 下一轮候选：宠物包缺失时在设置页显示更明确的资源缺失修复入口。
- 下一轮候选：活动历史页保留最近完成/失败任务，便于回看。

## 本轮验收

- `TaskPanelCardModel` 能根据语言生成元信息。
- `TaskPanelOverlayView` 在标题下方显示元信息，详情仍最多两行。
- `AppController` 使用当前偏好语言生成 `TaskPanelOverlayModel`。
- `swift test --filter TaskPanelOverlayModelTests` 通过。
- `swift build` 通过。

## 实施步骤

- [x] 在 `TaskPanelOverlayModelTests` 写失败测试，覆盖中文失败卡片和英文运行卡片的 metadata。
- [x] 扩展 `TaskPanelOverlayModel` initializer，增加 `language` 和可注入 `now`。
- [x] 扩展 `TaskPanelCardModel`，增加 `metadataText` 和 `accessibilityLabel`。
- [x] 修改 `AppController.updateStatusBubbleFromCurrentSnapshots()`，传入 `preferences.language`。
- [x] 修改 `TaskPanelOverlayView`，在卡片标题和详情之间渲染 metadata。
- [x] 运行定向测试、构建和完整测试。

## 验证记录

```text
swift test --filter TaskPanelOverlayModelTests
swift build
swift test
```

结果：`swift test` 通过，114 个 Swift Testing 测试全部通过。

## 下一轮建议

下一轮优先做“失败卡片行动建议”：把 `PetStatusPresentation.suggestedAction` 下沉到 overlay fallback/attention model，并在失败或等待卡片上展示一行短动作，例如“查看最近错误输出”或“回到 Codex 处理确认”。这会把面板从状态展示推进到可恢复工作流。
