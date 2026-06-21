import Foundation
import Testing
@testable import OpenCodingDesktopPetCore

@Suite("PetStatusPresentation")
struct PetStatusPresentationTests {
    @Test("waiting and failed sessions are summarized for user attention")
    func summarizesMultiSessionAttention() {
        let now = Date(timeIntervalSince1970: 1_000)
        let presenter = PetStatusPresenter(nowProvider: { now })
        let presentation = presenter.presentation(
            snapshots: [
                snapshot("run", "Build thread", .running, now, command: "swift build"),
                snapshot("wait", "Deploy thread", .waiting, now, command: nil),
                snapshot("fail", "Test thread", .failed, now, command: "pytest")
            ],
            resolvedState: .waiting,
            language: .zhHans
        )

        #expect(presentation.title == "1 个运行中，1 个等待，1 个失败")
        #expect(presentation.severity == .warning)
        #expect(presentation.suggestedAction == "回到 Codex 或终端处理确认")
        #expect(presentation.sessionCount == 3)
    }

    @Test("active command drives semantic title and detail")
    func commandSemanticTitle() {
        let now = Date(timeIntervalSince1970: 1_000)
        let presentation = PetStatusPresenter(nowProvider: { now }).presentation(
            snapshots: [
                snapshot("test", "Frontend", .running, now, command: "pnpm vitest --run")
            ],
            resolvedState: .running,
            language: .zhHans
        )

        #expect(presentation.semanticActivity == .testing)
        #expect(presentation.title == "正在跑测试")
        #expect(presentation.detail == "正在运行测试")
        #expect(presentation.bannerTitle == "Frontend")
        #expect(presentation.bannerDetail == "工具: pnpm vitest --run")
        #expect(presentation.isLoading == true)
        #expect(presentation.severity == .normal)
    }

    @Test("banner uses conversation title and compacts long plaintext output")
    func bannerUsesConversationAndCompactOutput() {
        let now = Date(timeIntervalSince1970: 1_000)
        let presentation = PetStatusPresenter(nowProvider: { now }).presentation(
            snapshots: [
                NormalizedSessionSnapshot(
                    id: "codex",
                    title: "修复桌宠设置页",
                    state: .running,
                    updatedAt: now,
                    sourceApp: "codex",
                    summary: "现在我会先检查设置页为什么整个功能都是空的，然后修复素材提示词入口"
                )
            ],
            resolvedState: .running,
            language: .zhHans
        )

        #expect(presentation.bannerTitle == "修复桌宠设置页")
        #expect((presentation.bannerDetail ?? "").count <= 10)
        #expect(presentation.isLoading == true)
    }

    @Test("banner detail combines codex plaintext output and tool call")
    func bannerDetailCombinesCodexOutputAndToolCall() {
        let now = Date(timeIntervalSince1970: 1_000)
        let presentation = PetStatusPresenter(nowProvider: { now }).presentation(
            snapshots: [
                NormalizedSessionSnapshot(
                    id: "codex",
                    title: "桌宠通知气泡加强",
                    state: .running,
                    updatedAt: now,
                    sourceApp: "codex",
                    activeTool: "exec_command",
                    activeCommand: "swift test --filter PetStatusPresentationTests",
                    lastPlaintextOutput: "我正在补状态气泡的组合展示",
                    lastToolCallSummary: "exec_command: swift test --filter PetStatusPresentationTests"
                )
            ],
            resolvedState: .running,
            language: .zhHans
        )

        #expect(presentation.bannerTitle == "桌宠通知气泡加强")
        #expect(presentation.bannerDetail?.contains("我正在补状态气泡") == true)
        #expect(presentation.bannerDetail?.contains("工具: exec_command") == true)
    }

    @Test("active language turns editing into language-specific title")
    func activeLanguageEditingTitle() {
        let now = Date(timeIntervalSince1970: 1_000)
        let presentation = PetStatusPresenter(nowProvider: { now }).presentation(
            snapshots: [
                NormalizedSessionSnapshot(
                    id: "edit",
                    title: "Editing App.swift",
                    state: .running,
                    updatedAt: now,
                    activeLanguage: CodingLanguage.swift.rawValue,
                    summary: "Sources/App.swift"
                )
            ],
            resolvedState: .running,
            language: .zhHans
        )

        #expect(presentation.semanticActivity == .editing)
        #expect(presentation.title == "正在写 Swift")
        #expect(presentation.detail == "Sources/App.swift")
        #expect(presentation.activityCards.first?.activeLanguage == "swift")
    }

