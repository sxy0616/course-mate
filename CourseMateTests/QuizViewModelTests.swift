import XCTest
import SwiftData
@testable import CourseMate

struct FailingAIService: AIService {
    let message: String

    func chat(request: ChatRequest) async throws -> ChatResponse {
        throw APIClientError.transport(message)
    }

    func generateQuiz(request: QuizGenerateRequest) async throws -> GeneratedQuiz {
        throw APIClientError.transport(message)
    }
}

@MainActor
final class QuizViewModelTests: XCTestCase {
    private var rootDirectory: URL!
    private var paths: AppPaths!
    private var container: ModelContainer!
    private var context: ModelContext!

    override func setUpWithError() throws {
        rootDirectory = FileManager.default.temporaryDirectory
            .appending(path: "QuizViewModelTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: rootDirectory, withIntermediateDirectories: true)
        paths = AppPaths(applicationSupport: rootDirectory)

        let schema = Schema([Course.self, StudyMaterial.self, QuizAttempt.self])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        container = try ModelContainer(for: schema, configurations: [configuration])
        context = ModelContext(container)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: rootDirectory)
    }

    private func makeIndexedCourse() async throws -> Course {
        let course = Course(title: "计算机网络", summary: "测试课程")
        context.insert(course)
        try context.save()

        let materialID = UUID()
        let storedFileName = "\(materialID.uuidString).pdf"
        let pdfURL = paths.materialFileURL(named: storedFileName)
        try paths.ensureDirectoriesExist()
        try TestPDFFactory.makePDF(
            at: pdfURL,
            pageTexts: [
                "TCP Slow Start 慢启动阶段，拥塞窗口 cwnd 每收到一个 ACK 增加 1 个 MSS，每经过一个 RTT 大约翻倍，直到 cwnd 达到 ssthresh。",
                "Congestion Avoidance 拥塞避免阶段，cwnd 每经过一个 RTT 大约增加 1 个 MSS，呈线性增长，ssthresh 是慢启动阈值。",
                "Flow Control 流量控制中，接收窗口 rwnd 由接收方通告，发送窗口取 min(cwnd, rwnd)。"
            ]
        )
        let indexer = MaterialIndexer(paths: paths)
        let result = try await indexer.index(
            materialID: materialID,
            materialTitle: "测试讲义",
            pdfURL: pdfURL
        )
        let material = StudyMaterial(
            id: materialID,
            courseID: course.id,
            title: "测试讲义",
            storedFileName: storedFileName,
            pageCount: result.pageCount,
            indexStatus: MaterialIndexStatus.ready.rawValue
        )
        context.insert(material)
        try context.save()
        return course
    }

    private func makeRequest(topic: String = "TCP Slow Start") -> QuizGenerateRequest {
        QuizGenerateRequest(
            topic: topic,
            questionCount: 3,
            difficulty: "normal",
            context: [
                ChatRequest.ContextItem(
                    chunkID: "chunk-1",
                    materialTitle: "测试讲义",
                    pageNumber: 1,
                    text: "慢启动阶段每收到一个 ACK，cwnd 增加 1 个 MSS。"
                )
            ]
        )
    }

    func testMockQuizIsFixedRepeatableAndStructurallyValid() async throws {
        let service = MockAIService()
        let first = try await service.generateQuiz(request: makeRequest())
        let second = try await service.generateQuiz(request: makeRequest())

        XCTAssertEqual(first, second)
        XCTAssertEqual(first.topic, "TCP Slow Start")
        XCTAssertEqual(first.questions.count, 3)
        for question in first.questions {
            XCTAssertEqual(question.options.count, 4)
            XCTAssertEqual(Set(question.options.map(\.id)).count, 4)
            XCTAssertTrue(question.options.contains(where: { $0.id == question.correctOptionID }))
            XCTAssertFalse(question.explanation.isEmpty)
            XCTAssertFalse(question.knowledgePoint.isEmpty)
            XCTAssertEqual(question.knowledgePoint, "Slow Start")
        }
    }

    func testMockQuizSupportsAllPresetTopics() async throws {
        let service = MockAIService()
        for topic in QuizTopic.presets {
            let quiz = try await service.generateQuiz(request: makeRequest(topic: topic.topic))
            XCTAssertEqual(quiz.questions.count, 3)
            XCTAssertEqual(quiz.questions.first?.knowledgePoint, topic.knowledgePoint)
        }
    }

