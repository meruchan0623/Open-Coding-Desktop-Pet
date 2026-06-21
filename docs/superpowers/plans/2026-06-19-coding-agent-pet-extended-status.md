# Coding Agent Pet Extended Status Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 让 Open Coding Desktop Pet 能把 Codex 输出、终端命令、项目语言和素材提示词归一成用户可理解的桌宠状态、提示和素材生成入口。

**Architecture:** 保持现有 SwiftPM/AppKit 分层。适配器只产出事实事件，`InteractionPolicyEngine` 和新增展示模型负责语义聚合，AppController 只渲染展示结果。素材生成仍通过 `petctl` 与项目内 skill/template 离线完成。

**Tech Stack:** Swift 6.3, SwiftPM, AppKit, XCTest/Swift Testing, FFmpeg CLI, Markdown templates.

---

## 文件结构

- 新增 `Sources/OpenCodingDesktopPetCore/Presentation/PetStatusPresentation.swift`：把 snapshots/actions 聚合为气泡标题、明细、严重级别和建议。
- 修改 `Sources/OpenCodingDesktopPetCore/Interaction/CommandClassifier.swift`：补部署、危险命令、常见语言工具识别。
- 修改 `Sources/OpenCodingDesktopPetCore/Interaction/InteractionPolicyEngine.swift`：把语义活动映射到更丰富的视觉状态和提示。
- 修改 `Sources/OpenCodingDesktopPetCore/App/AppController.swift`：用展示模型更新 overlay 气泡和诊断。
- 修改 `Sources/OpenCodingDesktopPetCore/Settings/Localizer.swift`：补语义活动文案。
- 修改 `Sources/OpenCodingDesktopPetCore/Assets/PetAssetRecipe.swift`：提供默认状态 recipe。
- 修改 `skills/pet-asset-factory/templates/prompts.md`：补状态动作库和第三方视频模型提示词。
- 新增/修改测试覆盖上述行为。

## 执行步骤

- [ ] 写展示模型测试：多 session 时 waiting/failed/remoteRisk 优先，标题和建议明确。
- [ ] 实现 `PetStatusPresentation` 和 severity/action 文案。
- [ ] 扩展 `CommandClassifier` 测试和实现：test/build/install/lint/git/shipping/remoteRisk。
- [ ] 扩展 `InteractionPolicyEngine` 测试和实现：success -> jumping，blocked -> waiting，remoteRisk -> failed/warning，review -> review。
- [ ] 接入 `AppController.updateStatusBubble` 和诊断输出。
- [ ] 给 `PetAssetRecipe` 添加默认状态 recipe 与素材 prompt 文档。
- [ ] 运行 `swift test` 和 `swift build`，记录结果。
