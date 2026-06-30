import Foundation

public enum PetStatusSeverity: String, Codable, Equatable, Sendable {
    case normal
    case notice
    case warning
    case critical

    public var bubbleStyle: PetStatusBubbleStyle {
        switch self {
        case .normal:
            return PetStatusBubbleStyle(
                backgroundHex: "#1F2328",
                borderHex: "#5E6773",
                titleHex: "#FFFFFF",
                detailHex: "#C9D1D9"
            )
        case .notice:
            return PetStatusBubbleStyle(
                backgroundHex: "#123F35",
                borderHex: "#2DA44E",
                titleHex: "#EAF8EF",
                detailHex: "#B7E4C7"
            )
        case .warning:
            return PetStatusBubbleStyle(
                backgroundHex: "#4A3400",
                borderHex: "#D29922",
                titleHex: "#FFF3CD",
                detailHex: "#F2CC60"
            )
        case .critical:
            return PetStatusBubbleStyle(
                backgroundHex: "#4A151A",
                borderHex: "#F85149",
                titleHex: "#FFE3E1",
                detailHex: "#FFB4AE"
            )
        }
    }
}

public struct PetStatusBubbleStyle: Codable, Equatable, Sendable {
    public var backgroundHex: String
    public var borderHex: String
    public var titleHex: String
    public var detailHex: String

    public init(
        backgroundHex: String,
        borderHex: String,
        titleHex: String,
        detailHex: String
    ) {
        self.backgroundHex = backgroundHex
        self.borderHex = borderHex
        self.titleHex = titleHex
        self.detailHex = detailHex
    }
}

public enum PetActivityCardStatusKind: String, Codable, Equatable, Sendable {
    case idle
    case loading
    case complete
    case warning
    case critical
}

public struct PetStatusPresentation: Equatable, Sendable {
    public var visualState: NormalizedPetState
    public var semanticActivity: SemanticActivity?
    public var title: String
    public var detail: String?
    public var bannerTitle: String
    public var bannerDetail: String?
    public var isLoading: Bool
    public var severity: PetStatusSeverity
    public var suggestedAction: String?
    public var sessionCount: Int
    public var runningCount: Int
    public var waitingCount: Int
    public var failedCount: Int
    public var activityCards: [PetActivityCard]

    public init(
        visualState: NormalizedPetState,
        semanticActivity: SemanticActivity? = nil,
        title: String,
        detail: String? = nil,
        bannerTitle: String? = nil,
        bannerDetail: String? = nil,
        isLoading: Bool = false,
        severity: PetStatusSeverity = .normal,
        suggestedAction: String? = nil,
        sessionCount: Int = 0,
        runningCount: Int = 0,
        waitingCount: Int = 0,
        failedCount: Int = 0,
        activityCards: [PetActivityCard] = []
    ) {
        self.visualState = visualState
        self.semanticActivity = semanticActivity
        self.title = title
        self.detail = detail
        self.bannerTitle = bannerTitle ?? title
        self.bannerDetail = bannerDetail
        self.isLoading = isLoading
        self.severity = severity
        self.suggestedAction = suggestedAction
        self.sessionCount = sessionCount
        self.runningCount = runningCount
        self.waitingCount = waitingCount
        self.failedCount = failedCount
        self.activityCards = activityCards
    }
}

public struct PetActivityCard: Equatable, Sendable {
    public var id: String
    public var title: String
    public var state: NormalizedPetState
    public var sourceApp: String
    public var detail: String?
    public var activeLanguage: String?
    public var responseRequirement: UserResponseRequirement
    public var severity: PetStatusSeverity
    public var updatedAt: Date
    public var statusKind: PetActivityCardStatusKind
    public var dismissalKey: String

    public var isLoading: Bool {
        statusKind == .loading
    }

    public var isComplete: Bool {
        statusKind == .complete
    }

    public init(
        id: String,
        title: String,
        state: NormalizedPetState,
        sourceApp: String,
        detail: String? = nil,
        activeLanguage: String? = nil,
        responseRequirement: UserResponseRequirement = .none,
        severity: PetStatusSeverity,
        updatedAt: Date,
        statusKind: PetActivityCardStatusKind = .idle,
        dismissalKey: String? = nil
    ) {
        self.id = id
        self.title = title
        self.state = state
        self.sourceApp = sourceApp
        self.detail = detail
        self.activeLanguage = activeLanguage
        self.responseRequirement = responseRequirement
        self.severity = severity
        self.updatedAt = updatedAt
        self.statusKind = statusKind
        self.dismissalKey = dismissalKey ?? id
    }
}