    func testMockQuizThrowsForInsufficientMaterialAndUnsupportedTopic() async {
        let service = MockAIService()
        let emptyRequest = QuizGenerateRequest(
            topic: "TCP Slow Start",
            questionCount: 3,
            difficulty: "normal",
            context: []
        )
        do {
            _ = try await service.generateQuiz(request: emptyRequest)
            XCTFail("空上下文应当抛出资料不足错误")
        } catch {
            XCTAssertEqual(error as? QuizGenerationError, .insufficientMaterial)
        }

        do {
            _ = try await service.generateQuiz(request: makeRequest(topic: "未支持的知识点"))
            XCTFail("未知主题应当抛出错误")
        } catch {
            XCTAssertEqual(error as? QuizGenerationError, .unsupportedTopic)
        }
    }

    func testGenerateSubmitPersistAndPreventDuplicateSubmit() async throws {
        let course = try await makeIndexedCourse()
        let viewModel = QuizViewModel(paths: paths, indexer: MaterialIndexer(paths: paths))

        await viewModel.generateQuiz(courseID: course.id, mode: .demo, modelContext: context)

        XCTAssertNil(viewModel.errorMessage)
        let quiz = try XCTUnwrap(viewModel.generatedQuiz)
        XCTAssertEqual(quiz.questions.count, 3)
        XCTAssertFalse(viewModel.hasSubmitted)
        XCTAssertFalse(viewModel.isAllAnswered)

        // 第 1 题故意选错，其余两题选对
        let first = quiz.questions[0]
        let wrongOption = try XCTUnwrap(first.options.first(where: { $0.id != first.correctOptionID }))
        viewModel.selectAnswer(optionID: wrongOption.id, for: first)
        for question in quiz.questions.dropFirst() {
            viewModel.selectAnswer(optionID: question.correctOptionID, for: question)
        }
        XCTAssertTrue(viewModel.isAllAnswered)

        viewModel.submit(courseID: course.id, modelContext: context)

        XCTAssertTrue(viewModel.hasSubmitted)
        XCTAssertTrue(viewModel.savedAttemptSuccessfully)
        XCTAssertEqual(viewModel.gradeResult?.correctCount, 2)
        XCTAssertEqual(viewModel.gradeResult?.score, 67)
        XCTAssertEqual(viewModel.gradeResult?.incorrectKnowledgePoints, ["Slow Start"])

        // 重复提交不能产生第二条记录
        viewModel.submit(courseID: course.id, modelContext: context)
        XCTAssertEqual(try context.fetch(FetchDescriptor<QuizAttempt>()).count, 1)

        let reloadedContext = ModelContext(container)
        let attempts = try reloadedContext.fetch(FetchDescriptor<QuizAttempt>())
        XCTAssertEqual(attempts.count, 1)
        let attempt = try XCTUnwrap(attempts.first)
        XCTAssertEqual(attempt.courseID, course.id)
        XCTAssertEqual(attempt.topic, "TCP Slow Start")
        XCTAssertEqual(attempt.score, 67)
        XCTAssertEqual(attempt.correctCount, 2)
        XCTAssertEqual(attempt.totalQuestions, 3)
        XCTAssertEqual(attempt.records.count, 3)
        XCTAssertEqual(attempt.weakPoints, ["Slow Start"])

        let summary = QuizAnalyzer.summary(from: attempts)
        XCTAssertEqual(summary.attemptCount, 1)
        XCTAssertEqual(summary.averageAccuracy, 67)
        XCTAssertEqual(summary.weakPoints.map(\.knowledgePoint), ["Slow Start"])
    }

    func testRealModeFailureShowsErrorWithoutFallbackQuiz() async throws {
        let course = try await makeIndexedCourse()
        let viewModel = QuizViewModel(
            paths: paths,
            indexer: MaterialIndexer(paths: paths),
            mockService: MockAIService(),
            remoteService: FailingAIService(message: "无法连接到本地后端服务")
        )

        await viewModel.generateQuiz(courseID: course.id, mode: .real, modelContext: context)

        XCTAssertNil(viewModel.generatedQuiz)
        XCTAssertFalse(viewModel.isLoading)
        let message = try XCTUnwrap(viewModel.errorMessage)
        XCTAssertTrue(message.contains("无法连接到本地后端服务"))
        XCTAssertTrue(message.contains("演示模式"))
        XCTAssertTrue(try context.fetch(FetchDescriptor<QuizAttempt>()).isEmpty)
    }
}
