# CourseMate 开发进度

> 按 `CourseMate_TRAE_Implementation_Pack.md` 的分阶段纪律维护本文件。每个阶段完成后更新「已完成 / 未完成 / 测试结果 / 风险」。

## 阶段总览

| 阶段 | 内容 | 状态 |
|---|---|---|
| Gate 0 | 环境检查（Xcode / Simulator） | 已完成 |
| 前驱准备 | 目录骨架、文档、Git 仓库初始化 | 已完成 |
| Prompt 1 | 项目骨架与规格文档（Xcode 工程、SwiftUI 骨架） | 已完成 |
| Prompt 2 | PDF 资料库与本地索引 | 已完成 |
| Prompt 3 | 检索服务与 AI 答疑（先 Mock，后 Remote） | 已完成 |
| Prompt 4 | 智能练习、判分与薄弱点 | 已完成 |
| Prompt 5 | 语音朗读与交互完善 | 已完成 |
| Prompt 6 | 持久化、异常处理与完整回归 | 已完成 |
| Prompt 7 | 演示版本与课程提交材料 | 已完成 |

## Gate 0 环境检查记录

- Xcode：27.2（Build 27B52），Developer 目录 `/Applications/Xcode.app/Contents/Developer`
- macOS：27.2.1（Build 26B131）
- 可用 iOS Simulator Runtime：iOS 17.4、iOS 18.0、iOS 18.1、iOS 26.1、iOS 27.2
- 可用 iPhone 模拟器：iPhone 15 Pro / 15 / 15 Plus / 15 Pro Max、iPhone 16 / 16 Pro / 16 Plus / 16 Pro Max、iPhone SE (3rd generation) 等
- 结论：环境满足要求，可进入业务开发前准备

## 目录结构

```text
CourseMate/
├── CourseMate/                 # iOS 客户端源码根（由 CourseMate.xcodeproj 同步纳入）
│   ├── App/                    # CourseMateApp.swift、AppContainer.swift
│   ├── Models/                 # Course / StudyMaterial / ChatMessage / QuizAttempt
│   │   └── DTO/                # TextChunk / QuizQuestion 等 DTO
│   ├── Services/               # PDFTextExtractor / MaterialIndexer / KeywordRetriever / AIService / SpeechService / APIClient
│   ├── ViewModels/             # Course / Tutor / Quiz / StudyReport ViewModel
│   ├── Views/                  # Home / Materials / Tutor / Quiz / Report / Settings
│   └── Resources/SampleCourse/ # 示例课程 PDF（ComputerNetworksSample.pdf）
├── CourseMateTests/            # XCTest 目标（PDF 索引 / KeywordRetriever / APIClient 等测试）
├── TestSamples/计算机网络讲义/  # 用户提供的 8 份测试讲义 PDF（第 01–08 章，共 238 页，均可提取文字）
├── backend/                    # FastAPI 后端
│   ├── app/                    # main.py config.py schemas.py
│   │   ├── routers/            # health.py chat.py quizzes.py
│   │   └── services/           # llm_client.py prompt_builder.py
│   ├── tests/
│   ├── .env.example
│   └── .gitignore
├── docs/                       # PROGRESS / ARCHITECTURE / TEST_REPORT / DEMO_SCRIPT / AI_USAGE
├── .gitignore
└── CourseMate_TRAE_Implementation_Pack.md
```

## 当前状态（Prompt 7 演示版本与课程提交材料）

### 已完成

- 演示材料：新增 `docs/DEMO_SCRIPT.md`（运行环境、`.env`、演示前准备、3 分钟逐屏脚本、异常回退、速查顺序）、`docs/TEST_REPORT.md`（实际执行命令与结果、T01–T18、风险）、`docs/ARCHITECTURE.md`（客户端 / 后端 / RAG / 持久化 / AI 边界）、`docs/AI_USAGE.md`（AI 使用位置、Mock 与真实差异、密钥管理、限制）
- 离线演示：演示模式全部走本地 `MockAIService`，不发起网络请求；索引、检索、判分、统计均在本机完成；已实测停止本地后端后演示模式仍可生成 3 道固定题库题目；设置页健康检查失败不影响演示模式
- 真实 AI 演示：本地 FastAPI + `backend/.env` 配置 DeepSeek；`/health` 返回 `providerConfigured: true`；真实答疑、按章出题、选项打乱均已实测
- 界面与交互完善：统一学术蓝视觉（`AppTheme`）、复习记录评分环与薄弱点卡片、资料库卡片与状态、PDF 页码进度条、答疑气泡与来源行、练习章节选择与结果卡
- 练习题改为按章节出题：章节列表来自 8 份讲义，出题仅检索所选章节（`QuizTopic.materialID`），可跳转查看本章资料；演示模式仅第 06 章有固定题库，其他章节明确提示切换真实 AI
- 修复：来源页码跳转回到第 1 页（`PDFKitView` 初始定位校验与重试）、薄弱点复习检索不命中（预填问题去掉填充词，避免覆盖率被稀释）、AI 回答裸露 Markdown 星号（客户端行内渲染 + 后端纯文本提示词）、复习记录空状态误跳出题页
- 验证：iOS XCTest 65/65 通过；后端 pytest 42/42 通过；改版后实测首页、资料库（8 份 / 238 页）、答疑来源跳转（24/43）、按章出题、复习记录（67 分、2 个薄弱点）、薄弱点针对性复习命中对应页码
- 录屏：已完成真实运行录屏（约 1 分 46 秒，1206 × 2622）；完整 3 分钟脚本已写入 `DEMO_SCRIPT.md`，可按脚本补录

### 修改文件

