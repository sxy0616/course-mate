# CourseMate 测试报告（Prompt 7）

> 记录实际执行过的命令、结果与手工验证范围。未执行的项明确写「未复测」，不伪造通过。

## 1. 环境

- macOS 27.2.1（Build 26B131）
- Xcode 27.2（Build 27B52）
- iOS Simulator：iPhone 18 Pro，iOS 27.2，UDID `2C88F599-548A-4FCA-807D-142090B2F277`
- 后端：Python 3.9.6（`backend/.venv`）、FastAPI 1.0.0、uvicorn 监听 `127.0.0.1:8000`
- 真实模型：DeepSeek `deepseek-chat`（OpenAI 兼容接口）

## 2. 自动化测试

### 2.1 iOS XCTest

```bash
xcodebuild test \
  -project CourseMate.xcodeproj \
  -scheme CourseMate \
  -destination 'platform=iOS Simulator,id=2C88F599-548A-4FCA-807D-142090B2F277' \
  -derivedDataPath /tmp/CourseMateBuild \
  -only-testing:CourseMateTests
```

结果：`Executed 65 tests, with 0 failures` / `** TEST SUCCEEDED **`（2026-12-25）

| 测试套件 | 数量 | 覆盖内容 |
|---|---:|---|
| APIClientTests | 6 | 请求编码、HTTP 错误、超时、坏 JSON |
| KeywordRetrieverTests | 12 | 中文二分词、覆盖率、英文短语、聚焦提示词命中 |
| MaterialIndexerTests | 6 | 页面分块、索引 JSON 读写 |
| MaterialLibraryViewModelTests | 6 | 导入、损坏 PDF、删除与失败反馈 |
| PDFTextExtractorTests | 6 | 正常 PDF、缺失文件、损坏 PDF、空文件 |
| PersistenceTests | 2 | 四类模型跨磁盘容器重启恢复、AppPaths 目录 |
| QuizGraderTests | 9 | 判分、薄弱点规则、统计 |
| QuizViewModelTests | 5 | 出题、重复提交、保存失败 |
| SpeechServiceTests | 3 | 朗读状态切换、停止 |
| TutorViewModelTests | 4 | 模式路由、失败重试、并发发送、资料外问题 |
| QuizTopicTests | 4 | 章节范围、薄弱点提示词、Mock 题库边界 |
| MarkdownTextTests | 2 | Markdown 星号渲染、纯文本朗读 |

### 2.2 后端 pytest

```bash
cd backend
.venv/bin/python -m pytest -q
```

结果：`42 passed`（2026-12-25）

覆盖：健康检查、聊天接口、出题接口、LLM 服务、JSON 解析、错误映射、参数校验。

## 3. 手工回归（T01–T18）

> Prompt 6 阶段已在模拟器逐项执行并记录。之后进行了 UI 改版、按章出题、来源页码与 Markdown 修复；下表「改版后」列只标注实际重新验证过的项，未重新执行的项不写成 PASS。

