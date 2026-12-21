# CourseMate（课伴）— TRAE 分阶段实施包

> 版本：MVP v1.0  
> 产品方向：教育 / AI + 大学生期末复习  
> 目标环境：macOS + Xcode + iOS Simulator；不依赖 iPhone 真机  
> 建议技术栈：SwiftUI、PDFKit、SwiftData、URLSession、AVFoundation、FastAPI、OpenAI-compatible LLM API

---

## 0. 给项目开发者的执行说明

本文件是 CourseMate 项目的唯一实施基准。请把它交给 TRAE，并按“阶段提示词”逐段执行。不要一次性要求 AI 生成完整 App。

### 项目目标

实现一个面向正在准备期末考试的大学生的 AI 课程复习助手。用户选择课程资料后，可以：

1. 查看课程资料，并让系统提取 PDF 文本、建立带页码的文本索引；
2. 基于课程资料向 AI 提问，得到有资料出处的解释；
3. 根据知识点生成小测验，提交答案后看到解析、薄弱点和下一步复习建议；
4. 将知识总结通过系统语音合成功能朗读；
5. 关闭并重新打开 App 后，仍能看到课程、对话和测验记录。

必须形成完整闭环：

`选择课程 → 查看资料 → 提问 → 检索资料 → AI 回答与来源 → 生成练习 → 答题 → 分析薄弱点 → 针对性复习 → 保存学习记录`

### 开发纪律

- 每次只完成一个阶段；完成后先构建、运行、测试，再进入下一阶段。
- 修改前先阅读现有项目结构，不要覆盖或删除已有有效代码。
- 不要擅自更换本文件规定的架构、接口和数据模型。如确实需要调整，先说明原因、影响和替代方案。
- 不允许用一个巨型 SwiftUI View 实现全部功能；按 View、ViewModel、Service、Model 分层。
- 不允许把 LLM API Key 写入 Swift 源码、Info.plist、Git 仓库或客户端配置。
- 不允许把“固定模拟回答”伪装成真实 AI 回答。界面必须明确显示当前是“真实 AI 模式”还是“演示模式”。
- 网络、PDF 解析、索引构建等耗时任务不得阻塞主线程。
- 任何 AI 产生的字段、题目、解析都必须做结构校验；失败时给出可理解的错误状态。
- 不要为了炫技加入 ARKit、摄像头、运动传感器、登录、社交、排行榜等非 MVP 功能。
- 所有关键功能均需可以在 iOS Simulator 中验证。

### 完成定义

一个阶段只有在以下条件满足后才算完成：

1. Xcode Build 成功；
2. 指定 iOS Simulator 能启动 App；
3. 本阶段验收用例通过；
4. 没有新增明显编译警告或运行时错误；
5. 更新 `docs/PROGRESS.md`，记录已完成、未完成、测试结果和风险；
6. 汇报改动文件清单，不得只说“已完成”。

---

# 第一部分：产品规格说明书

## 1. 产品定位

### 1.1 产品名称

**课伴 CourseMate**

### 1.2 一句话介绍

面向大学生的 AI 课程复习助手：根据课程资料回答问题，通过小测验发现知识薄弱点，并提供针对性复习和语音讲解。

### 1.3 目标用户

正在准备大学课程期中、期末考试的本科生，优先面向理工科学生。

### 1.4 用户痛点

- **资料分散、查找成本高：** 课件、讲义和复习资料内容多，学生难以快速定位与问题相关的知识点。
- **学过不等于掌握：** 单纯阅读或向通用聊天机器人提问，无法有效判断自己是否真正理解课程内容，也难以形成有针对性的复习路径。

### 1.5 核心价值

CourseMate 不只是一个通用聊天机器人，而是围绕指定课程资料开展“有依据的答疑 + 可检查的练习 + 可追踪的复习”。

### 1.6 MVP 范围（只保留三个核心功能模块）

| 模块 | 核心能力 | 用户价值 |
|---|---|---|
| 课程资料库 | 预置课程、导入 PDF、提取文字、按页索引 | 资料集中，能够定位知识出处 |
| AI 资料答疑 | 检索相关资料片段，结合上下文调用大模型回答，展示来源页码 | 减少找资料和理解知识的时间 |
| 智能练习与复习 | 按知识点生成选择题、自动判分、记录薄弱点、提供复习建议和语音朗读 | 从“看过”走向“掌握” |

### 1.7 非目标（本次不做）

- 用户注册、登录、订阅、支付；
- 多用户协作、班级、教师端、社交、排行榜；
- 云端同步和复杂权限系统；
- 自建大模型或模型训练；
- 复杂向量数据库、知识图谱；
- 摄像头、AR、运动传感器、VisionOS；
- 视频课程平台和在线考试防作弊；
- 自动读取用户手机中的健康、日历或其他隐私数据。

---

## 2. 核心用户流程

### 2.1 主流程 A：课程资料答疑

1. 用户打开 App，进入课程首页；
2. 选择“计算机网络”示例课程；
3. 在课程资料页打开预置 PDF，或从文件选择器导入 PDF；
4. 系统提取每页文本，建立本地文本索引；
5. 用户进入 AI 答疑页，输入“为什么 TCP 慢启动阶段的拥塞窗口会快速增长？”；
6. 系统从本课程资料中检索最相关的 1–3 个文本片段；
7. 将问题、相关资料片段和必要的最近对话上下文发给后端；
8. 大模型根据资料生成解释；
9. 页面显示回答及其来源资料名称、页码；
10. 用户可以点击来源，查看对应 PDF 页。

