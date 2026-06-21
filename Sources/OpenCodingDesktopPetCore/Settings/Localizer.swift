import Foundation

public enum Localizer {
    public static func text(_ key: Key, language: AppLanguage) -> String {
        switch language {
        case .zhHans:
            return zhHans[key] ?? en[key] ?? key.rawValue
        case .en:
            return en[key] ?? key.rawValue
        }
    }

    public enum Key: String, CaseIterable, Sendable {
        case showPet
        case hidePet
        case showTaskPanel
        case hideTaskPanel
        case openSettings
        case reloadCodexState
        case reloadPetPackage
        case resetPetSize
        case resetWindowLayout
        case restoreHiddenStatusCards
        case statusMenuCurrentStatus
        case quit
        case settingsTitle
        case settingsOverview
        case settingsAppearance
        case settingsCodexConnection
        case settingsPetsAndAssets
        case assetPromptStudio
        case assetPromptStudioSubtitle
        case settingsDiagnostics
        case settingsOverviewSubtitle
        case promptTarget
        case atlasImageSequence
        case loopingVideo
        case copyAtlasPrompt
        case copyVideoPrompt
        case promptLanguage
        case promptState
        case characterDescription
        case styleGuide
        case backgroundColor
        case outputCanvas
        case negativePrompt
        case fieldGuides
        case animationStatePromptGuides
        case promptTargetDetail
        case promptLanguageDetail
        case promptStateDetail
        case characterDescriptionDetail
        case styleGuideDetail
        case backgroundColorDetail
        case outputCanvasDetail
        case negativePromptDetail
        case fillChineseMockPrompt
        case currentPet
        case connection
        case connectionHealthy
        case connectionNeedsAttention
        case recentActivity
        case commonActions
        case appearanceSubtitle
        case codexConnectionSubtitle
        case petsAndAssetsSubtitle
        case diagnosticsSubtitle
        case chooseFolder
        case copyDiagnostics
        case copyCurrentStatus
        case automaticPetDescription
        case clickThroughWarning
        case invalidPollInterval
        case pathNotSet
        case noActivity
        case noActiveTask
        case recentActivityEmpty
        case rawDiagnostics
        case sourcePaths
        case petStatusLoadable
        case petStatusCompatible
        case petStatusBroken
        case alwaysOnTopDetail
        case lockAspectRatioDetail
        case showStatusBubbleDetail
        case showResizeHandleDetail
        case enableShellIntegrationDetail
        case apply
        case seconds
        case language
        case unavailableValue
        case diagnosticCodexHome
        case diagnosticPackage
        case diagnosticSnapshots
        case diagnosticState
        case diagnosticDatabase
        case diagnosticRollout
        case diagnosticRepository
        case diagnosticPrompt
        case general
        case codexHome
        case selectedPet
        case window
        case alwaysOnTop
        case clickThrough
        case lockAspectRatio
        case showStatusBubble
        case statusBubblePlacement
        case statusBubbleTop
        case statusBubbleLeft
        case statusBubbleBottom
        case petHorizontalAlignment
        case petAlignLeft
        case petAlignRight
        case showResizeHandle
        case liveStatusPanelSize
        case liveStatusPanelSizeDetail
        case animationContentScale
        case animationContentScaleDetail
        case copySelectedPrompt
        case selectedPromptPreview
        case animationStateSettings
        case saveStateManifest
        case enableShellIntegration
        case copyShellHookCommand
        case copyAssetRecipeCommand
        case copyAssetRecipeJSON
        case copyPromptTemplate
        case copyPromptPack
        case openPromptTemplates
        case importPetPackage
        case assetTools
        case promptPreview
        case reloadStatus
        case currentActivity
        case workflowShortcuts
        case pollInterval
        case diagnostics
        case noPetSelection
        case idle
        case running
        case waiting
        case failed
        case review
        case unavailable
        case highRiskCommand
        case runningTests
        case building
        case installing
        case linting
        case shipping
        case success
    }