- 新增：`docs/DEMO_SCRIPT.md`、`docs/TEST_REPORT.md`、`docs/ARCHITECTURE.md`、`docs/AI_USAGE.md`、`CourseMate/Views/Components/AppTheme.swift`、`CourseMate/Views/Components/MarkdownText.swift`、`CourseMateTests/QuizTopicTests.swift`、`CourseMateTests/MarkdownTextTests.swift`
- 修改：`CourseMate/Views/` 下首页、课程详情、资料库、PDF 阅读器、答疑、练习、复习记录、设置；`CourseMate/App/MainTabView.swift`、`CourseMateApp.swift`；`CourseMate/Models/QuizTopic.swift`；`CourseMate/ViewModels/QuizViewModel.swift`；`CourseMate/Services/MockAIService.swift`、`AIService.swift`；`CourseMate/Views/Materials/PDFKitView.swift`；`backend/app/services/llm_service.py`

### 未完成 / 待人工确认

- 录屏时长约 1 分 46 秒，短于 3 分钟脚本；如需完整版需补录「资料外问题」与「离线演示模式」片段
- 未做物理断网（关闭 Wi-Fi）下的整链路录屏复测；已通过停止本地后端验证演示模式出题不依赖网络
- TTS 未做录音回放听音确认；`AVAudioSession` 仍有主线程激活警告
- UI 改版后未重新执行 T04/T05/T07/T08/T09/T11/T14/T15/T18 的完整手工流程（逻辑未改，部分由单测覆盖）

## 当前状态（Prompt 6 持久化、异常处理与完整回归）

### 已完成

- 全量审计：逐项检查全部 Swift 源码、XCTest、FastAPI 后端与 `docs/PROGRESS.md`；未删除任何测试、未放宽断言
- SwiftData 持久化：`Course` / `StudyMaterial` / `ChatMessage` / `QuizAttempt` 均由磁盘 `ModelContainer` 持久化；新增 `PersistenceTests` 写入四类模型后销毁并重建容器，验证标题、页码、来源列表、测验答题记录与薄弱点完整恢复；模拟器结束进程重启后课程、对话、测验记录保留
- 文件存储：导入 PDF 复制到 `Application Support/Materials/<UUID>.pdf`，按页索引 JSON 写入 `Application Support/Indexes/<UUID>.json`；模拟器沙盒实测全新安装生成 8 个预置 PDF + 8 个索引 JSON，导入测试 PDF 后增加对应 PDF 与 JSON，空白 / 损坏 PDF 保留 PDF 但不生成索引
- 删除与导入反馈：资料列表新增左滑删除，`MaterialLibraryViewModel.deleteMaterial` 同步清理 PDF 与索引 JSON，文件删除失败时保留资料并显示“删除资料失败：…”；导入失败提示“导入 PDF 失败：…”，保存失败会删除已复制文件并回滚插入；清除学习记录成功 / 失败均有提示
- 空白 / 损坏 PDF：`PDFTextExtractor` 对 0 字节与损坏文件抛出 `unreadablePDF`（新增 0 字节单测）；导入后标记“索引失败”并显示“无法读取该 PDF 文件，文件可能已损坏或不是有效的 PDF。”或“未提取到可搜索文字，该 PDF 可能是扫描版或空文档。”；`PDFReaderView` 新增文件检查状态，缺失 / 无法打开 / 空文档分别给出说明，不再显示空白页或崩溃
- AI 异常处理与重试：沿用 `APIClient` 对超时、连接失败、非 2xx 错误信封与 JSON 解码失败的处理；真实模式失败仅显示错误与“重试”按钮，不写入伪造回答、不静默回退演示模式；`TutorViewModel.retryLastFailedPrompt` 复用原问题与历史，不重复写入用户消息；`FeedbackBanner` 支持可选操作按钮，答疑与练习错误横幅均提供重试
- AI 模式切换：新增 `TutorViewModelTests` 以 Spy 服务断言演示模式调用 Mock、真实模式调用 Remote；设置页模式徽章与当前模式文案显式标注，切换后真实 / 演示链路与 `/health` 检测正常
- 防重复发送 / 提交：`TutorViewModel` 等待服务期间拒绝重复发送（新增并发阻塞测试验证仅 1 条用户消息与 1 次模型调用）；`QuizViewModel` 的 `hasSubmitted` 防重复提交；模拟器快速连续点击发送仅产生 1 条用户消息与 1 条回答
- 语音与页面切换：朗读开始 / 停止状态切换、返回上一页自动停止已在模拟器实测；沿用 `AppContainer.speechService` 共享实例
- 结构整理：抽取 `CourseMaterialProvider` 统一资料索引与检索，`TutorViewModel` / `QuizViewModel` 不再重复实现；抽取 `AIModeBadge` 统一首页 / 答疑 / 练习 / 设置的模式徽章；首页“最近学习 / 最近测验”改为读取真实 `ChatMessage` 与 `QuizAttempt`，清除记录后正确恢复为“尚未开始 / 暂无记录”
- 后端异常路径：沿用 42 项 pytest，覆盖缺配置 503、模型失败 502、非法输出 502、不足资料 422、错误信封不泄露密钥等

### 修改文件