### 2.2 主流程 B：测验与薄弱点复习

1. 用户在课程页选择“TCP 拥塞控制”；
2. 点击“生成 3 道练习”；
3. 系统检索相关资料片段，并调用 AI 生成 3 道单选题；
4. 用户选择答案并提交；
5. App 在本地根据标准答案判分；
6. 页面展示分数、逐题解析和错误知识点；
7. 系统保存本次测验记录，并更新薄弱知识点统计；
8. 用户点击“复习薄弱点”，进入对应知识点的 AI 答疑；
9. 用户可以点击“朗读总结”，由系统语音合成播放。

### 2.3 首次打开和空状态

MVP 首次打开时默认有一个示例课程“计算机网络”，内含一份经过检查的示例 PDF。首页不得出现空白页面。若资料索引尚未建立，应展示“正在整理资料”的加载状态；解析失败应展示明确提示和重试入口。

---

## 3. 页面结构与交互要求

建议使用 `TabView`，底部三个主入口：**课程、复习记录、设置**。课程详情内再进入资料、答疑和练习。

### 页面 1：课程首页 `CourseHomeView`

展示：
- 产品名称 CourseMate；
- 当前课程卡片（默认“计算机网络”）；
- 最近学习时间；
- 最近一次测验分数；
- “继续学习”入口；
- “课程资料”入口。

状态：加载中、正常、有错误。首次使用也必须有示例课程。

### 页面 2：课程详情 / 资料页 `CourseDetailView`、`MaterialLibraryView`

展示：
- 课程名称和简介；
- 课程 PDF 列表；
- PDF 页数、导入时间、索引状态；
- 打开 PDF；
- 从系统文件选择器导入 PDF；
- 开始 AI 答疑；
- 按知识点开始练习。

MVP 至少支持 1 份预置 PDF 和额外导入 PDF。导入 PDF 使用 SwiftUI `.fileImporter`，限制为 PDF 类型。导入后拷贝到 App 沙盒的 Application Support 目录，不依赖原始外部 URL 长期有效。

### 页面 3：PDF 阅读页 `PDFReaderView`

使用 PDFKit 的 `PDFView`（通过 `UIViewRepresentable` 封装）。至少支持翻页、缩放、显示当前页码。MVP 不需要批注功能。

### 页面 4：AI 答疑页 `TutorChatView`

展示：
- 用户消息与 AI 回答气泡；
- 输入框、发送按钮；
- 正在思考状态；
- AI 回答下方的“参考资料”区域，显示材料标题和页码；
- 点击来源打开对应 PDF 页；
- 网络失败、资料不足、服务端错误等状态。

行为规则：
- 用户问题为空时不允许发送；
- 发送后防止重复点击；
- 网络请求异步执行，不能卡住界面；
- 对话历史仅保留最近 6 条消息作为后续请求上下文；
- 没有检索到足够资料时，优先提示资料不足，不要假装已经查到依据；
- AI 回答必须明确区分“资料内容”和“解释性说明”。

### 页面 5：练习页 `QuizView`

MVP 只做单选题。每次默认生成 3 道题。

展示：
- 主题名称；
- 当前题号 / 总题数；
- 题干和选项；
- 选择状态；
- 上一题、下一题；
- 最后提交按钮。

提交后展示每道题的正确选项、用户选项、解析、所属知识点和总分。

### 页面 6：学习报告 `StudyReportView`

展示：
- 测验总次数；
- 平均正确率；
- 最近测验分数；
- 薄弱知识点列表；
- 每个薄弱点的错误次数；
- “针对该知识点复习”按钮。

统计规则采用简单、可解释的规则：某知识点至少出现 2 次错误，或最近一次练习该知识点答错，则标为“需要复习”。不要声称使用了复杂机器学习预测。

### 页面 7：设置页 `SettingsView`

提供：
- AI 模式切换：真实 AI / 演示模式；
- 后端服务状态检查；
- App 版本和项目信息；
- 清除本地学习记录（必须二次确认）。

真实 AI 与演示模式必须有明显标识。演示模式使用固定可重复的样例数据，不应静默替代真实 AI 请求。

---

## 4. 技术架构

### 4.1 技术要求覆盖

本项目建议落实以下三类技术能力：

| 技术点 | 采用技术 | 项目中的具体用途 |
|---|---|---|
| AI | 大语言模型 API + RAG（检索增强生成） | 课程资料答疑、生成练习题、解释错题 |
| 多线程 / 网络 | URLSession、Swift Concurrency（async/await、Task）、FastAPI 异步接口 | 网络调用、资料索引、AI 请求不阻塞 UI |
| 音频 | AVFoundation 的 AVSpeechSynthesizer | 朗读知识总结和错题解析 |

说明：用户展示时可以同时录制屏幕并进行人工语音讲解；App 内语音朗读是额外的可运行功能。教育方向的任务文字没有明确要求必须实现 3 项技术点，但采用这三项可以让技术实现更完整。娱乐方向单独列出的技术要求不应被误解为教育方向的额外强制条款。