    @Test("active language editing title falls back for unknown languages")
    func activeLanguageUnknownFallback() {
        let now = Date(timeIntervalSince1970: 1_000)
        let presentation = PetStatusPresenter(nowProvider: { now }).presentation(
            snapshots: [
                NormalizedSessionSnapshot(
                    id: "edit",
                    title: "Editing file",
                    state: .running,
                    updatedAt: now,
                    activeLanguage: "not-a-language"
                )
            ],
            resolvedState: .running,
            language: .en
        )

        #expect(presentation.title == "Editing code")
    }

    @Test("activity cards preserve terminal dismissal keys and default codex keys")
    func activityCardsPreserveDismissalKeys() {
        let now = Date(timeIntervalSince1970: 1_000)
        let presentation = PetStatusPresenter(nowProvider: { now }).presentation(
            snapshots: [
                NormalizedSessionSnapshot(
                    id: "terminal-event",
                    title: "Terminal command",
                    state: .running,
                    updatedAt: now,
                    sourceApp: "terminal",
                    activeTool: "shell",
                    activeCommand: "top",
                    dismissalKey: "terminal-session:s1"
                ),
                NormalizedSessionSnapshot(
                    id: "codex-event",
                    title: "Codex task",
                    state: .running,
                    updatedAt: now,
                    sourceApp: "codex"
                )
            ],
            resolvedState: .running,
            language: .zhHans
        )

        #expect(presentation.activityCards.first { $0.id == "terminal-event" }?.dismissalKey == "terminal-session:s1")
        #expect(presentation.activityCards.first { $0.id == "codex-event" }?.dismissalKey == "codex-event")
    }

    @Test("high risk command is critical and redacts secrets")
    func highRiskCommandPresentation() {
        let now = Date(timeIntervalSince1970: 1_000)
        let presentation = PetStatusPresenter(nowProvider: { now }).presentation(
            snapshots: [
                snapshot("risk", "Production", .running, now, command: "kubectl delete pod foo --token abc123")
            ],
            resolvedState: .running,
            language: .en
        )

        #expect(presentation.semanticActivity == .remoteRisk)
        #expect(presentation.title == "High-risk command detected")
        #expect(presentation.severity == .critical)
        #expect(presentation.detail?.contains("abc123") == false)
        #expect(presentation.suggestedAction == "Confirm the target environment and command arguments")
    }

    @Test("blocked repeated failures ask user to inspect output")
    func blockedRepeatedFailurePresentation() {
        let now = Date(timeIntervalSince1970: 1_000)
        let presentation = PetStatusPresenter(nowProvider: { now }).presentation(
            snapshots: [
                NormalizedSessionSnapshot(
                    id: "blocked",
                    title: "Terminal debugging",
                    state: .failed,
                    updatedAt: now,
                    sourceApp: "terminal",
                    activeTool: "shell",
                    activeCommand: "swift test",
                    summary: "failed 3x: swift test"
                )
            ],
            resolvedState: .failed,
            language: .zhHans
        )

        #expect(presentation.severity == .critical)
        #expect(presentation.suggestedAction == "查看最近错误输出")
        #expect(presentation.detail == "终端命令失败：测试未通过")
    }

