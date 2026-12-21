# CourseMate 开发进度

> 按 `CourseMate_TRAE_Implementation_Pack.md` 的分阶段纪律维护本文件。每个阶段完成后更新「已完成 / 未完成 / 测试结果 / 风险」。

## 阶段总览

| 阶段 | 内容 | 状态 |
|---|---|---|
| Gate 0 | 环境检查（Xcode / Simulator） | 已完成 |
| 前驱准备 | 目录骨架、文档、Git 仓库初始化 | 已完成 |
| Prompt 1 | 项目骨架与规格文档（Xcode 工程、SwiftUI 骨架） | 未开始 |
| Prompt 2 | PDF 资料库与本地索引 | 未开始 |
| Prompt 3 | 检索服务与 AI 答疑（先 Mock，后 Remote） | 未开始 |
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
├── CourseMate/                 # iOS 客户端源码根（后续在此创建 Xcode 工程）
│   ├── App/                    # CourseMateApp.swift、AppContainer.swift
│   ├── Models/                 # Course / StudyMaterial / ChatMessage / QuizAttempt
│   │   └── DTO/                # TextChunk / QuizQuestion 等 DTO
│   ├── Services/               # PDFTextExtractor / MaterialIndexer / KeywordRetriever / AIService / SpeechService / APIClient
│   ├── ViewModels/             # Course / Tutor / Quiz / StudyReport ViewModel
│   ├── Views/                  # Home / Materials / Tutor / Quiz / Report / Settings
│   ├── Resources/SampleCourse/ # 示例课程 PDF 与元数据
│   └── Tests/                  # KeywordRetriever / PDFTextExtractor / QuizScoring / Persistence 测试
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

## 当前状态（前驱准备阶段）

- 已完成：
  - 创建 iOS 与后端目录骨架（仅目录占位，无业务代码、未创建 Xcode 工程）
  - 复制实施基准文档 `CourseMate_TRAE_Implementation_Pack.md`
  - 添加 `.gitignore`（忽略 `.env` 与 Xcode/Python 产物）和 `backend/.env.example`
  - 初始化 Git 仓库并推送至 GitHub
- 未完成：Prompt 1–7 全部功能
- 测试结果：尚未编写测试（前驱准备阶段无代码）
- 风险：无