### 4.2 iOS 客户端

- Swift：主要开发语言；
- SwiftUI：界面；
- PDFKit：PDF 阅读和文字提取；
- SwiftData：课程、材料元数据、对话、测验记录持久化；
- URLSession：调用 FastAPI；
- AVFoundation：系统语音合成；
- NaturalLanguage（可选）：辅助文本切词；若引入后复杂度过高，允许先用轻量关键词匹配实现检索。

建议最低部署目标 iOS 17.0，以使用 SwiftData。不得依赖某个尚未稳定的 Beta 专属 API。使用项目当前稳定可用的 Xcode / Simulator Runtime。

### 4.3 后端

- Python 3.11 或 3.12；
- FastAPI；
- Uvicorn；
- OpenAI Python SDK 的 AsyncOpenAI 客户端；
- python-dotenv；
- Pydantic。

模型供应商采用 OpenAI-compatible API 配置方式，避免把具体模型厂商写死。通过 `.env` 配置：

```env
LLM_BASE_URL=https://api.example.com/v1
LLM_API_KEY=replace_me
LLM_MODEL=replace_me
```

`.env` 必须加入 `.gitignore`。仓库只提交 `.env.example`，里面放占位值。

### 4.4 RAG 方案（MVP 轻量版）

不引入向量数据库，避免项目初期复杂度过高。

1. iOS 使用 PDFKit 读取 PDF 的每一页文本；
2. 每页文本按段落和长度切分为文本片段，片段保留材料 ID、标题、页码；
3. 将索引结果保存在 App 沙盒的 JSON 文件中；
4. 用户提问时，在本地对片段进行关键词相关度排序；
5. 选出最相关的 1–3 个片段；
6. 只有这些片段会被发送给后端，不上传整份 PDF；
7. 后端将用户问题和片段交给大模型，并要求模型仅依据资料回答；
8. 客户端展示检索命中的来源页码。

检索实现先采用确定性轻量算法：文本标准化、查询词拆分、精确短语命中加权、关键词命中计分。中文和英文混合时，应保留连续中文词组和英文缩写（如 TCP、Congestion Window、Slow Start）。必须为检索器编写单元测试。若得分低于阈值，返回“没有足够相关资料”，不要调用模型生成看似可信的答案。

建议分块大小：中文约 300–600 字，英文约 500–900 字；尽量不跨页，必须保留原页码。每段可保留少量重叠内容，但不得产生大量重复索引。

### 4.5 AI 的边界

系统提示词必须包含以下规则：
- 以传入的课程资料为主要依据；
- 资料没有提到的事实，不得声称来自课程资料；
- 无法从上下文判断时，明确说“当前课程资料没有提供足够依据”；
- 解释时可以使用通俗类比，但必须说明是辅助解释；
- 不得伪造教材页码或来源；
- 练习题必须能从给定资料中找到答案；
- 对题目生成结果做 JSON Schema / Pydantic 校验，失败时重试一次，仍失败则返回明确错误。

来源页码由客户端根据实际检索到的片段展示，不能完全依赖模型自由生成页码。

### 4.6 模式设计

实现 `AIService` 协议，至少有两个实现：
- `RemoteAIService`：通过 URLSession 请求 FastAPI，真实调用模型；
- `MockAIService`：使用固定的本地问答和题库样例，供无网络、无 API Key、课堂稳定演示。

演示模式需要在设置页主动开启，并在聊天页、练习页显示“演示模式”标签。真实模式请求失败时，不得偷偷把 Mock 结果当真实结果显示；可以展示“网络请求失败，可切换到演示模式”的提示。

---

## 5. 数据模型

### 5.1 持久化原则

SwiftData 保存业务元数据和学习记录；PDF 原文件和较大的文本索引保存在 App 沙盒文件系统中，避免把整份 PDF 二进制内容塞进 SwiftData。

### 5.2 建议实体

#### `Course`

- `id: UUID`
- `title: String`
- `summary: String`
- `createdAt: Date`

#### `StudyMaterial`

- `id: UUID`
- `courseID: UUID`
- `title: String`
- `storedFileName: String`
- `pageCount: Int`
- `importedAt: Date`
- `indexStatus: String`（pending / indexing / ready / failed）

#### `ChatMessage`

- `id: UUID`
- `courseID: UUID`
- `role: String`（user / assistant）
- `content: String`
- `sourcePagesJSON: String`（无来源时为空数组 JSON）
- `createdAt: Date`

#### `QuizAttempt`

- `id: UUID`
- `courseID: UUID`
- `topic: String`
- `score: Int`
- `totalQuestions: Int`
- `correctCount: Int`
- `questionsAndAnswersJSON: String`
- `weakPointsJSON: String`
- `createdAt: Date`

### 5.3 文本索引 DTO（不一定使用 SwiftData）

```swift
struct TextChunk: Codable, Identifiable {
    let id: String
    let materialID: UUID
    let materialTitle: String
    let pageNumber: Int // 从 1 开始
    let content: String
}
```

索引文件按材料 ID 保存，例如：`Application Support/Indexes/<material-id>.json`。

### 5.4 练习题 DTO