- 新增：`CourseMate/Services/CourseMaterialProvider.swift`、`CourseMate/Views/Components/AIModeBadge.swift`、`CourseMateTests/TutorViewModelTests.swift`、`CourseMateTests/PersistenceTests.swift`
- 修改：`CourseMate/ViewModels/TutorViewModel.swift`、`CourseMate/ViewModels/QuizViewModel.swift`、`CourseMate/ViewModels/MaterialLibraryViewModel.swift`、`CourseMate/Views/Tutor/TutorChatView.swift`、`CourseMate/Views/Quiz/QuizView.swift`、`CourseMate/Views/Home/CourseHomeView.swift`、`CourseMate/Views/Materials/MaterialLibraryView.swift`、`CourseMate/Views/Materials/PDFReaderView.swift`、`CourseMate/Views/Components/FeedbackBanner.swift`、`CourseMate/Views/Settings/SettingsView.swift`、`CourseMateTests/MaterialLibraryViewModelTests.swift`、`CourseMateTests/PDFTextExtractorTests.swift`、`docs/PROGRESS.md`

### 未完成 / 待人工确认

- TTS 仍未进行录音回放听音确认（仅验证状态切换与页面切换停止）；`AVAudioSession` 主线程同步激活的系统警告保留
- 模拟器回归中的自由文本提问使用英文问题（通过英文键盘按键输入）验证；中文输入与固定建议问题已在“针对该知识点复习”预填链路中验证
- 模拟器当前保留 3 份 T04 / T05 测试导入资料（`T04导入测试`、`空白无文本`、`损坏文件`），不影响仓库与预置 8 份讲义

### 本阶段验证结果

- 后端：`cd backend && .venv/bin/python -m pytest -q` → **42 passed，0 failed**
- iOS XCTest：`xcodebuild test -project CourseMate.xcodeproj -scheme CourseMate ... -only-testing:CourseMateTests` → **TEST SUCCEEDED，58/58 通过，0 failed**
  - 原有 47 项全部通过；新增 11 项：`TutorViewModelTests` 4 项（模式路由、失败重试不重复用户消息、并发重复发送拦截、资料外问题无来源）、`PersistenceTests` 2 项（四类模型跨容器重开恢复、AppPaths 位于 Application Support）、`MaterialLibraryViewModelTests` 4 项（损坏 PDF、缺失文件、删除成功、删除失败保留资料并提示）、`PDFTextExtractorTests` 1 项（空文件）
  - 套件分布：APIClient 6 / KeywordRetriever 11 / MaterialIndexer 6 / MaterialLibraryViewModel 6 / PDFTextExtractor 6 / Persistence 2 / QuizGrader 9 / QuizViewModel 5 / SpeechService 3 / TutorViewModel 4
- Simulator（iPhone 18 Pro / iOS 27.2）：T01–T18 逐项实测 **全部 PASS**，无 FAIL / BLOCKED；失败项复现步骤：无

#### T01–T18 回归结果

| 编号 | 场景 | 结果 | 实测证据 |
|---|---|---|---|
| T01 | 首次启动 | PASS | 卸载重装后打开显示“计算机网络”示例课程、演示模式徽章、统计“尚未开始 / 暂无记录”，非空白页 |
| T02 | 课程资料 | PASS | 全新安装自动播种 8 份预置讲义，索引后均显示“可检索”及页数 14/18/31/43/52/43/25/12 |
| T03 | PDF 阅读 | PASS | 打开第 01 章显示“第 1 / 14 页”，点“下一页”变为“第 2 / 14 页”，页面正常渲染 |
| T04 | PDF 导入 | PASS | 通过系统文件选择器从“我的 iPhone > Downloads”导入 `T04导入测试.pdf`，列表显示“可检索、14 页”；沙盒 Materials 新增 PDF、Indexes 新增 JSON |
| T05 | 空 PDF / 无文本 PDF | PASS | 导入 `空白无文本.pdf` 显示“索引失败、2 页”及扫描版 / 空文档提示；导入 `损坏文件.pdf` 显示“索引失败、页数待解析”及损坏提示；打开损坏文件阅读器显示“无法打开 PDF 文件”，空白 PDF 可打开“第 1 / 2 页”，均不崩溃 |
| T06 | 资料内问题 | PASS | 演示模式问 “Slow start congestion window” 返回慢启动回答及真实页码《第06章 传输层》19 / 22 / 23 页；点击来源跳转阅读器定位“第 19 / 43 页”；真实模式问 “Slow start window” 返回 DeepSeek 基于 23 / 24 页的回答 |
| T07 | 资料外问题 | PASS | 演示模式问 “Quantum mechanics” 返回固定回答“当前课程资料没有提供足够依据…”，无伪造来源；单测断言不调用 AI 且 sources 为空 |
| T08 | 重复发送 | PASS | 慢响应期间连续点击“发送”，仅新增 1 条用户消息与 1 条回答；单测并发发送仅 1 次模型调用 |
| T09 | 网络中断 | PASS | 停止 FastAPI 后真实模式发送 “Flow control”，显示“网络请求失败：无法连接到本地后端服务…”与“重试”按钮、界面可操作；重启后端点击“重试”成功返回基于第 04 / 06 / 05 章页码的回答，无重复用户消息 |
| T10 | 生成测验 | PASS | 演示模式生成 3 道 4 选项单选题；真实模式（DeepSeek）选中 TCP 慢启动生成 3 道结构合法、选项语义完整的单选题 |
| T11 | 判分 | PASS | 模拟器第 1 题选错、第 2 / 3 题选对提交，显示“测验完成 67 分，答对 2 / 3 题”，逐题显示回答正确 / 错误、你的选择、正确答案、解析与知识点；9 项 QuizGrader 单测覆盖 |
| T12 | 薄弱点 | PASS | 提交后“需要复习 Slow Start”；复习记录显示测验次数 3 次、平均正确率 67%、Slow Start（最近一次答错，累计答错 3 次 / 共 9 题） |
| T13 | 针对复习 | PASS | 点击“针对该知识点复习”跳转 AI 答疑并预填问题，点击发送返回带第 06 章 3 / 19 / 24 页来源的回答 |
| T14 | 语音朗读 | PASS | 点击“朗读总结”变为“停止朗读总结”，再点恢复；朗读中返回上一页再进入，按钮恢复“朗读总结”，确认切页已停止 |
| T15 | 持久化 | PASS | 结束进程重启后，首页最近学习时间与 67 分成绩、AI 答疑历史回答及来源、复习记录 3 次测验均保留；PersistenceTests 覆盖跨容器恢复 |
| T16 | 演示模式 | PASS | 首页 / 答疑 / 练习 / 设置均显示“演示模式”标签及说明，回答使用固定样例；设置页可切换回演示模式 |
| T17 | 真实模式 | PASS | 设置显示“当前 AI 模式：真实 AI”、/health 显示“可连接 · 模型参数已配置”；真实模式完成答疑与出题，并显示实际引用的讲义页码；失败时不静默回退 |
| T18 | 清除记录 | PASS | 点击“清除本地学习记录”弹出二次确认；点“取消”后 3 次测验记录仍在；点“确认清除”显示“已清除对话消息与测验记录。”，复习记录变为“暂无学习记录”、答疑历史清空、首页恢复“尚未开始 / 暂无记录”，资料 PDF / 索引与 AI 模式不受影响 |