    private static let zhHans: [Key: String] = [
        .showPet: "显示桌宠",
        .hidePet: "隐藏桌宠",
        .showTaskPanel: "显示任务面板",
        .hideTaskPanel: "隐藏任务面板",
        .openSettings: "设置",
        .reloadCodexState: "重载 Codex 状态",
        .reloadPetPackage: "重载宠物包",
        .resetPetSize: "重置桌宠大小",
        .resetWindowLayout: "重置窗口布局",
        .restoreHiddenStatusCards: "恢复隐藏的状态卡片",
        .statusMenuCurrentStatus: "当前状态",
        .quit: "退出 Open Coding Desktop Pet",
        .settingsTitle: "Codex 桌宠设置",
        .settingsOverview: "概览",
        .settingsAppearance: "外观与窗口",
        .settingsCodexConnection: "Codex 连接",
        .settingsPetsAndAssets: "宠物与素材",
        .settingsDiagnostics: "诊断",
        .settingsOverviewSubtitle: "当前状态、连接健康和最常用操作。",
        .assetPromptStudio: "素材提示词工作台",
        .assetPromptStudioSubtitle: "管理 Atlas 与循环视频提示词、字段规范和动画状态设置。",
        .promptTarget: "提示词用途",
        .atlasImageSequence: "Atlas 图片串",
        .loopingVideo: "循环视频",
        .promptLanguage: "提示词语言",
        .promptState: "动画状态",
        .characterDescription: "角色描述",
        .styleGuide: "风格引导",
        .backgroundColor: "背景键色",
        .outputCanvas: "画布与构图",
        .negativePrompt: "负面约束",
        .fieldGuides: "字段引导",
        .animationStatePromptGuides: "动画状态提示词参考",
        .promptTargetDetail: "选择当前要生成给哪类模型使用的提示词：Atlas 图片串用于图集/帧序列，循环视频用于视频生成模型。",
        .promptLanguageDetail: "控制生成出来的提示词文本语言，不影响设置界面的显示语言。",
        .promptStateDetail: "选择本次要生成的单个动画状态；预览和复制会把通用设定、该状态动作和目标约束拼成一条提示词。",
        .characterDescriptionDetail: "固定角色身份和外观锚点，每个状态都会复用这段描述来保持角色一致。",
        .styleGuideDetail: "描述画风、材质、比例和小尺寸可读性，帮助模型稳定生成同一套素材。",
        .backgroundColorDetail: "用于绿幕抠像的 6 位十六进制颜色；默认 00FF00。",
        .outputCanvasDetail: "描述画布比例、角色位置和安全边距，避免生成结果裁切身体或偏离中心。",
        .negativePromptDetail: "列出必须避免的元素，用来减少文字、水印、复杂背景、阴影和多余肢体。",
        .fillChineseMockPrompt: "填入中文 Mock",
        .currentPet: "当前宠物",
        .connection: "连接",
        .connectionHealthy: "连接正常",
        .connectionNeedsAttention: "需要检查连接",
        .recentActivity: "最近活动",
        .commonActions: "常用操作",
        .appearanceSubtitle: "控制桌宠在桌面上的显示、交互和提示方式。",
        .codexConnectionSubtitle: "配置 Codex 数据源、语言、终端事件和刷新频率。",
        .petsAndAssetsSubtitle: "选择桌宠包，复制或打开素材生成所需的配置和提示词。",
        .diagnosticsSubtitle: "用于排障的原始状态、数据库、rollout 和 workflow 信息。",
        .chooseFolder: "选择文件夹",
        .copyDiagnostics: "复制诊断",
        .copyCurrentStatus: "复制当前状态",
        .automaticPetDescription: "未手动选择宠物，将使用可用的默认宠物。",
        .clickThroughWarning: "开启后桌宠不再接收鼠标点击，需要从菜单栏回到设置。",
        .invalidPollInterval: "请输入大于 0 的轮询秒数。",
        .pathNotSet: "未设置",
        .noActivity: "暂无活动",
        .noActiveTask: "没有正在运行的任务",
        .recentActivityEmpty: "暂无近期任务。开始使用 Codex 后，这里会显示最近活动。",
        .rawDiagnostics: "原始诊断",
        .sourcePaths: "数据来源",
        .petStatusLoadable: "可加载",
        .petStatusCompatible: "兼容",
        .petStatusBroken: "不可用",
        .alwaysOnTopDetail: "让桌宠保持在普通窗口上方。",
        .lockAspectRatioDetail: "缩放时保持截图式任务面板比例。",
        .showStatusBubbleDetail: "显示顶部任务卡片、折叠按钮和宠物状态摘要。",
        .showResizeHandleDetail: "显示右下角圆形缩放控件，方便调整大小。",
        .enableShellIntegrationDetail: "读取终端 Hook 事件，让桌宠能识别真实命令阶段。",
        .apply: "应用",
        .seconds: "秒",
        .language: "语言",
        .unavailableValue: "n/a",
        .diagnosticCodexHome: "Codex Home",
        .diagnosticPackage: "宠物包",
        .diagnosticSnapshots: "快照",
        .diagnosticState: "状态",
        .diagnosticDatabase: "数据库",
        .diagnosticRollout: "Rollout",
        .diagnosticRepository: "仓库",
        .diagnosticPrompt: "提示词",
        .general: "通用",
        .codexHome: "Codex Home",
        .selectedPet: "宠物",
        .window: "窗口",
        .alwaysOnTop: "置顶显示",
        .clickThrough: "点击穿透",
        .lockAspectRatio: "锁定 586:630 面板比例",
        .showStatusBubble: "显示任务面板",
        .statusBubblePlacement: "面板位置",
        .statusBubbleTop: "头顶",
        .statusBubbleLeft: "左边",
        .statusBubbleBottom: "下方",
        .petHorizontalAlignment: "动画人物对齐",
        .petAlignLeft: "左对齐",
        .petAlignRight: "右对齐",
        .showResizeHandle: "显示缩放手柄",
        .liveStatusPanelSize: "实时状态浮窗大小",
        .liveStatusPanelSizeDetail: "调整任务卡片、按钮和文字的整体尺寸。",
        .animationContentScale: "动画内容缩放",
        .animationContentScaleDetail: "放大宠物动画内容，收紧 Atlas、视频和帧序列的透明边距。",
        .copySelectedPrompt: "复制当前提示词",
        .copyAtlasPrompt: "复制 Atlas 提示词",
        .copyVideoPrompt: "复制视频提示词",
        .selectedPromptPreview: "当前提示词预览",
        .animationStateSettings: "动画状态设置",
        .saveStateManifest: "保存状态配置",
        .enableShellIntegration: "读取终端事件",
        .copyShellHookCommand: "复制终端 Hook 安装命令",
        .copyAssetRecipeCommand: "复制素材配方命令",
        .copyAssetRecipeJSON: "复制素材配置 JSON",
        .copyPromptTemplate: "复制提示词模板",
        .copyPromptPack: "复制完整提示词包",
        .openPromptTemplates: "打开素材提示词模板",
        .importPetPackage: "导入 Codex Pet 配置",
        .assetTools: "素材与提示词",
        .promptPreview: "提示词预览",
        .reloadStatus: "重载状态",
        .currentActivity: "当前活动",
        .workflowShortcuts: "快捷命令",
        .pollInterval: "轮询间隔",
        .diagnostics: "诊断",
        .noPetSelection: "自动选择",
        .idle: "空闲",
        .running: "正在运行命令",
        .waiting: "等待授权或输入",
        .failed: "任务失败",
        .review: "准备 Review",
        .unavailable: "Codex 状态不可用",
        .highRiskCommand: "发现高风险命令",
        .runningTests: "正在跑测试",
        .building: "正在构建",
        .installing: "正在安装依赖",
        .linting: "正在检查代码",
        .shipping: "正在发布或推送",
        .success: "执行成功"
    ]