    @Test("shell command cards use user-facing summaries")
    func shellCommandCardsUseUserFacingSummaries() {
        let now = Date(timeIntervalSince1970: 1_000)
        let presentation = PetStatusPresenter(nowProvider: { now }).presentation(
            snapshots: [
                NormalizedSessionSnapshot(
                    id: "completed-install",
                    title: "Terminal success",
                    state: .jumping,
                    updatedAt: now.addingTimeInterval(-120),
                    sourceApp: "terminal",
                    activeCommand: "sudo cd '/Users/tashima_meru/Develop/Open-Coding-Desktop-Pet' && ./scripts/install-shell-hook.sh"
                ),
                NormalizedSessionSnapshot(
                    id: "running-test",
                    title: "Terminal testing",
                    state: .running,
                    updatedAt: now,
                    sourceApp: "terminal",
                    activeCommand: "cd '/Users/tashima_meru/Develop/Open-Coding-Desktop-Pet' && swift test"
                ),
                NormalizedSessionSnapshot(
                    id: "failed-test",
                    title: "Terminal debugging",
                    state: .failed,
                    updatedAt: now.addingTimeInterval(-60),
                    sourceApp: "terminal",
                    activeCommand: "cd '/Users/tashima_meru/Develop/Open-Coding-Desktop-Pet' && swift test",
                    summary: "failed 2x: swift test"
                )
            ],
            resolvedState: .failed,
            language: .zhHans
        )

        let running = presentation.activityCards.first { $0.id == "running-test" }
        let failed = presentation.activityCards.first { $0.id == "failed-test" }
        let completed = presentation.activityCards.first { $0.id == "completed-install" }
        #expect(running?.title == "正在运行测试")
        #expect(failed?.title == "测试失败")
        #expect(completed?.title == "终端命令完成")
        #expect(running?.detail == "正在运行测试")
        #expect(failed?.detail == "终端命令失败：测试未通过")
        #expect(completed?.detail == "终端命令已完成")
        #expect(running?.title.contains("Terminal") == false)
        #expect(failed?.title.contains("Terminal") == false)
        #expect(completed?.title.contains("Terminal") == false)
        #expect(running?.detail?.contains("/Users/") == false)
        #expect(failed?.detail?.contains("/Users/") == false)
        #expect(completed?.detail?.contains("/Users/") == false)
    }

    @Test("completed Codex cards expire after five seconds")
    func completedCodexCardsExpireAfterFiveSeconds() {
        let completedAt = Date(timeIntervalSince1970: 1_000)
        let presenter = PetStatusPresenter(nowProvider: {
            completedAt.addingTimeInterval(6)
        })

        let presentation = presenter.presentation(
            snapshots: [
                NormalizedSessionSnapshot(
                    id: "codex-done",
                    title: "修复气泡关闭",
                    state: .jumping,
                    updatedAt: completedAt,
                    sourceApp: "codex",
                    summary: "done"
                )
            ],
            resolvedState: .idle,
            language: .zhHans
        )

        #expect(presentation.visualState == .idle)
        #expect(presentation.activityCards.isEmpty)
        #expect(presentation.title == "空闲")
    }

    @Test("fresh completed Codex cards remain briefly visible")
    func freshCompletedCodexCardsRemainBrieflyVisible() {
        let completedAt = Date(timeIntervalSince1970: 1_000)
        let presenter = PetStatusPresenter(nowProvider: {
            completedAt.addingTimeInterval(4)
        })

        let presentation = presenter.presentation(
            snapshots: [
                NormalizedSessionSnapshot(
                    id: "codex-done",
                    title: "修复气泡关闭",
                    state: .jumping,
                    updatedAt: completedAt,
                    sourceApp: "codex",
                    summary: "done"
                )
            ],
            resolvedState: .jumping,
            language: .zhHans
        )

        #expect(presentation.visualState == .jumping)
        #expect(presentation.activityCards.map(\.id) == ["codex-done"])
    }

    @Test("stale terminal results do not crowd out current Codex work")
    func staleTerminalResultsDoNotCrowdOutCurrentCodexWork() {
        let now = Date(timeIntervalSince1970: 10_000)
        let presentation = PetStatusPresenter(nowProvider: { now }).presentation(
            snapshots: [
                NormalizedSessionSnapshot(
                    id: "old-terminal-failure",
                    title: "Terminal debugging",
                    state: .failed,
                    updatedAt: now.addingTimeInterval(-45 * 60),
                    sourceApp: "terminal",
                    activeCommand: "swift test"
                ),
                NormalizedSessionSnapshot(
                    id: "old-terminal-success",
                    title: "Terminal success",
                    state: .jumping,
                    updatedAt: now.addingTimeInterval(-50 * 60),
                    sourceApp: "terminal",
                    activeCommand: "swift build"
                ),
                NormalizedSessionSnapshot(
                    id: "old-terminal-running",
                    title: "Terminal running",
                    state: .running,
                    updatedAt: now.addingTimeInterval(-52 * 60),
                    sourceApp: "terminal",
                    activeCommand: "swift run petctl recipe"
                ),
                NormalizedSessionSnapshot(
                    id: "current-codex",
                    title: "继续完善桌宠界面",
                    state: .running,
                    updatedAt: now,
                    sourceApp: "codex",
                    summary: "正在调整主卡片展示"
                )
            ],
            resolvedState: .failed,
            language: .zhHans
        )

        #expect(presentation.activityCards.map(\.id) == ["current-codex"])
        #expect(presentation.activityCards.first?.title == "继续完善桌宠界面")
    }