### 风险与备注

- 语音朗读仍未听音确认；`AVAudioSession` 主线程警告未处理（不影响功能）
- 模拟器自由文本输入受工具键盘输入方式限制，回归使用英文问题；实际 App 支持中文输入（T13 预填问题已验证）
- 本地真实 API 测试仍依赖 `backend/.env` 中的 DeepSeek 密钥与后台 FastAPI 进程；公用电脑清理约定不变（用户表示“今天就到这里”时删除本地密钥并停止后端）
- 模拟器当前已恢复为演示模式；保留的 3 份测试导入资料可在 App 内左滑删除

## Prompt 5 记录（语音朗读与交互完善）

### 已完成

- 语音服务 `SpeechService`：基于 `AVFoundation` 的 `AVSpeechSynthesizer` 实现本地 TTS，使用中文语音 `zh-CN`；不请求麦克风权限、不做语音输入
  - 支持开始 / 停止；重复点击同一内容停止朗读；点击另一条内容会先停止当前朗读再开始新朗读
  - 无文本时停止朗读并提示“暂无可朗读的文本。”
  - 朗读完成后通过 `AVSpeechSynthesizerDelegate` 复位状态；统一通过 `AppContainer.speechService` 共享实例管理
- AI 答疑朗读：`TutorChatView` 每条 AI 回答下方新增“朗读总结 / 停止朗读”按钮；发送新问题、离开页面时自动停止朗读；语音错误使用统一提示条
- 测验解析朗读：`QuizView` 提交后的每题解析区域新增“朗读解析 / 停止朗读”按钮，朗读内容包含知识点、题目、作答结果、正确答案与解析；重新生成 / 再练一次 / 离开页面时自动停止
- 统一提示组件 `FeedbackBanner`：TutorChatView 与 QuizView 的错误提示、语音提示统一为一致样式，支持关闭与长文本换行
- `SettingsView` 交互完善：
  - 强化当前 AI 模式标识（模式徽章 + 当前模式文案 + 无障碍标签）
  - 新增后端服务状态检测：调用 `GET /health` 显示“可连接 · 模型参数已配置 / 未配置 LLM 参数 / 无法连接”及“重新检测”按钮
  - 新增“清除本地学习记录”：带二次确认弹窗，仅清除 `ChatMessage` 与 `QuizAttempt`，不影响课程资料、PDF 与 AI 模式设置，并展示成功 / 失败提示
  - “开发阶段”更新为 Prompt 5
- 无障碍与布局：朗读、发送、来源、选项等按钮补充无障碍标签；AI 回答长文本支持换行与滚动；沿用键盘避让与滚动收起键盘
- 新增 `SpeechServiceTests`（3 项）：空文本提示、同一内容开始 / 停止、切换内容停止上一条与显式停止复位

### 未完成 / 待人工确认

- TTS 已通过模拟器 UI 状态切换（朗读 → 停止朗读 → 朗读）与无崩溃验证，但未进行录音回放听音确认；不同 Mac 的模拟器音频输出可能受系统音量 / 静音设置影响
- 测试日志中 `AVAudioSession` 在主线程同步激活 / 停用会出现系统建议异步 API 的警告，暂未影响功能；后续可按需改为异步音频会话接口
- 后端服务状态检测与清除本地学习记录已实现并显示正常，清除确认的实际删除结果将在 Prompt 6 的 T18 中完整回归

### 本阶段验证结果

- iOS XCTest：`xcodebuild test ... -only-testing:CourseMateTests` → **TEST SUCCEEDED，47/47 通过**
  - 新增 `SpeechServiceTests` 3 项通过；原有 44 项全部通过（无回归）
- 后端 pytest：沿用 Prompt 4 的 **42 passed**（本阶段无后端代码改动）
- Simulator（iPhone 18 Pro / iOS 27.2，覆盖安装）：
  - 设置页自动检测本地 FastAPI：显示“可连接 · 模型参数已配置”，当前模式标签与切换清晰
  - 切换到演示模式并进入 AI 答疑：历史回答下方显示“朗读总结”；点击后变为“停止朗读总结”，再次点击恢复为“朗读总结”，语音状态正常起停
  - 进入知识点练习生成 3 道题并提交：结果页每题显示“朗读解析”；点击后变为“停止朗读解析”，再次点击恢复，页面无崩溃
  - 答疑与练习闭环、历史消息、测验记录均保留，无回归