| 编号 | 场景 | Prompt 6 回归 | UI 改版后 |
|---|---|---|---|
| T01 | 首次启动显示示例课程 | PASS | PASS（截图核对） |
| T02 | 8 份讲义可检索与页数 | PASS | PASS（8 份 / 238 页） |
| T03 | PDF 阅读翻页 | PASS | PASS |
| T04 | 通过文件选择器导入 PDF | PASS | 未复测（逻辑未改） |
| T05 | 空白 / 损坏 PDF 提示 | PASS | 未复测（逻辑未改） |
| T06 | 资料内问题返回页码来源 | PASS | PASS（真实 AI） |
| T07 | 资料外问题提示资料不足 | PASS | 未复测（逻辑未改） |
| T08 | 重复发送不重复写入 | PASS | 未复测（单测覆盖） |
| T09 | 断网/后端停止错误提示与重试 | PASS | 未复测（逻辑未改） |
| T10 | 生成 3 道单选题 | PASS | PASS（真实 AI 按章出题；后端停止时演示模式出题成功） |
| T11 | 提交判分与逐题解析 | PASS | 未复测（单测覆盖） |
| T12 | 薄弱点统计与复习记录 | PASS | PASS（67 分、2 个薄弱点） |
| T13 | 薄弱点跳转到针对性复习 | PASS | PASS（物理层 → 第02章 p2 + 第04章 p2/4；TCP 可靠性 → 第06章 p2/6/8） |
| T14 | 语音朗读与停止 | PASS | 未复测（逻辑未改） |
| T15 | 重启后记录保留 | PASS | 未复测（单测覆盖） |
| T16 | 演示模式标签明确 | PASS | PASS（首页/答疑/练习/设置） |
| T17 | 真实 AI 模式可用 | PASS | PASS（`/health` 正常、真实答疑与出题成功） |
| T18 | 清除记录二次确认 | PASS | 未复测（逻辑未改） |

### 3.1 改版后新增的实测项

- 来源页码跳转：点击「第 24 页」来源，阅读器直接停在 24 / 43 页。
- 按章出题：选择第 06 章生成 3 题，题目内容限定传输层。
- 薄弱点复习命中：物理层与比特差错 → 第02章第 2 页 + 第04章第 2/4 页；TCP 可靠性 → 第06章第 2/6/8 页。
- Markdown 渲染：旧回答中的 `**` 标记显示为正常标题样式，无裸露星号。
- 真实回答纯文本：接口返回 `含星号: False`。

## 4. 离线演示验证

- 代码路径：AI 模式为「演示模式」时，`TutorViewModel` / `QuizViewModel` 均选择 `MockAIService`，不构造网络请求；索引、检索、判分全部在本地完成。
- 实测（2026-12-25）：停止本地 FastAPI（`/health` 不可达）后，重新启动 App，确认设置页为「当前 AI 模式：演示模式」；进入知识点练习选择第 06 章，成功生成 3 道固定题库题目（慢启动相关），全程无网络错误。
- 模式切换：在练习页与设置页之间切换真实 / 演示模式，练习页徽章与说明会立即更新；重启 App 后模式保持上次选择。
- 说明：未关闭 Wi-Fi 做物理断网复测；本项目的唯一后端依赖是 `127.0.0.1:8000`，停止后端已覆盖演示路径的网络依赖。`设置` 页健康检查在后端未启动时只显示检测失败，不影响演示模式使用。

## 5. 观感与边界检查

- 启动：冷启动可正常进入首页，示例课程与 8 份讲义自动就绪；未记录具体毫秒数。
- 空状态：复习记录无数据时显示说明文案，不再跳转出题页。
- 加载状态：索引、答疑、出题均有进度提示；重复点击发送/提交会被拦截。
- 错误提示：网络失败、索引失败、导入失败、删除失败均有中文提示与重试/关闭入口。
- 长文本：答疑长回答、解析与来源列表可滚动；Markdown 渲染后布局正常。
- 已知警告：`AVAudioSession` 激活存在主线程警告，未观察到功能异常。

## 6. 失败项与复现日志

本轮自动化与手工验证未出现失败项，无失败复现日志。

## 7. 风险与未完成项

1. TTS 仅验证按钮状态与停止逻辑，未做录音回放听音确认。
2. UI 改版后未重新执行 T04/T05/T07/T08/T09/T11/T14/T15/T18 的完整手工流程；这些路径逻辑未改动，部分由单元测试覆盖。
3. 真实 AI 依赖本地后端与 `.env` 密钥；课堂环境不可用时只能使用演示模式。
4. 演示模式固定题库目前仅覆盖「第 06 章 传输层」，其他章节会提示切换真实 AI。
5. 实际录屏文件约 1 分 46 秒，短于 3 分钟脚本；需按 `DEMO_SCRIPT.md` 补录或现场讲解补足。
