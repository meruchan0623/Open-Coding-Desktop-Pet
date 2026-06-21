# Coding Agent 桌宠扩展状态设计

## 用户目标

桌宠需要让用户一眼知道 Coding Agent 正在做什么、为什么在动、是否需要用户处理，以及当前工作是否处于高风险状态。它不应该只是播放 `running / waiting / failed` 三五个动画，而应该把 Codex 输出、终端命令、项目语言和素材状态归一成用户能理解的短提示。

本轮用户已明确授权跳过审批等待，因此该设计直接作为实现依据。

## 推荐路线

采用“语义活动 -> 展示摘要 -> 动画状态”的路线：

1. `CodexStatusAdapter` 和 `ShellIntegrationAdapter` 继续只采集事实。
2. `CommandClassifier` 识别测试、构建、安装、lint、git、部署、远程、危险命令等活动。
3. 新增展示层模型，把多个会话聚合成一个 `PetStatusPresentation`。
4. `AppController` 只把展示结果喂给 overlay 气泡、设置诊断和动画引擎。
5. 资产能力通过 recipe、prompt library 和 `petctl` 继续保持离线本地导入，不绑定某个第三方视频模型。

## 状态与提示

新增语义活动覆盖：

- `editing`：正在写代码或改文件。
- `runningCommand`：普通命令执行中。
- `installing`：安装依赖。
- `building`：编译或打包。
- `testing`：运行测试。
- `linting`：代码检查或格式检查。
- `debugging`：连续失败后的排查。
- `gitReviewing`：diff、status、commit、PR review。
- `shipping`：push、release、deploy、publish。
- `remoteRisk`：SSH、删除、数据库、集群、force push、terraform 等高风险动作。
- `blocked`：等待用户、权限、登录或外部系统。
- `success`：测试/构建/任务通过后的短反馈。

展示层需要输出：

- 短标题：例如“正在跑测试”“等待你确认”“发现高风险命令”。
- 明细：命令摘要、线程标题、项目语言、工具名。
- 严重级别：`normal / notice / warning / critical`。
- 建议动作：例如“看一眼终端输出”“确认是否要继续”“可以 Review 了”。
- 会话计数：多任务并行时显示“2 个运行中，1 个等待”。

## 动画策略

视觉状态继续保持有限集合，避免资源包必须为每个语义活动都做一套动画：

- `idle`：无近期活动。
- `running`：普通执行、编辑、安装、构建、测试、lint、git、shipping。
- `waiting`：等待用户或 blocked。
- `failed`：失败、重复失败、高风险关键警告。
- `review`：Review 或可交付状态。
- `jumping`：成功反馈。
- `waving`：点击、启动、轻提示。
- `draggingLeft / draggingRight`：拖动。

素材包可以选择新增语义别名，例如 `testing`、`building`、`remote-risk`，但首版用 fallback 映射即可。

## 设置界面

设置页应补充用户可理解的开关和诊断：

- 是否显示状态气泡。
- 气泡是否显示命令摘要。
- 是否启用高风险命令提醒。
- 是否启用 shell 事件文件读取。
- Codex Home、宠物包、语言、轮询间隔。
- 最近状态摘要与多会话计数。
- 可复制的 shell hook 安装命令和 `petctl` 导入示例。

本轮先实现模型、文案、诊断和 prompt/recipe，不强行重做完整设置 UI 布局。

## 素材辅助能力

项目内提供 provider-neutral 提示词模板，目标是让用户把任意第三方图文生视频模型产物变成本软件能用的循环动画：

- 首帧/末帧提示词：同一 canonical pose，纯绿色背景。
- 视频提示词：锁定镜头、无阴影、无文字、首尾一致、动作幅度可控。
- 状态动作库：idle、running、waiting、failed、review、testing、building、shipping、remoteRisk、success。
- 导入命令：`petctl import-video --state <state> --input <video> --package <package>`。
- 质量要求：帧数、fps、alpha、绿幕溢色、循环接缝。

## 验证

最小验证：

- `swift test` 覆盖命令分类、展示摘要、状态聚合、素材 recipe 默认状态。
- `swift build` 验证 AppKit/SwiftPM 编译。
- 如果本机 Xcode license 或工具链阻塞，需要记录具体命令输出，不能声称通过。
