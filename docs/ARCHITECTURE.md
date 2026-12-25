# CourseMate 架构说明（Prompt 7）

## 1. 总体结构

```text
┌──────────────────────────── iOS App（SwiftUI + SwiftData） ────────────────────────────┐
│  视图层 Views                                                                          │
│    首页 / 课程详情 / 资料库 / PDF 阅读器 / AI 答疑 / 知识点练习 / 复习记录 / 设置        │
│        │                                                                               │
│  ViewModel 层（@Observable @MainActor）                                                 │
│    TutorViewModel / QuizViewModel / MaterialLibraryViewModel                           │
│        │                                                                               │
│  服务层 Services                                                                       │
│    PDFTextExtractor → TextChunker → MaterialIndexer → KeywordRetriever                 │
│    CourseMaterialProvider（统一索引与检索入口）                                          │
│    AIService：MockAIService / RemoteAIService（APIClient）                              │
│    QuizGrader / SpeechService / SampleCourseSeeder                                      │
│        │                                                                               │
│  持久化                                                                                │
│    SwiftData：Course / StudyMaterial / ChatMessage / QuizAttempt                        │
│    文件：Application Support/Materials/*.pdf、Application Support/Indexes/*.json        │
└────────────────────────────────────────────────────────────────────────────────────────┘
                                   │ 仅在「真实 AI」模式
                                   ▼ HTTP 127.0.0.1:8000
┌──────────────────────────── 本地 FastAPI 后端 ────────────────────────────────────────┐
│  GET  /health                    返回服务状态与是否已配置 LLM 参数                      │
│  POST /api/v1/chat               根据 1–3 个资料片段生成回答                            │
│  POST /api/v1/quizzes/generate   根据最多 3–5 个片段生成 3 道单选题                      │
│        │                                                                               │
│  LLMService：OpenAI 兼容客户端（DeepSeek），读取 backend/.env                          │
│  统一错误映射：503 未配置 / 502 模型不可用或输出非法 / 422 资料不足或参数错误            │
└────────────────────────────────────────────────────────────────────────────────────────┘
```

客户端不保存任何模型密钥；演示模式完全不访问网络。

## 2. 客户端分层

### 2.1 App 与依赖注入

- `CourseMateApp` 创建 `AppContainer`，通过 `.environment` 与 `.modelContainer` 注入全局依赖。
- `AppContainer` 负责：
  - 创建 SwiftData `ModelContainer`（磁盘 `default.store`）。
  - 初始化 `AppPaths`、`MaterialIndexer`、`SpeechService`。
  - 读取/保存 AI 模式（`UserDefaults` key：`coursemate.aiMode`，默认演示模式）。
  - 启动引导 `SampleCourseSeeder`：若没有课程，则创建示例课程并复制 8 份讲义到沙盒。

### 2.2 视图与 ViewModel

- 视图只负责展示与导航；网络、索引、保存等逻辑放在 ViewModel 或 Service。
- `TutorViewModel`：发送问题、保存消息、失败重试、加载阶段提示。
- `QuizViewModel`：章节选择、出题、选项状态、提交判分、保存记录。
- `MaterialLibraryViewModel`：导入 PDF、索引状态、删除资料、错误文案。

## 3. 数据持久化

### 3.1 SwiftData 模型

| 模型 | 关键字段 | 用途 |
|---|---|---|
| `Course` | id、title、summary、createdAt | 示例课程 |
| `StudyMaterial` | id、courseID、title、storedFileName、pageCount、importedAt、indexStatus | 讲义与索引状态（pending / indexing / ready / failed） |
| `ChatMessage` | id、courseID、role、content、sourcePagesJSON、createdAt | 答疑历史与来源页码 |
| `QuizAttempt` | id、courseID、topic、score、correctCount、totalQuestions、questionsAndAnswersJSON、weakPointsJSON、createdAt | 每次测验结果、逐题记录与薄弱点 |

来源与题目明细以 JSON 字符串存入模型，避免为展示型数据引入过多关联表。

### 3.2 文件存储

- 讲义：`Library/Application Support/Materials/<UUID>.pdf`
- 索引：`Library/Application Support/Indexes/<UUID>.json`（`[TextChunk]`，字段：id、materialID、materialTitle、pageNumber、content）
- 删除资料时同时删除 PDF 与索引 JSON；删除失败会保留资料并提示原因。

### 3.3 重启恢复