public struct PetStatusPresenter {
    public struct PetActivityFreshnessPolicy: Equatable, Sendable {
        public var runningActivityWindow: TimeInterval
        public var completedVisibleDuration: TimeInterval
        public var staleTerminalResultAge: TimeInterval

        public init(
            runningActivityWindow: TimeInterval = 180,
            completedVisibleDuration: TimeInterval = 5,
            staleTerminalResultAge: TimeInterval = 30 * 60
        ) {
            self.runningActivityWindow = runningActivityWindow
            self.completedVisibleDuration = completedVisibleDuration
            self.staleTerminalResultAge = staleTerminalResultAge
        }
    }

    private let classifier: CommandClassifier
    private let nowProvider: @Sendable () -> Date
    private let freshnessPolicy: PetActivityFreshnessPolicy

    public init(
        classifier: CommandClassifier = CommandClassifier(),
        nowProvider: @escaping @Sendable () -> Date = Date.init,
        freshnessPolicy: PetActivityFreshnessPolicy = PetActivityFreshnessPolicy()
    ) {
        self.classifier = classifier
        self.nowProvider = nowProvider
        self.freshnessPolicy = freshnessPolicy
    }

    public func presentation(
        snapshots: [NormalizedSessionSnapshot],
        resolvedState: NormalizedPetState,
        language: AppLanguage
    ) -> PetStatusPresentation {
        let now = nowProvider()
        let activeSnapshots = snapshots.filter { snapshot in
            isDisplayRelevant(snapshot, now: now)
        }
        let effectiveResolvedState: NormalizedPetState = activeSnapshots.isEmpty ? .idle : resolvedState
        let focus = focusSnapshot(from: activeSnapshots, resolvedState: effectiveResolvedState)
        let semanticActivity = semanticActivity(for: focus)
        let counts = countsByState(activeSnapshots)
        let detail = detailText(for: focus, activeSnapshots: activeSnapshots, language: language)
        let title = titleText(
            state: effectiveResolvedState,
            activity: semanticActivity,
            activeLanguage: focus?.activeLanguage,
            counts: counts,
            language: language
        )
        let severity = severity(for: effectiveResolvedState, activity: semanticActivity)
        let cards = activityCards(from: activeSnapshots, language: language)

        return PetStatusPresentation(
            visualState: effectiveResolvedState,
            semanticActivity: semanticActivity,
            title: title,
            detail: detail,
            bannerTitle: bannerTitle(focus: focus, fallback: title),
            bannerDetail: bannerDetail(
                focus: focus,
                detail: detail,
                activity: semanticActivity,
                activeLanguage: focus?.activeLanguage,
                language: language
            ),
            isLoading: isLoading(state: effectiveResolvedState),
            severity: severity,
            suggestedAction: suggestedAction(
                state: effectiveResolvedState,
                activity: semanticActivity,
                responseRequirement: focus?.responseRequirement ?? .none,
                language: language
            ),
            sessionCount: activeSnapshots.count,
            runningCount: counts.running,
            waitingCount: counts.waiting,
            failedCount: counts.failed,
            activityCards: cards
        )
    }

    public func presentation(
        action: PetAction,
        language: AppLanguage
    ) -> PetStatusPresentation {
        PetStatusPresentation(
            visualState: action.visualState,
            semanticActivity: action.semanticActivity,
            title: titleText(
                state: action.visualState,
                activity: action.semanticActivity,
                activeLanguage: nil,
                counts: (running: 0, waiting: 0, failed: 0),
                language: language
            ),
            detail: sanitized(action.message),
            bannerDetail: compactText(sanitized(action.message), limit: 10),
            isLoading: isLoading(state: action.visualState),
            severity: severity(for: action.visualState, activity: action.semanticActivity),
            suggestedAction: suggestedAction(
                state: action.visualState,
                activity: action.semanticActivity,
                responseRequirement: .none,
                language: language
            ),
            activityCards: []
        )
    }

    public func dashboardText(
        snapshots: [NormalizedSessionSnapshot],
        resolvedState: NormalizedPetState,
        language: AppLanguage
    ) -> String {
        let presentation = presentation(
            snapshots: snapshots,
            resolvedState: resolvedState,
            language: language
        )
        var lines = [
            presentation.title,
            presentation.suggestedAction.map { "Action: \($0)" }
        ].compactMap { $0 }

        for card in presentation.activityCards {
            let languageText = card.activeLanguage
                .flatMap { CodingLanguage(rawValue: $0)?.displayName(language: language) }
            let detailParts = [card.sourceApp, languageText, card.detail]
                .compactMap { $0 }
                .filter { !$0.isEmpty }
            lines.append("- [\(card.severity.rawValue)] \(card.title) / \(card.state.rawValue)")
            if !detailParts.isEmpty {
                lines.append("  \(detailParts.joined(separator: " · "))")
            }
        }

        return lines.joined(separator: "\n")
    }