    @Test("only stale terminal results fall back to idle presentation")
    func onlyStaleTerminalResultsFallBackToIdlePresentation() {
        let now = Date(timeIntervalSince1970: 10_000)
        let presentation = PetStatusPresenter(nowProvider: { now }).presentation(
            snapshots: [
                NormalizedSessionSnapshot(
                    id: "old-terminal-failure",
                    title: "Terminal debugging",
                    state: .failed,
                    updatedAt: now.addingTimeInterval(-53 * 60),
                    sourceApp: "terminal",
                    activeCommand: "swift test"
                ),
                NormalizedSessionSnapshot(
                    id: "old-terminal-success",
                    title: "Terminal success",
                    state: .jumping,
                    updatedAt: now.addingTimeInterval(-60 * 60),
                    sourceApp: "terminal",
                    activeCommand: "swift build"
                )
            ],
            resolvedState: .failed,
            language: .zhHans
        )

        #expect(presentation.visualState == .idle)
        #expect(presentation.title == "空闲")
        #expect(presentation.activityCards.isEmpty)
    }

    @Test("Codex conversation titles stay in the title and activity moves to detail")
    func codexConversationTitlesStayInTheTitleAndActivityMovesToDetail() {
        let now = Date(timeIntervalSince1970: 10_000)
        let title = "看一下要实现成这个模样，这个程序还差哪里，然后继续按照现代软件思维改进"
        let presentation = PetStatusPresenter(nowProvider: { now }).presentation(
            snapshots: [
                NormalizedSessionSnapshot(
                    id: "codex-ui",
                    title: title,
                    state: .running,
                    updatedAt: now,
                    sourceApp: "codex",
                    summary: "正在对照截图检查桌宠界面"
                )
            ],
            resolvedState: .running,
            language: .zhHans
        )

        #expect(presentation.activityCards.first?.title == title)
        #expect(presentation.activityCards.first?.detail == "正在验证界面")
    }

    @Test("Codex plan activity is shown as detail instead of replacing title")
    func codexPlanActivityIsShownAsDetailInsteadOfReplacingTitle() {
        let now = Date(timeIntervalSince1970: 10_000)
        let presentation = PetStatusPresenter(nowProvider: { now }).presentation(
            snapshots: [
                NormalizedSessionSnapshot(
                    id: "codex-plan",
                    title: "执行计划：优化供应商知识行设计",
                    state: .running,
                    updatedAt: now,
                    sourceApp: "codex",
                    summary: "正在整理 README 和实施计划"
                )
            ],
            resolvedState: .running,
            language: .zhHans
        )

        #expect(presentation.activityCards.first?.title == "执行计划：优化供应商知识行设计")
        #expect(presentation.activityCards.first?.detail == "正在整理计划")
    }

    @Test("Codex card details prefer latest plaintext narration")
    func codexCardDetailsPreferLatestPlaintextNarration() {
        let now = Date(timeIntervalSince1970: 10_000)
        let presentation = PetStatusPresenter(nowProvider: { now }).presentation(
            snapshots: [
                NormalizedSessionSnapshot(
                    id: "codex-ui",
                    title: "看一下要实现成这个模样，这个程序还差哪里",
                    state: .running,
                    updatedAt: now,
                    sourceApp: "codex",
                    lastPlaintextOutput: "新构建已经启动。现在用 Computer Use 看运行界面，重点检查左侧残影和帧切换是否还在滑动。"
                )
            ],
            resolvedState: .running,
            language: .zhHans
        )

        #expect(presentation.activityCards.first?.detail == "新构建已经启动。现在用 Computer Use 看运行界面，重点检查左侧残影和帧切换是否还在滑动。")
    }

    @Test("pet action presentation handles success")
    func actionPresentation() {
        let action = PetAction(
            visualState: .jumping,
            semanticActivity: .success,
            message: "completed: swift test"
        )
        let presentation = PetStatusPresenter().presentation(action: action, language: .zhHans)

        #expect(presentation.title == "执行成功")
        #expect(presentation.severity == .notice)
        #expect(presentation.suggestedAction == "可以继续下一步")
    }

    @Test("severity exposes stable bubble colors")
    func severityBubbleStyle() {
        #expect(PetStatusSeverity.normal.bubbleStyle.backgroundHex == "#1F2328")
        #expect(PetStatusSeverity.notice.bubbleStyle.borderHex == "#2DA44E")
        #expect(PetStatusSeverity.warning.bubbleStyle.borderHex == "#D29922")
        #expect(PetStatusSeverity.critical.bubbleStyle.borderHex == "#F85149")
    }

