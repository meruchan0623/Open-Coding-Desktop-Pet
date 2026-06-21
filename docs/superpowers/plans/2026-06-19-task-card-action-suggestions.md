# Task Card Action Suggestions Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 让失败/等待任务卡片显示一行短行动建议，把状态提示升级为可恢复工作流。

**Architecture:** 继续保持 `PetStatusPresentation` 负责生成 `suggestedAction`，`TaskPanelOverlayModel` 决定哪些卡片展示该建议，`TaskPanelOverlayView` 只渲染 `actionText`。不新增点击行为，先把信息表达做好。

**Tech Stack:** Swift 6.3, SwiftPM, AppKit, Swift Testing.

---

## 验收

- warning/critical 卡片有 `presentation.suggestedAction` 时，`TaskPanelCardModel.actionText` 非空。
- normal/loading/complete 卡片不展示行动建议，避免卡片噪音。
- accessibility label 包含行动建议。
- 卡片 view 在详情下方显示行动建议。
- `swift test --filter TaskPanelOverlayModelTests` 和 `swift test` 通过。

## 实施步骤

- [ ] 写 `TaskPanelOverlayModelTests.attentionCardsExposeSuggestedAction()` 失败测试。
- [ ] 给 `TaskPanelCardModel` 新增 `actionText`。
- [ ] 在 `TaskPanelOverlayModel.init(presentation:...)` 里只给 warning/critical 卡片注入 `presentation.suggestedAction`。
- [ ] 在 `TaskPanelOverlayView` 增加 action label。
- [ ] 运行定向测试和完整测试。