    private func focusSnapshot(
        from snapshots: [NormalizedSessionSnapshot],
        resolvedState: NormalizedPetState
    ) -> NormalizedSessionSnapshot? {
        snapshots
            .filter { $0.state == resolvedState || resolvedState == .idle }
            .max { lhs, rhs in
                if lhs.state.priority != rhs.state.priority {
                    return lhs.state.priority < rhs.state.priority
                }
                return lhs.updatedAt < rhs.updatedAt
            }
            ?? snapshots.max { lhs, rhs in
                if lhs.state.priority != rhs.state.priority {
                    return lhs.state.priority < rhs.state.priority
                }
                return lhs.updatedAt < rhs.updatedAt
            }
    }

    private func semanticActivity(for snapshot: NormalizedSessionSnapshot?) -> SemanticActivity? {
        guard let snapshot else { return nil }
        if let command = snapshot.activeCommand, !command.isEmpty {
            return classifier.classify(command)
        }
        if snapshot.activeLanguage != nil, snapshot.state == .running {
            return .editing
        }
        switch snapshot.state {
        case .idle:
            return nil
        case .waiting:
            return .blocked
        case .failed:
            return .debugging
        case .review:
            return .gitReviewing
        case .jumping:
            return .success
        default:
            return .runningCommand
        }
    }

    private func countsByState(_ snapshots: [NormalizedSessionSnapshot]) -> (running: Int, waiting: Int, failed: Int) {
        (
            running: snapshots.filter { $0.state == .running || $0.state == .review }.count,
            waiting: snapshots.filter { $0.state == .waiting }.count,
            failed: snapshots.filter { $0.state == .failed }.count
        )
    }

    private func activityCards(
        from snapshots: [NormalizedSessionSnapshot],
        language: AppLanguage
    ) -> [PetActivityCard] {
        let sortedSnapshots = snapshots
            .sorted { lhs, rhs in
                if lhs.state.priority != rhs.state.priority {
                    return lhs.state.priority > rhs.state.priority
                }
                return lhs.updatedAt > rhs.updatedAt
            }

        return sortedSnapshots.prefix(6).map { snapshot in
                let activity = semanticActivity(for: snapshot)
                let detail = detailText(for: snapshot, activeSnapshots: [snapshot], language: language)
                let cardSeverity = severity(for: snapshot.state, activity: activity)
                return PetActivityCard(
                    id: snapshot.id,
                    title: cardTitle(for: snapshot, activity: activity, language: language),
                    state: snapshot.state,
                    sourceApp: snapshot.sourceApp,
                    detail: detail,
                    activeLanguage: snapshot.activeLanguage,
                    responseRequirement: snapshot.responseRequirement,
                    severity: cardSeverity,
                    updatedAt: snapshot.updatedAt,
                    statusKind: cardStatusKind(state: snapshot.state, severity: cardSeverity),
                    dismissalKey: snapshot.dismissalKey
                )
            }
    }

    private func isStaleTerminalResult(_ snapshot: NormalizedSessionSnapshot) -> Bool {
        guard isTerminalSnapshot(snapshot) else {
            return false
        }
        return !isDisplayRelevant(snapshot, now: nowProvider())
    }

    private func isDisplayRelevant(_ snapshot: NormalizedSessionSnapshot, now: Date) -> Bool {
        let age = now.timeIntervalSince(snapshot.updatedAt)
        switch snapshot.state {
        case .idle:
            return false
        case .running:
            return isTerminalSnapshot(snapshot)
                ? age <= freshnessPolicy.staleTerminalResultAge
                : age <= freshnessPolicy.runningActivityWindow
        case .jumping, .waving:
            if isTerminalSnapshot(snapshot) {
                return age <= freshnessPolicy.staleTerminalResultAge
            }
            return age <= freshnessPolicy.completedVisibleDuration
        case .waiting, .failed:
            if isTerminalSnapshot(snapshot) {
                return age <= freshnessPolicy.staleTerminalResultAge
            }
            return true
        case .review:
            return age <= freshnessPolicy.runningActivityWindow
        case .draggingLeft, .draggingRight:
            return true
        }
    }

    private func cardTitle(
        for snapshot: NormalizedSessionSnapshot,
        activity: SemanticActivity?,
        language: AppLanguage
    ) -> String {
        if isTerminalSnapshot(snapshot) {
            return terminalCardTitle(
                state: snapshot.state,
                activity: activity,
                language: language
            )
        }

        if snapshot.sourceApp == "codex" || snapshot.sourceApp == "claude-code",
           !snapshot.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return snapshot.title
        }