```swift
struct QuizQuestion: Codable, Identifiable {
    let id: String
    let knowledgePoint: String
    let question: String
    let options: [QuizOption]
    let correctOptionID: String
    let explanation: String
}

struct QuizOption: Codable, Identifiable {
    let id: String
    let text: String
}

struct GeneratedQuiz: Codable, Identifiable {
    let id: String
    let topic: String
    let questions: [QuizQuestion]
}
```

判分由 iOS 本地完成，不需要再次请求 AI。用户提交前不得在 UI 上显示 `correctOptionID`。

---

## 6. 后端 API 契约

所有 API 使用 JSON，统一错误结构。开发阶段服务地址默认为 `http://127.0.0.1:8000`。若 Simulator 无法访问宿主机回环地址，再按环境检查结果调整为 Mac 的局域网地址；不要随意关闭全部 ATS 安全限制。

### 6.1 健康检查

`GET /health`

成功响应：

```json
{
  "status": "ok",
  "providerConfigured": true
}
```

`providerConfigured` 仅表示服务端是否配置了模型参数，不回显 Key。

### 6.2 课程资料答疑

`POST /api/v1/chat`

请求：

```json
{
  "question": "为什么 TCP 慢启动阶段拥塞窗口会快速增长？",
  "context": [
    {
      "chunkID": "chunk-001",
      "materialTitle": "Computer Networks",
      "pageNumber": 8,
      "text": "课程资料片段……"
    }
  ],
  "history": [
    { "role": "user", "content": "什么是拥塞窗口？" },
    { "role": "assistant", "content": "……" }
  ]
}
```

响应：

```json
{
  "answer": "……",
  "insufficientEvidence": false
}
```

来源由客户端从本次检索到的 `context` 生成，不使用模型自由编造的页码。

### 6.3 生成练习

`POST /api/v1/quizzes/generate`

请求：

```json
{
  "topic": "TCP Congestion Control",
  "questionCount": 3,
  "difficulty": "normal",
  "context": [
    {
      "chunkID": "chunk-002",
      "materialTitle": "Computer Networks",
      "pageNumber": 9,
      "text": "课程资料片段……"
    }
  ]
}
```

响应：

```json
{
  "id": "quiz-demo-001",
  "topic": "TCP Congestion Control",
  "questions": [
    {
      "id": "q1",
      "knowledgePoint": "Slow Start",
      "question": "Which statement best describes TCP slow start?",
      "options": [
        { "id": "A", "text": "Option A" },
        { "id": "B", "text": "Option B" },
        { "id": "C", "text": "Option C" },
        { "id": "D", "text": "Option D" }
      ],
      "correctOptionID": "B",
      "explanation": "……"
    }
  ]
}
```

每次题数默认 3，道题类型只做单选题，每题必须有 4 个选项且只有一个正确答案。后端用 Pydantic 校验。

### 6.4 错误响应

统一使用：

```json
{
  "error": {
    "code": "MODEL_UNAVAILABLE",
    "message": "AI 服务暂时不可用，请稍后重试。"
  }
}
```

不得把服务端堆栈、Key 或敏感配置返回客户端。

---

## 7. 建议目录结构

### iOS

```text
CourseMate/
├── App/
│   ├── CourseMateApp.swift
│   └── AppContainer.swift
├── Models/
│   ├── Course.swift
│   ├── StudyMaterial.swift
│   ├── ChatMessage.swift
│   ├── QuizAttempt.swift
│   └── DTO/
├── Services/
│   ├── PDFTextExtractor.swift
│   ├── MaterialIndexer.swift
│   ├── KeywordRetriever.swift
│   ├── AIService.swift
│   ├── RemoteAIService.swift
│   ├── MockAIService.swift
│   ├── SpeechService.swift
│   └── APIClient.swift
├── ViewModels/
│   ├── CourseViewModel.swift
│   ├── TutorViewModel.swift
│   ├── QuizViewModel.swift
│   └── StudyReportViewModel.swift
├── Views/
│   ├── Home/
│   ├── Materials/
│   ├── Tutor/
│   ├── Quiz/
│   ├── Report/
│   └── Settings/
├── Resources/
│   └── SampleCourse/（示例 PDF 与元数据）
└── Tests/
    ├── KeywordRetrieverTests.swift
    ├── PDFTextExtractorTests.swift
    ├── QuizScoringTests.swift
    └── PersistenceTests.swift
```

### Backend

```text
backend/
├── app/
│   ├── main.py
│   ├── config.py
│   ├── schemas.py
│   ├── routers/
│   │   ├── health.py
│   │   ├── chat.py
│   │   └── quizzes.py
│   └── services/
│       ├── llm_client.py
│       └── prompt_builder.py
├── tests/
├── .env.example
├── .gitignore
└── requirements.txt
```

目录可以根据 Xcode 工程实际结构微调，但不得把所有代码集中在一个文件中。

---

# 第二部分：模拟器验证与验收标准

## 8. 环境检查（正式开发前的 Gate 0）

必须先确认以下命令在 Mac 终端能正常执行：

```bash
xcodebuild -version
sw_vers
xcode-select -p
xcrun simctl list devices available
xcrun simctl list runtimes
```

检查：
- Xcode 命令行工具指向预期 Xcode；
- 至少安装一个可用 iOS Simulator Runtime；
- 至少存在一个可启动 iPhone Simulator；
- 一个空白 SwiftUI 项目能 Build 并在 Simulator 启动。