- SwiftData 使用磁盘容器，结束进程后重新启动可恢复课程、对话、测验与资料状态。
- 索引 JSON 独立于数据库，资料状态为 `ready` 时可直接加载，无需重新解析 PDF。

## 4. 本地 RAG（检索增强生成）

### 4.1 索引流程

```text
PDF → PDFTextExtractor（PDFKit 逐页取文字，保留页码）
    → TextChunker（按页切块，单块最多 600 字，超长行按标点断开）
    → MaterialIndexer（写入 Indexes/<UUID>.json，标记 ready）
```

- 首次索引在打开资料库或首次答疑/出题前触发。
- 空白 PDF、损坏 PDF、缺失文件会标记 `failed` 并给出可理解提示，不阻塞其他资料。

### 4.2 检索流程

`KeywordRetriever` 为纯本地关键词检索，不依赖向量库：

1. 文本归一化（大小写、全半角、变音符号）。
2. 英文按单词切分，过滤停用词；中文先过滤停用词，再按连续汉字切分，长度 > 2 的片段转成二分词（bigram）。
3. 对每个片段计算覆盖率（命中词数 / 查询词数，要求 ≥ 60%）与总分（覆盖率 × 10 + 命中次数权重 + 英文短语加权，最低 6 分）。
4. 最多返回 3 个片段，按分数降序、页码升序排列。

设计取舍：二分词保证中文无需分词库即可工作，代价是长句可能引入噪声，因此答疑与薄弱点提示词都尽量只保留知识点本身。

### 4.3 生成与引用

- 答疑：检索最多 3 个片段 → 作为上下文发送给 AI → 回答保存到 `ChatMessage`，来源页码保存为 JSON。
- 出题：选择章节后，仅在该章讲义内检索（`QuizTopic.materialID` 限定），最多取 5 个片段生成 3 道单选题。
- 回答只允许引用片段中出现的材料名称与页码；资料不足时必须输出固定提示语。
- 客户端把 Markdown 行内标记渲染为富文本，语音朗读使用去标记纯文本。

## 5. AI 边界

| 能力 | 是否由 AI 完成 | 说明 |
|---|---|---|
| 文本抽取、分块、索引 | 否 | PDFKit + 本地代码 |
| 相关片段检索 | 否 | 本地关键词检索，不发网络请求 |
| 生成回答 | 是（真实模式） | 只接收 1–3 个片段，不接收整份 PDF |
| 生成题目 | 是（真实模式） | 只接收所选章节的片段；服务端会打乱选项顺序 |
| 判分、薄弱点统计 | 否 | `QuizGrader` / `QuizAnalyzer` 规则计算 |
| 语音朗读 | 否 | 系统 `AVSpeechSynthesizer` |

失败策略：

- 真实 AI 失败时展示错误与「重试」，不写入伪造回答；重试复用同一失败请求，不重复写用户消息。
- 后端未配置密钥返回 503，模型异常返回 502，输出格式非法返回 502，资料不足返回 422，客户端展示中文提示。
- 演示模式使用本地固定样例与固定题库，不访问网络。

## 6. 关键交互路径

```text
答疑：
用户输入 → 校验非空/非发送中 → 保存用户消息 → 确保索引
        → 本地检索（最多 3 段）→ 无结果则回答「资料不足」
        → 选择 AIService（demo=mock / real=remote）
        → 保存助手消息与来源 → 失败则保留可重试请求

出题：
选择章节 → 限定本章资料 → 检索（最多 5 段）→ 生成 3 题
        → 选项作答（防重复提交）→ 判分（每题 1 分，折算百分制）
        → 保存 QuizAttempt → 复习记录聚合薄弱点

朗读：
点击朗读 → 停止其他朗读 → 系统 TTS 播放 → 再次点击停止 / 离开页面自动停止
```

## 7. 目录速览

```text
CourseMate/
├── CourseMate/
│   ├── App/            # 入口、依赖容器、Tab 结构
│   ├── Models/         # SwiftData 模型、DTO、QuizTopic
│   ├── Services/       # 索引、检索、AI、判分、语音、路径、示例数据
│   ├── ViewModels/     # 答疑 / 练习 / 资料库
│   ├── Views/          # 页面与通用组件（主题、徽章、反馈条、Markdown）
│   └── Resources/      # LocalHandouts（8 份讲义）、SampleCourse
├── CourseMateTests/    # XCTest
└── backend/
    ├── app/            # main、routers、schemas、services、errors、config
    └── tests/          # pytest
```