        if !snapshot.title.isEmpty {
            return snapshot.title
        }
        return Localizer.text(localizerKey(for: snapshot.state), language: language)
    }

    private func isNoisyAgentTitle(_ title: String, sourceApp: String) -> Bool {
        guard sourceApp == "codex" || sourceApp == "claude-code" else {
            return false
        }

        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else {
            return false
        }

        if trimmedTitle.count > 24 {
            return true
        }

        let noisyPrefixes = [
            "看一下",
            "帮我",
            "执行计划",
            "My request for Codex:",
            "# Files mentioned"
        ]
        return noisyPrefixes.contains { trimmedTitle.hasPrefix($0) }
    }

    /// Claude Code-specific activity detail text.
    private func claudeCodeActivityDetail(
        for snapshot: NormalizedSessionSnapshot,
        language: AppLanguage
    ) -> String {
        if let tool = snapshot.activeTool {
            switch language {
            case .zhHans:
                return "Claude 正在 \(claudeToolVerb(tool))"
            case .en:
                return "Claude is \(claudeToolVerbEN(tool))"
            }
        }

        switch snapshot.state {
        case .failed:
            return language == .zhHans ? "Claude Code 任务需要处理" : "Claude Code task needs attention"
        case .jumping:
            return language == .zhHans ? "Claude Code 任务完成" : "Claude Code task completed"
        case .waiting:
            return language == .zhHans ? "等待你确认" : "Waiting for confirmation"
        case .review:
            return language == .zhHans ? "计划模式" : "Plan mode"
        default:
            return language == .zhHans ? "正在处理 Claude Code 任务" : "Handling Claude Code task"
        }
    }

    private func claudeToolVerb(_ tool: String) -> String {
        switch tool {
        case "Bash": return "执行命令"
        case "Read": return "读取文件"
        case "Write": return "写入文件"
        case "Edit": return "编辑文件"
        case "Agent": return "运行子代理"
        case "Grep": return "搜索代码"
        case "Glob": return "查找文件"
        case "WebSearch": return "搜索网络"
        case "WebFetch": return "获取网页"
        case "TaskCreate", "TaskUpdate": return "管理任务"
        case "Skill": return "调用技能"
        case "AskUserQuestion": return "询问用户"
        default: return "使用 \(tool)"
        }
    }

    private func claudeToolVerbEN(_ tool: String) -> String {
        switch tool {
        case "Bash": return "running commands"
        case "Read": return "reading files"
        case "Write": return "writing files"
        case "Edit": return "editing files"
        case "Agent": return "running a subagent"
        case "Grep": return "searching code"
        case "Glob": return "finding files"
        case "WebSearch": return "searching the web"
        case "WebFetch": return "fetching URLs"
        case "TaskCreate", "TaskUpdate": return "managing tasks"
        case "Skill": return "using a skill"
        case "AskUserQuestion": return "asking a question"
        default: return "using \(tool)"
        }
    }

    private func codexActivityDetail(
        for snapshot: NormalizedSessionSnapshot,
        language: AppLanguage
    ) -> String {
        let context = [
            snapshot.lastPlaintextOutput,
            snapshot.summary,
            snapshot.title
        ]
            .compactMap { $0 }
            .joined(separator: " ")
            .lowercased()

        switch language {
        case .zhHans:
            if context.contains("界面") || context.contains("截图") || context.contains("ui") {
                return "正在验证界面"
            }
            if context.contains("测试") || context.contains("验证") || context.contains("test") {
                return "正在验证改动"
            }
            if context.contains("计划") || context.contains("文档") || context.contains("readme") || context.contains("feature") {
                return "正在整理计划"
            }
            if context.contains("修复") || context.contains("改进") || context.contains("完善") || context.contains("实现") {
                return "正在完善功能"
            }

            switch snapshot.state {
            case .failed:
                return "Codex 任务需要处理"
            case .jumping:
                return "Codex 任务完成"
            case .waiting:
                return "等待你确认"
            default:
                return "正在处理 Codex 任务"
            }

        case .en:
            if context.contains("interface") || context.contains("screenshot") || context.contains("ui") {
                return "Verifying interface"
            }
            if context.contains("test") || context.contains("verify") {
                return "Verifying changes"
            }
            if context.contains("plan") || context.contains("doc") || context.contains("readme") || context.contains("feature") {
                return "Organizing plan"
            }
            if context.contains("fix") || context.contains("improve") || context.contains("implement") {
                return "Improving feature"
            }

            switch snapshot.state {
            case .failed:
                return "Codex task needs attention"
            case .jumping:
                return "Codex task completed"
            case .waiting:
                return "Waiting for confirmation"
            default:
                return "Handling Codex task"
            }
        }
    }

    private func isTerminalSnapshot(_ snapshot: NormalizedSessionSnapshot) -> Bool {
        snapshot.sourceApp == "terminal"
            || snapshot.activeTool == "shell"
            || snapshot.title.lowercased().hasPrefix("terminal ")
    }

    private func terminalCardTitle(
        state: NormalizedPetState,
        activity: SemanticActivity?,
        language: AppLanguage
    ) -> String {
        switch language {
        case .zhHans:
            switch state {
            case .failed:
                switch activity {
                case .testing:
                    return "测试失败"
                case .building:
                    return "构建失败"
                case .linting:
                    return "代码检查失败"
                case .installing:
                    return "依赖安装失败"
                case .shipping:
                    return "发布失败"
                default:
                    return "终端排错"
                }
            case .jumping:
                return "终端命令完成"
            case .running:
                switch activity {
                case .testing:
                    return "正在运行测试"
                case .building:
                    return "正在构建"
                case .linting:
                    return "正在检查代码"
                case .installing:
                    return "正在安装依赖"
                case .shipping:
                    return "正在发布"
                default:
                    return "终端命令运行中"
                }
            case .waiting:
                return "终端等待确认"
            default:
                return "终端任务"
            }

        case .en:
            switch state {
            case .failed:
                switch activity {
                case .testing:
                    return "Tests failed"
                case .building:
                    return "Build failed"
                case .linting:
                    return "Code check failed"
                case .installing:
                    return "Dependency install failed"
                case .shipping:
                    return "Release failed"
                default:
                    return "Terminal debugging"
                }
            case .jumping:
                return "Terminal command completed"
            case .running:
                switch activity {
                case .testing:
                    return "Running tests"
                case .building:
                    return "Building"
                case .linting:
                    return "Checking code"
                case .installing:
                    return "Installing dependencies"
                case .shipping:
                    return "Publishing"
                default:
                    return "Terminal command running"
                }
            case .waiting:
                return "Terminal waiting"
            default:
                return "Terminal task"
            }
        }
    }

    private func detailText(
        for focus: NormalizedSessionSnapshot?,
        activeSnapshots: [NormalizedSessionSnapshot],
        language: AppLanguage
    ) -> String? {
        guard let focus else {
            return nil
        }

        if activeSnapshots.count > 1 {
            return "\(activeSnapshots.count) sessions: \(focus.title)"
        }

        if focus.sourceApp == "codex" || focus.sourceApp == "claude-code" {
            if let output = focus.lastPlaintextOutput, !output.isEmpty {
                return sanitized(output)
            }
        }

        if let command = focus.activeCommand, !command.isEmpty {
            let activity = classifier.classify(command)
            return commandDetailText(
                activity: activity,
                state: focus.state,
                language: language
            ) ?? sanitized(command)
        }
        if let output = focus.lastPlaintextOutput, !output.isEmpty {
            return sanitized(output)
        }
        if (focus.sourceApp == "codex" || focus.sourceApp == "claude-code"),
           (focus.responseRequirement != .none || focus.state == .waiting || focus.activeLanguage != nil),
           let summary = focus.summary,
           !summary.isEmpty {
            return sanitized(summary)
        }
        if focus.sourceApp == "codex" {
            return codexActivityDetail(for: focus, language: language)
        }
        if focus.sourceApp == "claude-code" {
            return claudeCodeActivityDetail(for: focus, language: language)
        }
        if let summary = focus.summary, !summary.isEmpty {
            return sanitized(summary)
        }
        return focus.title.isEmpty ? nil : focus.title
    }

    private func codexCardDetail(
        for snapshot: NormalizedSessionSnapshot,
        language: AppLanguage
    ) -> String? {
        let context = [
            snapshot.lastPlaintextOutput,
            snapshot.summary,
            snapshot.title
        ]
            .compactMap { $0 }
            .joined(separator: " ")
            .lowercased()

        switch language {
        case .zhHans:
            if context.contains("computer use")
                || context.contains("真实界面")
                || context.contains("截图")
                || context.contains("界面") {
                return "正在检查真实界面"
            }
            if context.contains("swift test")
                || context.contains("测试")
                || context.contains("test run") {
                if context.contains("通过") || context.contains("passed") {
                    return "测试已通过"
                }
                return "正在验证测试结果"
            }
            if context.contains("构建") || context.contains("build") {
                return "正在验证构建结果"
            }
            if context.contains("计划") || context.contains("文档") {
                return "正在整理实施记录"
            }
            return nil

        case .en:
            if context.contains("computer use")
                || context.contains("screenshot")
                || context.contains("interface")
                || context.contains("ui") {
                return "Checking the live interface"
            }
            if context.contains("swift test")
                || context.contains("test run")
                || context.contains("tests") {
                if context.contains("passed") {
                    return "Tests passed"
                }
                return "Verifying test results"
            }
            if context.contains("build") {
                return "Verifying build result"
            }
            if context.contains("plan") || context.contains("docs") {
                return "Updating implementation notes"
            }
            return nil
        }
    }

    private func commandDetailText(
        activity: SemanticActivity,
        state: NormalizedPetState,
        language: AppLanguage
    ) -> String? {
        switch language {
        case .zhHans:
            if state == .jumping {
                switch activity {
                case .testing:
                    return "测试已通过"
                case .building:
                    return "构建已完成"
                case .installing:
                    return "依赖已安装"
                case .linting:
                    return "代码检查已通过"
                case .gitReviewing:
                    return "Git 操作已完成"
                case .shipping:
                    return "发布或推送已完成"
                default:
                    return "终端命令已完成"
                }
            }

            if state == .failed {
                switch activity {
                case .testing:
                    return "终端命令失败：测试未通过"
                case .building:
                    return "终端命令失败：构建未通过"
                case .installing:
                    return "终端命令失败：依赖安装失败"
                case .linting:
                    return "终端命令失败：代码检查未通过"
                case .shipping:
                    return "终端命令失败：发布未完成"
                case .gitReviewing:
                    return "终端命令失败：Git 操作未完成"
                case .remoteRisk:
                    return "高风险命令被标记，请先确认"
                default:
                    return "终端命令失败"
                }
            }

            switch activity {
            case .testing:
                return "正在运行测试"
            case .building:
                return "正在构建应用"
            case .installing:
                return "正在安装依赖"
            case .linting:
                return "正在检查代码质量"
            case .gitReviewing:
                return "正在查看 Git 变更"
            case .shipping:
                return "正在发布或推送"
            case .remoteRisk:
                return "检测到高风险命令"
            case .runningCommand:
                return nil
            default:
                return nil
            }

        case .en:
            if state == .jumping {
                switch activity {
                case .testing:
                    return "Tests passed"
                case .building:
                    return "Build completed"
                case .installing:
                    return "Dependencies installed"
                case .linting:
                    return "Code check passed"
                case .gitReviewing:
                    return "Git operation completed"
                case .shipping:
                    return "Release or push completed"
                default:
                    return "Terminal command completed"
                }
            }

            if state == .failed {
                switch activity {
                case .testing:
                    return "Terminal command failed: tests did not pass"
                case .building:
                    return "Terminal command failed: build did not pass"
                case .installing:
                    return "Terminal command failed: dependency install failed"
                case .linting:
                    return "Terminal command failed: code check did not pass"
                case .shipping:
                    return "Terminal command failed: release did not finish"
                case .gitReviewing:
                    return "Terminal command failed: Git operation did not finish"
                case .remoteRisk:
                    return "High-risk command flagged for confirmation"
                default:
                    return "Terminal command failed"
                }
            }

            switch activity {
            case .testing:
                return "Running tests"
            case .building:
                return "Building the app"
            case .installing:
                return "Installing dependencies"
            case .linting:
                return "Checking code quality"
            case .gitReviewing:
                return "Reviewing Git changes"
            case .shipping:
                return "Publishing or pushing"
            case .remoteRisk:
                return "High-risk command detected"
            case .runningCommand:
                return nil
            default:
                return nil
            }
        }
    }

    private func bannerTitle(focus: NormalizedSessionSnapshot?, fallback: String) -> String {
        guard let focus, !focus.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return fallback
        }
        return sanitized(focus.title) ?? fallback
    }

    private func bannerDetail(
        focus: NormalizedSessionSnapshot?,
        detail: String?,
        activity: SemanticActivity?,
        activeLanguage: String?,
        language: AppLanguage
    ) -> String? {
        if let codexProgress = codexProgressText(focus: focus, language: language) {
            return codexProgress
        }

        if let semantic = compactSemanticText(
            activity: activity,
            activeLanguage: activeLanguage,
            state: focus?.state,
            language: language
        ) {
            return semantic
        }

        let raw = focus?.summary ?? detail ?? focus?.activeCommand
        return compactText(sanitized(raw), limit: 10)
    }

    private func codexProgressText(focus: NormalizedSessionSnapshot?, language: AppLanguage) -> String? {
        guard let focus else { return nil }
        let output = compactSentence(sanitized(focus.lastPlaintextOutput), limit: 22)
        let tool = compactToolSummary(focus: focus, language: language)
        let parts = [output, tool].compactMap { $0 }.filter { !$0.isEmpty }
        guard !parts.isEmpty else { return nil }
        return parts.joined(separator: " | ")
    }

    private func compactToolSummary(focus: NormalizedSessionSnapshot, language: AppLanguage) -> String? {
        let raw = focus.lastToolCallSummary
            ?? focus.activeCommand.map { command in
                if let tool = focus.activeTool {
                    return "\(tool): \(command)"
                }
                return command
            }
            ?? focus.activeTool
        guard let raw = sanitized(raw), !raw.isEmpty else {
            return nil
        }
        let label = language == .zhHans ? "工具" : "Tool"
        return "\(label): \(compactSentence(raw, limit: 28) ?? raw)"
    }

    private func titleText(
        state: NormalizedPetState,
        activity: SemanticActivity?,
        activeLanguage: String?,
        counts: (running: Int, waiting: Int, failed: Int),
        language: AppLanguage
    ) -> String {
        if counts.waiting > 0 || counts.failed > 0 {
            switch language {
            case .zhHans:
                return "\(counts.running) 个运行中，\(counts.waiting) 个等待，\(counts.failed) 个失败"
            case .en:
                return "\(counts.running) running, \(counts.waiting) waiting, \(counts.failed) failed"
            }
        }

        switch language {
        case .zhHans:
            return zhTitle(state: state, activity: activity, activeLanguage: activeLanguage)
        case .en:
            return enTitle(state: state, activity: activity, activeLanguage: activeLanguage)
        }
    }

    private func zhTitle(
        state: NormalizedPetState,
        activity: SemanticActivity?,
        activeLanguage: String?
    ) -> String {
        switch activity {
        case .testing:
            return "正在跑测试"
        case .building:
            return "正在构建"
        case .installing:
            return "正在安装依赖"
        case .linting:
            return "正在检查代码"
        case .gitReviewing:
            return state == .review ? "准备 Review" : "正在查看 Git 变更"
        case .shipping:
            return "正在发布或推送"
        case .remoteRisk:
            return "发现高风险命令"
        case .blocked:
            return "等待你确认"
        case .debugging:
            return "正在排查失败"
        case .success:
            return "执行成功"
        case .editing:
            return "正在写 \(displayName(for: activeLanguage, language: .zhHans))"
        case .runningCommand:
            return "正在运行命令"
        case nil:
            return Localizer.text(localizerKey(for: state), language: .zhHans)
        }
    }

    private func enTitle(
        state: NormalizedPetState,
        activity: SemanticActivity?,
        activeLanguage: String?
    ) -> String {
        switch activity {
        case .testing:
            return "Running tests"
        case .building:
            return "Building"
        case .installing:
            return "Installing dependencies"
        case .linting:
            return "Checking code"
        case .gitReviewing:
            return state == .review ? "Ready for review" : "Reviewing Git changes"
        case .shipping:
            return "Shipping"
        case .remoteRisk:
            return "High-risk command detected"
        case .blocked:
            return "Waiting for you"
        case .debugging:
            return "Debugging failure"
        case .success:
            return "Command succeeded"
        case .editing:
            return "Editing \(displayName(for: activeLanguage, language: .en))"
        case .runningCommand:
            return "Running command"
        case nil:
            return Localizer.text(localizerKey(for: state), language: .en)
        }
    }

    private func localizerKey(for state: NormalizedPetState) -> Localizer.Key {
        switch state {
        case .idle:
            return .idle
        case .running:
            return .running
        case .waiting:
            return .waiting
        case .failed:
            return .failed
        case .review:
            return .review
        case .waving, .jumping, .draggingLeft, .draggingRight:
            return .running
        }
    }

    private func displayName(for activeLanguage: String?, language: AppLanguage) -> String {
        guard let activeLanguage,
              let codingLanguage = CodingLanguage(rawValue: activeLanguage)
        else {
            return language == .zhHans ? "代码" : "code"
        }
        return codingLanguage.displayName(language: language)
    }

    private func severity(for state: NormalizedPetState, activity: SemanticActivity?) -> PetStatusSeverity {
        if activity == .remoteRisk {
            return .critical
        }
        switch state {
        case .failed:
            return .critical
        case .waiting:
            return .warning
        case .review, .jumping:
            return .notice
        default:
            return .normal
        }
    }

    private func cardStatusKind(state: NormalizedPetState, severity: PetStatusSeverity) -> PetActivityCardStatusKind {
        if severity == .critical {
            return .critical
        }
        if severity == .warning {
            return .warning
        }

        switch state {
        case .running, .waiting, .review:
            return .loading
        case .jumping:
            return .complete
        case .idle, .waving, .draggingLeft, .draggingRight:
            return .idle
        case .failed:
            return .critical
        }
    }

    private func isLoading(state: NormalizedPetState) -> Bool {
        switch state {
        case .running, .waiting, .review:
            return true
        default:
            return false
        }
    }

    private func compactSemanticText(
        activity: SemanticActivity?,
        activeLanguage: String?,
        state: NormalizedPetState?,
        language: AppLanguage
    ) -> String? {
        switch language {
        case .zhHans:
            switch activity {
            case .testing:
                return "跑测试"
            case .building:
                return "构建中"
            case .installing:
                return "装依赖"
            case .linting:
                return "查代码"
            case .gitReviewing:
                return state == .review ? "等Review" : "看变更"
            case .shipping:
                return "发布中"
            case .remoteRisk:
                return "高风险"
            case .blocked:
                return "等确认"
            case .debugging:
                return "看错误"
            case .success:
                return "已完成"
            case .editing:
                return compactText("写\(displayName(for: activeLanguage, language: .zhHans))", limit: 10)
            case .runningCommand:
                return nil
            case nil:
                return nil
            }
        case .en:
            switch activity {
            case .testing:
                return "Testing"
            case .building:
                return "Building"
            case .installing:
                return "Installing"
            case .linting:
                return "Linting"
            case .gitReviewing:
                return state == .review ? "Review" : "Diff"
            case .shipping:
                return "Shipping"
            case .remoteRisk:
                return "Risk"
            case .blocked:
                return "Waiting"
            case .debugging:
                return "Debugging"
            case .success:
                return "Done"
            case .editing:
                return compactText("Edit \(displayName(for: activeLanguage, language: .en))", limit: 10)
            case .runningCommand:
                return nil
            case nil:
                return nil
            }
        }
    }

    private func compactText(_ text: String?, limit: Int) -> String? {
        guard let text else { return nil }
        let cleaned = text
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return nil }

        let withoutPunctuation = cleaned
            .replacingOccurrences(of: #"["'`*_#>\[\]{}()]"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"(?i)\b(cd|swift run|swift|npm|pnpm|yarn|python|pytest)\b"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let candidate = withoutPunctuation.isEmpty ? cleaned : withoutPunctuation
        let compacted = candidate.replacingOccurrences(of: " ", with: "")
        guard !compacted.isEmpty else { return nil }
        if compacted.count <= limit {
            return compacted
        }
        return String(compacted.prefix(limit))
    }

    private func compactSentence(_ text: String?, limit: Int) -> String? {
        guard let text else { return nil }
        let cleaned = text
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return nil }
        if cleaned.count <= limit {
            return cleaned
        }
        return String(cleaned.prefix(limit)) + "…"
    }

    private func suggestedAction(
        state: NormalizedPetState,
        activity: SemanticActivity?,
        responseRequirement: UserResponseRequirement,
        language: AppLanguage
    ) -> String? {
        switch language {
        case .zhHans:
            if activity == .remoteRisk {
                return "执行前请确认目标环境和命令参数"
            }
            switch state {
            case .waiting:
                return responseRequirement != .none ? "回到 Codex 或终端处理确认" : nil
            case .failed:
                return "查看最近错误输出"
            case .review:
                return "检查 diff 或准备提交"
            case .jumping:
                return "可以继续下一步"
            default:
                return nil
            }
        case .en:
            if activity == .remoteRisk {
                return "Confirm the target environment and command arguments"
            }
            switch state {
            case .waiting:
                return responseRequirement != .none ? "Return to Codex or Terminal to respond" : nil
            case .failed:
                return "Check the latest error output"
            case .review:
                return "Review the diff or prepare a commit"
            case .jumping:
                return "Ready for the next step"
            default:
                return nil
            }
        }
    }

    private func sanitized(_ text: String?) -> String? {
        guard let text, !text.isEmpty else { return nil }
        var redacted = text.replacingOccurrences(
            of: #"(?i)\b(token|password|secret|api[-_]?key)=\S+"#,
            with: "$1=<redacted>",
            options: .regularExpression
        )
        redacted = redacted.replacingOccurrences(
            of: #"(?i)(--(?:token|password|secret|api[-_]?key))(?:=|\s+)\S+"#,
            with: "$1 <redacted>",
            options: .regularExpression
        )
        return redacted
    }
}