**Gate 0 未通过时，停止业务开发。** TRAE 应先报告 Xcode 版本、macOS 版本、可用 Runtime 和错误信息。不要自动删除 Simulator、清空 DerivedData、重置所有模拟器或修改系统环境。

## 9. 测试矩阵

| ID | 场景 | 操作 | 预期结果 | 验证方式 |
|---|---|---|---|---|
| T01 | 首次启动 | 安装并打开 App | 显示示例课程，不是空白页 | Simulator 截图 |
| T02 | 课程资料 | 进入课程资料页 | 显示预置 PDF 和状态 | UI 手工验证 |
| T03 | PDF 阅读 | 打开预置 PDF 并翻页 | 页面正常显示、页码正确 | UI 手工验证 |
| T04 | PDF 导入 | 从 Simulator 文件 App 导入 PDF | 文件被复制到沙盒并建立索引 | UI + 日志 |
| T05 | 空 PDF / 无文本 PDF | 导入不可提取文字的 PDF | 显示可理解错误，不崩溃 | 单元 / UI 测试 |
| T06 | 资料内问题 | 提问资料明确提及的问题 | 返回回答并显示实际检索页码 | Mock + Remote 集成 |
| T07 | 资料外问题 | 提问示例资料没有覆盖的问题 | 提示资料不足，不伪造来源 | Mock + Remote 集成 |
| T08 | 重复发送 | 请求过程中连续点击发送 | 不产生重复请求或重复消息 | UI 测试 |
| T09 | 网络中断 | 关闭后端或断网再发送 | 显示错误和重试入口，界面不冻结 | Simulator |
| T10 | 生成测验 | 对指定知识点生成练习 | 返回 3 道结构合法单选题 | Mock + Remote 集成 |
| T11 | 判分 | 答对、答错后提交 | 分数及逐题解析正确 | 单元测试 |
| T12 | 薄弱点 | 对同一知识点答错 | 报告显示对应薄弱点 | 单元 + UI 测试 |
| T13 | 针对复习 | 点击薄弱点复习 | 进入该知识点答疑 | UI 手工验证 |
| T14 | 语音朗读 | 点击朗读总结 | 开始播放，可停止 | Simulator 手工验证 |
| T15 | 持久化 | 关闭 App 后重新打开 | 课程、对话、测验记录仍存在 | Simulator |
| T16 | 演示模式 | 设置中切换演示模式 | 明确显示演示标签，使用固定结果 | UI 手工验证 |
| T17 | 真实模式 | 配置 API 后发起问题 | 真实请求成功或显示明确网络错误 | 集成测试 |
| T18 | 清除记录 | 点击清除并确认 | 记录清除，二次确认有效 | UI 测试 |

## 10. 最低自动化测试要求

至少覆盖：

- 文本索引：页码从 1 开始、空页跳过、多个页面不混淆；
- 检索：匹配关键短语时命中正确片段，明显无关问题不返回虚假来源；
- 测验模型：缺少选项、重复选项 ID、正确答案不存在时校验失败；
- 判分：全对、全错、部分正确三种情况；
- 薄弱点：错题能正确归属 knowledgePoint；
- 持久化：保存后重新创建 ModelContainer / 重新启动 App 仍能读取；
- API：超时、非 2xx、无法解析 JSON 均有明确错误。

不要把“源码里存在测试文件”当成测试通过，必须实际运行并汇报结果。

---

# 第三部分：给 TRAE 的分阶段任务提示词

> 使用方式：每次只复制一个阶段提示词给 TRAE。将本文件一并放在项目根目录，文件名保持为 `CourseMate_TRAE_Implementation_Pack.md`，让 TRAE 先阅读本文件。每阶段结束后，根据 TRAE 的汇报确认通过，再发送下一阶段。

## Prompt 0 — 环境与仓库检查（先执行，不写业务代码）

```text
你现在是 CourseMate（课伴）iOS 项目的高级工程师。请先完整阅读项目根目录中的 CourseMate_TRAE_Implementation_Pack.md，尤其是“开发纪律”“技术架构”和“环境检查 Gate 0”。

当前任务只有环境检查，不要开始实现业务功能，不要一次性生成完整 App。

请按顺序：
1. 检查当前目录是否已有 Xcode 工程、Git 仓库和未提交修改；不得覆盖或清理用户已有文件。
2. 执行并记录：xcodebuild -version、sw_vers、xcode-select -p、xcrun simctl list devices available、xcrun simctl list runtimes。
3. 判断当前 Xcode 是否有可用 iOS Simulator Runtime 和 iPhone 模拟器。
4. 如果已有工程，检查 Scheme、Deployment Target、Swift 版本和 Bundle Identifier；如果没有工程，只提出建议，不要未经确认创建一堆文件。
5. 如模拟器不可用，给出基于实际报错的最小排查方案。禁止自动删除模拟器、清空所有缓存、重置系统或更换 Xcode 路径。
6. 若环境可用，创建或使用最小 SwiftUI 空白页面进行 Build + Simulator 启动验证。不要继续写 CourseMate 业务模块。

汇报格式：
- 环境信息；
- 可用模拟器及 Runtime；
- Build / Launch 是否成功；
- 具体失败日志（若有）；
- 下一步建议。

只有 Gate 0 通过后才进入 Prompt 1。
```

