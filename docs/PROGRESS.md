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
| Prompt 4 | 智能练习、判分与薄弱点 | 未开始 |
| Prompt 5 | 语音朗读与交互完善 | 未开始 |
| Prompt 6 | 持久化、异常处理与完整回归 | 未开始 |
| Prompt 7 | 演示版本与课程提交材料 | 未开始 |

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

## 当前状态（Prompt 3 检索服务与 AI 答疑）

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

- 真实大模型端到端：需用户在 `backend/.env` 填入真实 `LLM_BASE_URL` / `LLM_API_KEY` / `LLM_MODEL` 并启动后端后确认（当前环境无真实密钥，未伪造通过；后端已用 mock LLM 单测覆盖正常与失败路径）
- 后端服务启动与 `/health` 实机联调、设置页后端状态检测将在后续阶段完善；本机自动审查限制未能后台启动 uvicorn，因此未执行真实网络联调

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