    @Test("dashboard text renders activity cards")
    func dashboardTextRendersActivityCards() {
        let now = Date(timeIntervalSince1970: 1_000)
        let text = PetStatusPresenter(nowProvider: { now }).dashboardText(
            snapshots: [
                NormalizedSessionSnapshot(
                    id: "wait",
                    title: "Weekly report",
                    state: .waiting,
                    updatedAt: now,
                    sourceApp: "codex",
                    summary: "Needs approval"
                ),
                NormalizedSessionSnapshot(
                    id: "term",
                    title: "Terminal test",
                    state: .running,
                    updatedAt: now.addingTimeInterval(-1),
                    sourceApp: "terminal",
                    activeLanguage: CodingLanguage.typescript.rawValue,
                    activeCommand: "pnpm vitest --run"
                )
            ],
            resolvedState: .waiting,
            language: .en
        )

        #expect(text.contains("Weekly report"))
        #expect(text.contains("Running tests"))
        #expect(text.contains("TypeScript"))
        #expect(text.contains("Running tests"))
    }

    @Test("activity cards expose visual status flags")
    func activityCardsExposeVisualStatusFlags() {
        let presenter = PetStatusPresenter()
        let now = Date()
        let snapshots = [
            NormalizedSessionSnapshot(
                id: "done",
                title: "AI提示-功能",
                state: .jumping,
                updatedAt: now,
                summary: "就绪"
            ),
            NormalizedSessionSnapshot(
                id: "running",
                title: "完善 Codex Pet 功能",
                state: .running,
                updatedAt: now.addingTimeInterval(1),
                summary: "README.md 已重写完成。现在我会新增 FEATURE.md"
            )
        ]

        let presentation = presenter.presentation(
            snapshots: snapshots,
            resolvedState: .running,
            language: .zhHans
        )

        #expect(presentation.activityCards.count == 2)
        #expect(presentation.activityCards.first { $0.id == "done" }?.isComplete == true)
        #expect(presentation.activityCards.first { $0.id == "done" }?.isLoading == false)
        #expect(presentation.activityCards.first { $0.id == "running" }?.isLoading == true)
        #expect(presentation.activityCards.first { $0.id == "running" }?.isComplete == false)
    }

    @Test("Codex waiting reply snapshots produce user reply cards")
    func codexWaitingReplySnapshotsProduceUserReplyCards() {
        let now = Date(timeIntervalSince1970: 1_000)
        let presentation = PetStatusPresenter(nowProvider: { now }).presentation(
            snapshots: [
                NormalizedSessionSnapshot(
                    id: "codex-question",
                    title: "G-Codex",
                    state: .waiting,
                    updatedAt: now,
                    sourceApp: "codex",
                    responseRequirement: .needsReply,
                    summary: "请选择下一步修复策略"
                )
            ],
            resolvedState: .waiting,
            language: .zhHans
        )

        #expect(presentation.activityCards.count == 1)
        #expect(presentation.activityCards[0].responseRequirement == .needsReply)
        #expect(presentation.activityCards[0].title == "G-Codex")
        #expect(presentation.activityCards[0].detail == "请选择下一步修复策略")
        #expect(presentation.waitingCount == 1)
    }

    @Test("Codex approval snapshots keep approval distinct from reply")
    func codexApprovalSnapshotsKeepApprovalDistinctFromReply() {
        let now = Date(timeIntervalSince1970: 1_000)
        let presentation = PetStatusPresenter(nowProvider: { now }).presentation(
            snapshots: [
                NormalizedSessionSnapshot(
                    id: "codex-approval",
                    title: "Run command",
                    state: .waiting,
                    updatedAt: now,
                    sourceApp: "codex",
                    responseRequirement: .needsApproval,
                    summary: "需要执行命令权限"
                )
            ],
            resolvedState: .waiting,
            language: .zhHans
        )

        #expect(presentation.activityCards[0].responseRequirement == .needsApproval)
    }

    private func snapshot(
        _ id: String,
        _ title: String,
        _ state: NormalizedPetState,
        _ date: Date,
        command: String?
    ) -> NormalizedSessionSnapshot {
        NormalizedSessionSnapshot(
            id: id,
            title: title,
            state: state,
            updatedAt: date,
            activeCommand: command
        )
    }
}