### 风险与备注

- 语音朗读仅使用系统 `AVSpeechSynthesizer`，无需网络与麦克风权限；长回答按全文朗读，耗时与答案长度相关
- `SpeechService` 为应用级共享实例，当前页面离开即停止；若后续需要跨页面后台播放可再扩展
- 设置页后端检测只请求本地 `/health`，不会发送 API Key

## Prompt 4 记录（智能练习、判分与薄弱点）

### 已完成

- 练习 DTO 与主题预设：`QuizOption`、`QuizQuestion`、`GeneratedQuiz`、`QuizGenerateRequest`、`QuizAnswerRecord`；`QuizTopic.presets` 提供 3 个可选题知识点（TCP Slow Start / Congestion Avoidance / Flow Control），并映射知识点复习提示问题
- SwiftData 持久化：新增 `QuizAttempt`（id / courseID / topic / score / totalQuestions / correctCount / questionsAndAnswersJSON / weakPointsJSON / createdAt），保存题目、用户选择、判分结果与错误知识点；`AppContainer` schema 已加入 `QuizAttempt`
- AI 服务：`AIService` 协议新增 `generateQuiz`；`RemoteAIService` 通过 `APIClient` 调用 `POST /api/v1/quizzes/generate`；`MockAIService` 提供 3 个知识点 × 3 道固定单选题，可重复生成，空上下文抛出资料不足错误
- 本地判分 `QuizGrader`：按 `correctOptionID` 判分，百分制四舍五入，记录用户选择与是否正确，汇总错误知识点；`QuizAnalyzer` 实现薄弱点规则（最近一次练习答错，或累计答错至少 2 次 → 需要复习），并计算测验次数、平均正确率、最近 5 次成绩和薄弱点列表
- `QuizViewModel`：按所选知识点检索课程资料（复用本地索引，必要时自动索引），仅将检索片段发送给出题服务；演示 / 真实模式切换，失败显示错误且不静默回退；要求全部作答后才可提交，`hasSubmitted` 防重复提交；提交后写入 `QuizAttempt` 并支持持久化
- `QuizView`：知识点选择卡片、模式徽章、“生成 3 道题”、加载阶段、错误横幅、单选题作答；提交前不显示正确答案，提交后展示正确选项、用户选择、解析、知识点、得分与需要复习的知识点，支持“再练一次”；`CourseDetailView` 新增“知识点练习”入口，`TutorChatView` 工具栏新增“生成练习”入口
- `StudyReportView`：展示测验次数、平均正确率、薄弱知识点（含需要复习原因与累计答错次数）、最近测验成绩；每个薄弱知识点提供“针对该知识点复习”入口，跳转到 `TutorChatView` 并自动填入该知识点的提示问题
- FastAPI 后端：新增 `POST /api/v1/quizzes/generate`；请求含 topic / questionCount（默认 3）/ difficulty / context；新增 `QuizOption` / `QuizQuestion` / `QuizModelOutput` / `QuizGenerateResponse` Pydantic 模型，校验每题 4 个选项、选项 ID 唯一、correctOptionID 必须命中选项、题目 ID 唯一；`LLMService.generate_quiz` 只使用最多 5 个资料片段并限制模型仅依据片段出题，解析并校验模型返回 JSON（支持去除 ```json 代码块），不足资料返回 422 `INSUFFICIENT_MATERIAL`，输出格式非法返回 502 `QUIZ_OUTPUT_INVALID`，缺配置 503、模型失败 502 并隐藏堆栈与密钥
- 后端单测新增 23 项（总计 42 项）：出题接口正常响应、缺配置、资料不足、模型失败不泄露密钥、非法模型输出、请求参数校验；提示词截断与约束、纯 JSON / 代码块 JSON 解析、题数 / 选项数 / 重复 ID / 正确答案越界 / 缺字段 / insufficientContext 校验、模型成功与异常包装

### 未完成 / 待人工确认

- 已使用 DeepSeek 真实 API（`deepseek-chat`）完成后端 `/api/v1/chat`、`/api/v1/quizzes/generate` 与模拟器“真实 AI”模式端到端验证；真实密钥仅保存在本地 `backend/.env`，未入库
- 公用电脑清理约定：用户表示“今天就到这里”时需删除本地 API Key 并停止后端进程

### 本阶段验证结果

- 后端：`cd backend && .venv/bin/python -m pytest -q` → **42 passed**
- iOS XCTest：`xcodebuild test ... -only-testing:CourseMateTests` → **TEST SUCCEEDED，44/44 通过**
  - 新增 `QuizGraderTests`：9 项通过（判分、四舍五入与未作答、满分 / 空题、最近答错与累计答错至少 2 次的薄弱点规则、跨尝试排序、汇总统计、JSON 编解码与非法 JSON 回退）
  - 新增 `QuizViewModelTests`：5 项通过（Mock 固定题目可重复且结构合法、3 个预设主题、资料不足 / 未知主题报错、生成→作答→提交→持久化与防重复提交、真实模式失败不静默回退）
  - `APIClientTests` 新增 1 项出题接口请求路径与响应解码测试；原有测试全部通过（无回归）
- Simulator（iPhone 18 Pro / iOS 27.2，保留本地 8 份讲义数据覆盖安装）：
  - 首页 → 继续学习 → 知识点练习：显示 3 个知识点、默认选中 TCP 慢启动、演示模式徽章与“生成 3 道题”按钮
  - 点击生成：加载后展示 3 道单选题，每题 4 个选项，提交前未显示正确答案；未答完时提交按钮禁用并提示剩余题数
  - 第 1 题选错（B）、第 2/3 题选对后提交：显示“测验完成 67 分，答对 2 / 3 题，需要复习 Slow Start”，每题显示“回答正确 / 回答错误”、你的选择、正确答案、解析与知识点，并提示记录已保存
  - 复习记录 Tab：显示测验次数 1 次、平均正确率 67%、薄弱知识点 Slow Start（最近一次练习答错，累计答错 1 次 / 共 3 题）、最近测验 TCP Slow Start 67 分（2/3 题）
  - 点击“针对该知识点复习”：跳转到 AI 答疑并自动预填“请结合课程资料讲解 TCP 慢启动阶段，为什么拥塞窗口会快速增长？”，发送后返回带讲义来源的回答
  - 结束进程重启：复习记录仍保留测验次数、正确率、薄弱知识点与最近成绩
  - 真实 DeepSeek API 联调：本地 FastAPI `/health` 返回 `providerConfigured: true`；真实 AI 模式下在 AI 答疑提问“拥塞窗口和接收窗口有什么区别？”返回基于讲义第 06 章（第 3 / 19 / 42 页）的模型回答并可点击来源；真实 AI 模式生成 3 道 TCP 慢启动单选题成功，题目依据讲义片段且 JSON 结构合法

### 风险与备注

- 薄弱点统计按“同一次练习中该知识点出现任一错题”视为该次练习答错；复习记录跨课程按 courseID + knowledgePoint 聚合
- 本地演示题库为固定 3 个知识点（Slow Start / Congestion Avoidance / Flow Control），其他主题在演示模式下会提示暂不支持；真实模式由后端模型按 context 生成
- 练习生成与 AI 答疑各自实现了资料索引确保 / 检索逻辑，Prompt 6 可考虑抽取共享服务减少重复
- 真实大模型出题未端到端验证，风险与 Prompt 3 相同：需配置 `.env` 后启动 FastAPI

## Prompt 3 记录（检索服务与 AI 答疑）

### 已完成

- 客户端 DTO 与持久化：`ChatMessage`（SwiftData，字段 id / courseID / role / content / sourcePagesJSON / createdAt）、`RetrievedChunk`、`ChatRequest` / `ChatResponse` / `ChatSourceReference` / `APIErrorEnvelope` / `HealthResponse`；`AppContainer` 的 schema 已加入 `ChatMessage`
- 本地检索 `KeywordRetriever`：统一大小写、全半角、去音调与空白规范化；支持英文词、缩写（如 TCP）、中文连续短语与英文精确短语；按覆盖率、出现次数、短语命中计分，低于阈值或覆盖率不足返回空结果，最多返回 Top 3；`KeywordRetrieverTests` 10 项覆盖相关问题命中正确页码、不相关 / TCP Vegas 不强行返回来源、停用词、大小写空白、短语排序、Top 3 上限
- AI 服务抽象：`AIService` 协议；`RemoteAIService` 通过 `APIClient` 请求本地 FastAPI（默认 `http://127.0.0.1:8000`，GET `/health`、POST `/api/v1/chat`），显式区分超时、连接失败、非 2xx 错误信封、JSON 解析失败；`MockAIService` 提供固定演示回答（区分“资料内容 / 解释性说明 / 来源”）；`APIClientTests` 5 项覆盖成功、超时、服务端错误信封、非法 JSON、连接失败
- `TutorViewModel`：发送前自动确保本课程资料已索引；本地检索 Top 1–3 chunks，仅将这些片段与最多最近 6 条历史消息发给后端，不发送整份 PDF；检索为空时直接给出“当前课程资料没有提供足够依据”的固定回答且不调用模型、不返回来源；真实模式下失败仅显示可关闭的错误提示，不静默回退 Mock、不写入伪造回答；用 `isSending` 防止重复提交
- `TutorChatView`：问题输入与发送、消息气泡（用户 / AI）、加载阶段提示、错误横幅、当前模式徽章（演示模式 / 真实 AI）、空状态 4 个引导问题、资料来源列表（材料标题 + 页码），点击来源跳转 `PDFReaderView` 并定位到对应页码；`CourseDetailView` 的“AI 答疑”入口已接入
- `PDFReaderView` / `PDFKitView`：新增 `initialPageNumber` 参数，修复异步布局导致初始页码被重置为第 1 页的问题（实测点击第 3 页来源正确打开第 3/8 页）
- 网络配置：新增 `Config/Info.plist` 并由 App 目标显式引用，仅开启 `NSAppTransportSecurity.NSAllowsLocalNetworking = true`，未整体关闭 ATS
- 示例讲义 `ComputerNetworksSample.pdf` 第 7 页已移除 TCP Vegas / CUBIC / BBR 具体算法名，确保演示 Q4 的“资料未解释 TCP Vegas”场景检索为空、不伪造来源
- FastAPI 后端 `backend/`：`GET /health` 返回 `{"status":"ok","providerConfigured":bool}`；`POST /api/v1/chat` 接收 question / context / history，读取 `.env` 中 `LLM_BASE_URL` / `LLM_API_KEY` / `LLM_MODEL`，使用 `AsyncOpenAI` 兼容接口调用，最多使用 3 个上下文片段和最近 6 条历史；系统提示限定仅依据提供的资料回答，证据不足时首句固定说明；统一错误信封（503 `MODEL_NOT_CONFIGURED`、502 `MODEL_UNAVAILABLE`、422 `INVALID_REQUEST`、404、500），响应不泄露堆栈或密钥；`.env.example` 已提交、`.env` 已被 gitignore
- 后端单测 `backend/tests/`（19 项）：健康检查（3）、聊天接口正常响应 / 缺配置 503 / 模型调用失败 502 且不泄露密钥 / 空上下文不调用模型 / 校验错误信封 / 404（7）、LLM 服务提示词截断与解析 / 成功与失败包装 / 空答案（9）