## Prompt 1 — 建立项目骨架与规格文档

```text
请继续开发 CourseMate。先重新阅读 CourseMate_TRAE_Implementation_Pack.md，并遵守其中的架构、数据模型和开发纪律。

本阶段目标：建立干净、可编译、可在 iOS Simulator 运行的项目骨架，不实现真实 AI 功能。

要求：
1. 若已有 Xcode 项目，优先在现有工程内增量修改；不要另建重复工程，不要覆盖用户文件。
2. 使用 SwiftUI，最低部署目标建议 iOS 17.0，使用 Swift 5 语言模式（如当前工程设置不适用，先说明）。不使用 Beta 专属 API。
3. 建立合理目录：App、Models、Services、ViewModels、Views、Resources、Tests。
4. 实现 TabView 三个入口：课程、复习记录、设置。
5. 课程首页显示“计算机网络”示例课程卡片、继续学习、课程资料入口。
6. 设置页先实现真实 AI / 演示模式的状态选择 UI，但暂不连接后端。
7. 所有页面使用独立 SwiftUI View；不要把整个 App 写成一个大文件。
8. 建立 docs/PROGRESS.md，记录阶段和测试状态。
9. 添加最基本的 Preview 或可在 Simulator 运行的页面。

验收：Build 成功；Simulator 能打开；三个 Tab 正常切换；首页有示例课程；没有依赖真机硬件的功能。

完成后列出文件清单、运行方式、Build 日志摘要和未解决问题。不要进入下一阶段。
```

## Prompt 2 — PDF 资料库与本地索引

```text
本阶段只实现 CourseMate 的课程资料库、PDF 阅读、PDF 文本提取和本地索引。先阅读项目规格，不要修改 AI 后端或聊天功能。

功能要求：
1. Resources/SampleCourse 中放置一份项目示例 PDF；如果目前没有 PDF 文件，请先创建一份小型、虚构的计算机网络示例资料（约 5–10 页），内容覆盖 TCP 慢启动、拥塞避免、流量控制等知识点。不得编造“真实课程教材来源”。
2. MaterialLibraryView 展示预置 PDF；支持通过 SwiftUI .fileImporter 导入 PDF。
3. 导入文件后，将文件安全复制到 App 沙盒 Application Support/Materials，不依赖外部临时 URL。
4. 使用 PDFKit 提取每页文字，页码从 1 开始；空页允许跳过。
5. 把文本切成 TextChunk，包含 id、materialID、materialTitle、pageNumber、content；索引 JSON 保存到 Application Support/Indexes。
6. 建立 PDFReaderView，通过 UIViewRepresentable 封装 PDFView，可翻页、缩放并显示页码。
7. 索引过程异步执行，界面展示 indexing / ready / failed 状态，不能阻塞主线程。
8. 对扫描版或无文本 PDF，显示“未提取到可搜索文字”的说明，不得崩溃。
9. 为 PDFTextExtractor、MaterialIndexer 编写测试，验证页码、空页、分块和文件不存在等情况。

验收：Simulator 中能打开预置 PDF；能通过文件选择器导入一份 PDF；索引结果保留正确页码；重新打开 App 后材料仍存在。

本阶段结束后只汇报 PDF 功能和测试，不实现 AI。
```

## Prompt 3 — 检索服务与 AI 答疑（先 Mock，后 Remote）

```text
本阶段实现 CourseMate 的 AI 资料答疑。严格遵守 CourseMate_TRAE_Implementation_Pack.md 的 RAG 方案和 API 契约。

先完成客户端本地检索和 Mock，再接真实后端；不得把 Mock 结果伪装成真实 AI。

客户端要求：
1. 定义 TextChunk、RetrievedChunk、ChatRequest、ChatResponse 等 DTO。
2. 实现 KeywordRetriever：标准化大小写和空白；支持英文词、TCP 等缩写、中文连续词组和精确短语；根据命中情况评分并返回 Top 1–3；设置最低分阈值，低分返回无结果。
3. 为 KeywordRetriever 编写 XCTest：相关问题应命中正确页码；无关问题不能强行返回来源。
4. 定义 AIService 协议，包含 RemoteAIService 与 MockAIService。
5. 实现 TutorChatView / TutorViewModel：输入问题、显示消息、加载状态、错误状态、来源材料和页码；支持点击来源回到相应 PDF 页面。
6. 发送问题时只发送本地检索到的 1–3 个片段，不上传整份 PDF；最多带最近 6 条对话历史。
7. 真实模式调用 POST /api/v1/chat；演示模式使用固定样例；页面必须显示当前模式标签。
8. 请求使用 async/await；防止重复提交；网络错误必须可见，不允许静默回退到 Mock。
9. AI 回答及来源需要持久化到 SwiftData。

后端要求：
1. 在 backend 中建立 FastAPI 项目；
2. 实现 GET /health 和 POST /api/v1/chat；
3. 用 .env 读取 LLM_BASE_URL、LLM_API_KEY、LLM_MODEL；提交 .env.example 并把 .env 加入 .gitignore；
4. 使用 AsyncOpenAI 调用 OpenAI-compatible API；Key 绝不返回客户端或写入源码；
5. Prompt 要求只根据传入片段回答，资料不足时明确说明；
6. 统一错误响应，隐藏堆栈和密钥；
7. 后端单元测试覆盖正常响应、缺少配置和模型调用失败。

验收：
- 演示模式下能完成提问、回答和来源展示；
- 真实模式能访问本地 FastAPI，API 配置正确时得到真实模型回答；
- 无关问题不会虚构教材出处；
- 关闭后端时 App 显示错误而不是假装回答成功。

本阶段只实现答疑，不实现测验。
```