    private static let en: [Key: String] = [
        .showPet: "Show Pet",
        .hidePet: "Hide Pet",
        .showTaskPanel: "Show Task Panel",
        .hideTaskPanel: "Hide Task Panel",
        .openSettings: "Open Settings",
        .reloadCodexState: "Reload Codex State",
        .reloadPetPackage: "Reload Pet Package",
        .resetPetSize: "Reset Pet Size",
        .resetWindowLayout: "Reset Window Layout",
        .restoreHiddenStatusCards: "Restore Hidden Status Cards",
        .statusMenuCurrentStatus: "Current Status",
        .quit: "Quit Open Coding Desktop Pet",
        .settingsTitle: "Codex Pet Settings",
        .settingsOverview: "Overview",
        .settingsAppearance: "Appearance & Window",
        .settingsCodexConnection: "Codex Connection",
        .settingsPetsAndAssets: "Pets & Assets",
        .settingsDiagnostics: "Diagnostics",
        .settingsOverviewSubtitle: "Current status, connection health, and frequent actions.",
        .assetPromptStudio: "Asset Prompt Studio",
        .assetPromptStudioSubtitle: "Manage atlas and looping video prompts, prompt fields, and animation state settings.",
        .promptTarget: "Prompt Target",
        .atlasImageSequence: "Atlas Image Sequence",
        .loopingVideo: "Looping Video",
        .promptLanguage: "Prompt Language",
        .promptState: "Animation State",
        .characterDescription: "Character Description",
        .styleGuide: "Style Guide",
        .backgroundColor: "Background Color Key",
        .outputCanvas: "Canvas & Composition",
        .negativePrompt: "Negative Prompt",
        .fieldGuides: "Field Guides",
        .animationStatePromptGuides: "Animation State Prompt Guides",
        .promptTargetDetail: "Choose which model path this prompt is for: atlas image sequences for frame assets, or looping video prompts for video models.",
        .promptLanguageDetail: "Controls the language of generated prompt text without changing the settings UI language.",
        .promptStateDetail: "Choose the single animation state to generate now; preview and copy compose the shared setup, that state's motion, and target constraints into one prompt.",
        .characterDescriptionDetail: "Defines the stable character identity and visual anchor reused across every animation state.",
        .styleGuideDetail: "Describes visual style, material, proportions, and small-size readability for consistent assets.",
        .backgroundColorDetail: "Six-digit chroma-key color used for green-screen removal. The default is 00FF00.",
        .outputCanvasDetail: "Describes aspect ratio, character placement, and safe margins to avoid cropped or off-center output.",
        .negativePromptDetail: "Lists elements the model must avoid, such as text, watermarks, complex backgrounds, shadows, and extra limbs.",
        .fillChineseMockPrompt: "Fill Chinese Mock",
        .currentPet: "Current Pet",
        .connection: "Connection",
        .connectionHealthy: "Connection Healthy",
        .connectionNeedsAttention: "Connection Needs Attention",
        .recentActivity: "Recent Activity",
        .commonActions: "Common Actions",
        .appearanceSubtitle: "Control how the pet appears, responds, and explains itself on the desktop.",
        .codexConnectionSubtitle: "Configure Codex source, language, terminal events, and refresh frequency.",
        .petsAndAssetsSubtitle: "Choose a pet package and copy or open asset generation prompts.",
        .diagnosticsSubtitle: "Raw state, database, rollout, and workflow information for troubleshooting.",
        .chooseFolder: "Choose Folder",
        .copyDiagnostics: "Copy Diagnostics",
        .copyCurrentStatus: "Copy Current Status",
        .automaticPetDescription: "No pet is manually selected. The app will use the available default pet.",
        .clickThroughWarning: "When enabled, the pet ignores mouse clicks. Use the menu bar to return to settings.",
        .invalidPollInterval: "Enter a polling interval greater than 0 seconds.",
        .pathNotSet: "Not Set",
        .noActivity: "No Activity",
        .noActiveTask: "No task is running",
        .recentActivityEmpty: "No recent tasks yet. Codex activity will appear here when it starts.",
        .rawDiagnostics: "Raw Diagnostics",
        .sourcePaths: "Source Paths",
        .petStatusLoadable: "Loadable",
        .petStatusCompatible: "Compatible",
        .petStatusBroken: "Unavailable",
        .alwaysOnTopDetail: "Keep the pet above normal windows.",
        .lockAspectRatioDetail: "Preserve the screenshot-style task panel ratio while resizing.",
        .showStatusBubbleDetail: "Show task cards, the collapse control, and the pet status summary.",
        .showResizeHandleDetail: "Show the round resize control for easier adjustment.",
        .enableShellIntegrationDetail: "Read shell hook events so the pet can identify command phases.",
        .apply: "Apply",
        .seconds: "seconds",
        .language: "Language",
        .unavailableValue: "n/a",
        .diagnosticCodexHome: "Codex Home",
        .diagnosticPackage: "Package",
        .diagnosticSnapshots: "Snapshots",
        .diagnosticState: "State",
        .diagnosticDatabase: "Database",
        .diagnosticRollout: "Rollout",
        .diagnosticRepository: "Repository",
        .diagnosticPrompt: "Prompt",
        .general: "General",
        .codexHome: "Codex Home",
        .selectedPet: "Pet",
        .window: "Window",
        .alwaysOnTop: "Always on Top",
        .clickThrough: "Click Through",
        .lockAspectRatio: "Lock 586:630 Panel Ratio",
        .showStatusBubble: "Show Task Panel",
        .statusBubblePlacement: "Panel Position",
        .statusBubbleTop: "Top",
        .statusBubbleLeft: "Left",
        .statusBubbleBottom: "Bottom",
        .petHorizontalAlignment: "Character Alignment",
        .petAlignLeft: "Left",
        .petAlignRight: "Right",
        .showResizeHandle: "Show Resize Handle",
        .liveStatusPanelSize: "Live Status Panel Size",
        .liveStatusPanelSizeDetail: "Adjust the overall size of task cards, controls, and text.",
        .animationContentScale: "Animation Content Scale",
        .animationContentScaleDetail: "Scale pet animation content inside its current bounds to reduce transparent margins.",
        .copySelectedPrompt: "Copy Selected Prompt",
        .copyAtlasPrompt: "Copy Atlas Prompt",
        .copyVideoPrompt: "Copy Video Prompt",
        .selectedPromptPreview: "Selected Prompt Preview",
        .animationStateSettings: "Animation State Settings",
        .saveStateManifest: "Save State Manifest",
        .enableShellIntegration: "Read Terminal Events",
        .copyShellHookCommand: "Copy Shell Hook Command",
        .copyAssetRecipeCommand: "Copy Asset Recipe Command",
        .copyAssetRecipeJSON: "Copy Asset Recipe JSON",
        .copyPromptTemplate: "Copy Prompt Template",
        .copyPromptPack: "Copy Prompt Pack",
        .openPromptTemplates: "Open Prompt Templates",
        .importPetPackage: "Import Codex Pet Config",
        .assetTools: "Assets and Prompts",
        .promptPreview: "Prompt Preview",
        .reloadStatus: "Reload Status",
        .currentActivity: "Current Activity",
        .workflowShortcuts: "Workflow Shortcuts",
        .pollInterval: "Poll Interval",
        .diagnostics: "Diagnostics",
        .noPetSelection: "Auto Select",
        .idle: "Idle",
        .running: "Running Command",
        .waiting: "Waiting for Approval or Input",
        .failed: "Task Failed",
        .review: "Ready for Review",
        .unavailable: "Codex Status Unavailable",
        .highRiskCommand: "High-Risk Command Detected",
        .runningTests: "Running Tests",
        .building: "Building",
        .installing: "Installing Dependencies",
        .linting: "Checking Code",
        .shipping: "Shipping",
        .success: "Command Succeeded"
    ]
}