### 未完成 / 待人工确认

- 后续已补充：已使用 DeepSeek 真实 API 完成 `/health`、真实模式 AI 答疑端到端联调（见 Prompt 4 记录）；真实密钥仅保存在本地 `backend/.env`
- 设置页后端状态自动检测将在后续阶段完善

### 本阶段验证结果

- 后端：`cd backend && .venv/bin/python -m pytest -q` → **19 passed**
- iOS 构建：`xcodebuild build-for-testing -project CourseMate.xcodeproj -scheme CourseMate -destination 'platform=iOS Simulator,id=2C88F599-548A-4FCA-807D-142090B2F277' -derivedDataPath /tmp/CourseMateBuild` → **TEST BUILD SUCCEEDED**（无 Swift 编译错误）
- XCTest 实际运行：**TEST SUCCEEDED，28/28 通过**
  - `KeywordRetrieverTests`：10 项通过
  - `APIClientTests`：5 项通过
  - 原有 Prompt 2 测试 13 项全部通过（无回归）
- Simulator（iPhone 18 Pro / iOS 27.2）人工验证（全新安装 + 数据持久化复测）：
  - 首页 → 继续学习 → AI 答疑：显示“演示模式”徽章与空状态引导问题，空输入时发送按钮禁用
  - 演示 Q1「为什么 TCP 慢启动阶段的拥塞窗口会快速增长？」：自动完成示例资料索引，返回含“资料内容 / 解释性说明 / 来源”的固定回答，来源为第 1、3、7 页；点击“第 3 页”来源打开 PDF 阅读器并定位到第 3/8 页（修复后复测通过）
  - 演示 Q2「拥塞窗口和接收窗口有什么区别？」：回答正确对比 cwnd 与 rwnd，来源含第 6 页（相关章节）
  - 演示 Q3「快速重传与超时重传有什么区别？」：回答正确区分 3 个重复 ACK 触发与 RTO 超时，来源含第 5、7、2 页
  - 演示 Q4「这份资料是否解释了 TCP Vegas？」：返回“当前课程资料没有提供足够依据。未在已索引资料中检索到与该问题相关的内容…”，无资料来源列表，未伪造出处
  - 提问内容、回答与来源写入 SwiftData；结束进程、覆盖安装并重启后，重新进入 AI 答疑仍能看到历史消息和来源
  - 切换为“真实 AI”且本地 8000 端口无后端时提问 Q1：页面显示错误横幅“网络请求失败：无法连接到本地后端服务，请确认 FastAPI 已启动…”，仅保留用户消息，没有出现助手回答或静默回退演示回答；错误提示可关闭
  - 设置页已更新当前阶段说明为“Prompt 3 · 检索与 AI 答疑”并恢复保存为演示模式