## Prompt 4 — 智能练习、判分与薄弱点

```text
本阶段实现 CourseMate 的练习闭环。请保持现有模型、AIService 和页面结构，先阅读当前代码与测试，不要重写已有模块。

功能要求：
1. 用户可以从课程详情或答疑页选择一个知识点，点击生成 3 道单选题。
2. 练习题必须包含 id、knowledgePoint、question、4 个 options、correctOptionID、explanation。
3. 只做单选题，不做填空、主观题和复杂题型。
4. RemoteAIService 新增 generateQuiz；MockAIService 提供固定且可重复的题目。
5. 后端新增 POST /api/v1/quizzes/generate，接收 topic、questionCount、difficulty、context；通过 Pydantic 校验模型输出。
6. 题目必须依据 context 生成，不得引入资料中未出现的知识作为标准答案；无足够材料时返回明确错误。
7. 用户提交前不显示正确答案；提交后在本地判分并展示正确选项、用户选择、解析和知识点。
8. 保存 QuizAttempt，包括题目、用户答案、总分、知识点错误信息和时间。
9. 薄弱点规则采用可解释的简单规则：某知识点最近一次练习答错，或累计错误至少 2 次，就标记“需要复习”。
10. StudyReportView 展示测验次数、平均正确率、最近分数和薄弱知识点。
11. 提供“针对该知识点复习”入口，跳转到 TutorChatView 并自动填入该知识点提示问题。
12. 编写判分、薄弱点统计、JSON 校验和持久化测试。

验收：能够从指定知识点生成 3 道题；答题后判分正确；错误知识点出现在报告；点击薄弱点能够回到针对性答疑；重新启动后测验记录仍在。
```

## Prompt 5 — 语音朗读与交互完善

```text
本阶段只完善语音朗读和核心交互，不新增大型功能。

要求：
1. 使用 AVFoundation 的 AVSpeechSynthesizer 实现 SpeechService；
2. 支持朗读 AI 答案或测验解析；
3. 支持开始、停止；切换页面或离开朗读内容时按合理规则停止；
4. 处理无文本、重复点击、正在朗读时再次点击等状态；
5. 不请求麦克风权限，不做语音输入；当前需求只是本地 TTS 播放；
6. 设置页真实 AI / 演示模式标识清晰；
7. 为加载、空结果、资料不足、网络错误、模型错误和保存失败提供一致的提示；
8. 检查 Dynamic Type、键盘遮挡、长文本滚动和基本无障碍标签；
9. 不要为了视觉优化重写业务逻辑。

验收：Simulator 中可播放和停止语音；答疑和练习闭环不回归；所有页面在目标 iPhone 模拟器尺寸下可正常操作。
```

## Prompt 6 — 持久化、异常处理与完整回归

```text
本阶段进行 CourseMate 集成验收和缺陷修复。先查看所有源代码、测试和 docs/PROGRESS.md。不要为了让测试通过而删除测试或弱化断言。

重点检查：
1. Course、StudyMaterial、ChatMessage、QuizAttempt 是否通过 SwiftData 正确持久化；
2. PDF 文件与索引 JSON 是否存入 Application Support；
3. 删除或导入文件失败时是否有用户可理解的反馈；
4. PDF 无文本、空文件、损坏文件是否会导致崩溃；
5. AI 请求超时、无网络、HTTP 非 2xx、错误 JSON 是否正确处理；
6. AI 模式切换后是否确实调用对应 Service；
7. 演示模式是否有明确标签，真实模式错误时是否没有静默回退；
8. 用户重复点击发送、重复提交测验是否会产生重复数据；
9. 关闭并重启 App 后数据是否存在；
10. 语音播放是否可停止，页面切换是否处理好；
11. 所有核心 View 是否避免出现过度庞大的文件和重复逻辑。

请执行全部 XCTest，并在 iOS Simulator 上完成 T01–T18。对于无法自动化的场景，使用手工步骤和截图记录，不能写“通过”但未实际操作。

输出：
- 测试总数、通过数、失败数；
- T01–T18 每项状态（PASS / FAIL / BLOCKED）；
- 每个失败项的复现步骤和日志；
- 修改文件清单；
- 未解决风险。
```

## Prompt 7 — 演示版本与课程提交材料

```text
现在为 CourseMate 准备稳定的课堂演示版本。不要新增核心功能，不要夸大产品能力。

任务：
1. 确保示例课程、示例 PDF、Mock 问答和 Mock 测验在无网络时也能完成演示；
2. 在设置页明确标出“演示模式”；
3. 真实 AI 模式保留，且可以通过本地 FastAPI + .env 配置启用；
4. 检查启动速度、空状态、加载状态、错误提示、长文本布局；
5. 准备 3 分钟演示流程：课程资料 → AI 提问与页码来源 → 生成 3 道题 → 答错 → 薄弱点 → 针对性复习 → 语音朗读；
6. 生成 docs/DEMO_SCRIPT.md，写出每个屏幕操作和对应口头讲解；
7. 生成 docs/TEST_REPORT.md，记录实际运行过的测试和结果；
8. 生成 docs/ARCHITECTURE.md，说明客户端、后端、RAG、数据持久化和 AI 边界；
9. 生成 docs/AI_USAGE.md，说明 AI 使用位置、Mock 与真实模式的区别、API Key 管理方式；
10. 不要伪造截图、测试结果、性能指标或准确率。尚未完成的内容必须标为未完成。

最后给出：如何在 Xcode 中运行、如何启动后端、如何配置 .env、如何切换演示模式、课堂演示操作顺序。
```

---

# 第四部分：小样本与演示内容准备

## 11. 建议的示例课程内容

课程：**计算机网络（Computer Networks）**

建议制作 5–10 页的虚构课程讲义作为产品内置演示资料，不必把整门课的几十份 PPT 全部导入。

建议覆盖：

1. TCP 慢启动（Slow Start）；
2. 拥塞避免（Congestion Avoidance）；
3. 快速重传与快速恢复（Fast Retransmit / Fast Recovery）；
4. 流量控制与接收窗口（Flow Control / Receive Window）。

注意：示例讲义中的定义和图表应由开发者根据课程实际材料核对。不要让 AI 凭空生成“教师课件原文”。

## 12. 固定演示问题

| 编号 | 问题 | 预期演示点 |
|---|---|---|
| Q1 | 为什么 TCP 慢启动阶段的拥塞窗口会快速增长？ | 有依据的解释 + 来源页码 |
| Q2 | 拥塞窗口和接收窗口有什么区别？ | 对比概念和来源 |
| Q3 | 快速重传与超时重传有什么区别？ | 基于课程资料解释 |
| Q4 | 这份资料是否解释了 TCP Vegas？ | 若资料未涉及，应明确说资料不足 |

## 13. 固定测验主题与数据

至少准备 3 个主题，每个主题 3 道单选题：
- TCP Slow Start；
- Congestion Avoidance；
- Flow Control。

Mock 题库必须固定，方便课堂演示与自动化测试。每个题目包括正确答案、解释和知识点标签。题目答案要由开发者核对，不能把 AI 临时生成的结果当成标准 Ground Truth。

---

# 第五部分：3 分钟演示讲稿参考

> 以下是演示讲稿草案，实际演示应根据最终实现和页面状态修改，不得声称尚未实现的功能已经完成。

大家好，我们的项目叫 CourseMate，也就是课伴，是一款面向大学生期末复习的 AI 学习助手。

在期末复习时，我们经常会遇到两个问题：一是课件和资料很多，想找某个知识点需要花费不少时间；二是看过课件、听过解释，并不代表我们真正掌握了知识。

首先，我进入计算机网络课程。这里可以查看课程资料，也可以打开 PDF。比如我现在正在复习 TCP 拥塞控制，想知道为什么慢启动阶段的拥塞窗口会快速增长。

我把问题发送给课伴。系统会先从课程资料中寻找相关内容，再结合这些内容生成解释。回答下方会显示参考资料和页码，方便我回到原文核对。若资料中没有相关内容，系统也会提示资料不足，而不是随意编造答案。

理解之后，我可以针对 TCP 拥塞控制生成三道练习题。答题提交后，系统会显示正确答案和解析。如果我在慢启动部分答错，学习报告就会把这个知识点标记为需要复习。

接下来，我可以直接点击这个薄弱知识点，再次进入 AI 答疑，并让课伴朗读知识总结。

因此，CourseMate 不只是把大模型放进一个聊天界面，而是把课程资料、知识理解、练习反馈和针对性复习连接成了一个完整的学习闭环。谢谢大家。

---

# 第六部分：项目验收清单

开发最终提交前逐项勾选：

- [ ] 在 iOS Simulator 上可以正常安装、启动和运行；
- [ ] 首页有示例课程和清楚的入口；
- [ ] 能打开预置 PDF；
- [ ] 能通过文件选择器导入 PDF；
- [ ] 能提取 PDF 文本并保留页码；
- [ ] 能通过本地检索找到相关片段；
- [ ] AI 答疑可以展示来源页码；
- [ ] 对资料外问题能提示资料不足；
- [ ] Mock 模式可离线稳定演示；
- [ ] 真实 AI 模式可连接后端（如课程环境允许）；
- [ ] 能生成 3 道单选题；
- [ ] 能提交答案并正确判分；
- [ ] 能统计薄弱知识点；
- [ ] 能从薄弱点跳转到针对性复习；
- [ ] 语音可以播放和停止；
- [ ] 学习记录在重启后仍存在；
- [ ] 错误状态有明确反馈；
- [ ] API Key 未进入 Git 仓库；
- [ ] XCTest 已实际运行并记录结果；
- [ ] T01–T18 已逐项记录 PASS / FAIL / BLOCKED；
- [ ] 3 分钟演示流程已练习；
- [ ] 项目报告、架构说明、测试报告和 AI 使用说明已整理。

**最终原则：先保证一个可重复、可解释、可验证的完整闭环，再考虑额外功能。**