### 风险与备注

- 真实模型回答未在本机验证（无 API Key）；验收时请配置 `backend/.env` 后启动 `.venv/bin/uvicorn app.main:app --port 8000`，在 App 中切换“真实 AI”验证
- 关键词检索为轻量本地方案：对同义改写和长期上下文理解有限，演示 Q1/Q2 的 Top 3 来源会同时包含目录/概览页（第 1 页等），但均包含对应正文页码，不影响溯源
- ATS 仅开启本地网络例外 `NSAllowsLocalNetworking`，真机访问非 localhost 后端需额外配置 HTTPS 或相应例外
- 模拟器验证使用全新安装以重新写入移除了 TCP Vegas 字样的示例 PDF；已有旧安装若需演示 Q4 场景，请先删除 App 或重新索引示例资料

## Prompt 2 记录（PDF 资料库与本地索引）

> Prompt 1 已完成并验证：三 Tab 切换、示例课程首页、设置页模式切换与重启持久化。

### 已完成

- 示例资料：`CourseMate/Resources/SampleCourse/ComputerNetworksSample.pdf`，8 页自编虚构讲义，覆盖 TCP 拥塞控制概述、慢启动、拥塞避免、快速重传与快速恢复、流量控制与接收窗口、综合对比、术语表，并在首页明确标注“非正式教材原文、仅供演示与测试”；已用 PDFKit 验证文字可提取
- SwiftData 模型：`Course`、`StudyMaterial`（含 `MaterialIndexStatus`：pending / indexing / ready / failed）；`AppContainer` 创建 `ModelContainer`，启动时幂等写入示例课程与示例资料（复制内置 PDF 到 `Application Support/Materials/<materialID>.pdf`，初始状态 pending）
- `AppPaths`：统一管理 `Application Support/Materials`、`Application Support/Indexes` 与索引 JSON 路径
- `PDFTextExtractor`：PDFKit 按页提取文本，页码从 1 开始；空页跳过但保留原始页码；文件不存在 / 损坏 PDF / 无文本（含扫描版）分别抛出可读错误
- `TextChunker` + `MaterialIndexer`：按页分块（默认 600 字符上限，长行按标点/长度切分，不跨页），输出 `TextChunk`（id / materialID / materialTitle / pageNumber / content）；在后台 `Task.detached` 中完成提取、编码与写入 `Application Support/Indexes/<materialID>.json`，提供 `loadChunks`
- `MaterialLibraryViewModel`：处理 `.fileImporter` 结果 → 安全作用域访问 → 复制到沙盒 Materials → 插入 SwiftData → 异步索引（indexing → ready / failed）；失败保留原因并支持重试；重复导入触发保护
- `MaterialLibraryView`：展示资料标题、页数、导入时间、状态徽章（等待索引 / 正在整理资料 / 可检索 / 索引失败）、导入按钮、失败原因与“重试索引”，点击资料进入 PDF 阅读
- `PDFReaderView` + `PDFKitView`（`UIViewRepresentable` 封装 `PDFView`）：连续翻页、缩放（autoScales + 手势）、底部“上一页 / 下一页”与“第 X / Y 页”指示，监听 `PDFViewPageChanged` 同步当前页码；文件缺失显示明确提示
- `CourseHomeView` 改为读取 SwiftData 课程，并提供加载中与初始化失败重试状态；`CourseDetailView`、`MaterialLibraryView` 已接入真实 SwiftData 模型
- 新增 `CourseMateTests` 单元测试目标（修改 `project.pbxproj`，添加共享 Scheme），测试文件位于 `CourseMateTests/`：`PDFTextExtractorTests`、`MaterialIndexerTests`、`MaterialLibraryViewModelTests`

### 未完成 / 待人工确认

- Prompt 3–7 功能未开始

### 本阶段验证结果

- `xcodebuild -project CourseMate.xcodeproj -scheme CourseMate -destination 'platform=iOS Simulator,id=2C88F599-548A-4FCA-807D-142090B2F277' build`：**BUILD SUCCEEDED**（无 Swift 编译警告）
- `xcodebuild build-for-testing ...`：**TEST BUILD SUCCEEDED**
- XCTest 实际运行（iPhone 18 Pro / iOS 27.2，`-only-testing:CourseMateTests`）：**TEST SUCCEEDED，13/13 通过**
  - `PDFTextExtractorTests`：5 项通过（页码从 1 开始、空页跳过保留原页码、文件不存在、无文本 PDF、损坏 PDF）
  - `MaterialIndexerTests`：6 项通过（chunk 元数据与 JSON 写入、空页跳过、长页分块上限、不跨页混合、文件不存在、无文本报错）
  - `MaterialLibraryViewModelTests`：2 项通过（导入复制到沙盒并完成索引、无文本 PDF 标记 failed 并给出提示）
- Simulator（iPhone 18 Pro / iOS 27.2）人工验证：
  - 首次启动自动写入示例课程与示例资料；打开「课程资料」显示「计算机网络示例讲义」状态「可检索」、8 页、导入时间
  - 检查 App 沙盒：`Application Support/Materials/<materialID>.pdf` 与 `Application Support/Indexes/<materialID>.json` 已生成；索引 JSON 共 13 个 chunk，页码覆盖 1–8，chunk 保留 materialID / 标题 / 页码
  - 点击资料打开 `PDFReaderView`：显示第 1/8 页与 PDF 内容；点击「下一页」后页码变为第 2/8 页且内容切换；PDF 内嵌页码与底部指示一致
  - 结束进程并重新启动：示例课程与资料仍存在，状态仍为「可检索 8 页」
  - 测试范本：用户提供的 8 份《计算机网络》章节讲义已放入 `TestSamples/计算机网络讲义/`；逐份检查页数与文本提取均正常（14 / 18 / 31 / 43 / 52 / 43 / 25 / 12 页，全部页面均可提取文字）
  - **文件选择器真实导入（T04）**：通过 Safari 将 `第05章_网络层.pdf` 保存到模拟器 Files，再点击「导入 PDF」→ 在系统文件选择器 Recents 中选择该文件 → App 复制到沙盒 `Application Support/Materials/<materialID>.pdf` 并异步建立索引 → 列表显示「第05章_网络层 · 可检索 · 52 页」
  - 导入索引检查：`Indexes/<materialID>.json` 共 143 个 chunk，页码覆盖 1–52，最长 chunk 600 字符，标题 / materialID / 页码字段正确
  - 打开导入的 PDF：显示「第 1 / 52 页」与第 5 章内容；点击「下一页」切换到「第 2 / 52 页」且内容变化
  - 再次结束进程重启：示例讲义与导入的第 05 章资料均保留，状态均为「可检索」
- 手动运行测试命令（仅测试目标，约数秒）：
  ```bash
  xcodebuild test -project CourseMate.xcodeproj -scheme CourseMate \
    -destination 'platform=iOS Simulator,id=2C88F599-548A-4FCA-807D-142090B2F277' \
    -only-testing:CourseMateTests/PDFTextExtractorTests \
    -only-testing:CourseMateTests/MaterialIndexerTests \
    -only-testing:CourseMateTests/MaterialLibraryViewModelTests
  ```

### 风险与备注

- 已删除 `CourseMate/` 下的全部 `.gitkeep`：Xcode 同步文件夹会把它们当作资源打入 App，导致 `Multiple commands produce .gitkeep` 构建失败
- 测试目录调整为工程根目录下的 `CourseMateTests/`（与 `CourseMate/` 同级），避免同步文件夹把测试源码编译进 App 目标；`project.pbxproj` 已新增 `CourseMateTests` 单元测试目标与共享 Scheme
- 在受限沙箱内执行 `xcodebuild` 会因 Swift 宏插件 `swift-plugin-server` 响应异常导致构建失败，需在沙箱外执行构建
- 当前仅在 iOS 27.2 模拟器运行验证，尚未在 iOS 17 / 18 运行时回归；部署目标仍为 iOS 17.0
- 文件选择器导入 T04 已在模拟器完成端到端验证；无文本 PDF（T05）的失败状态与“重试索引”由 `MaterialLibraryViewModelTests` 覆盖，尚未手工导入扫描版 PDF 验证
