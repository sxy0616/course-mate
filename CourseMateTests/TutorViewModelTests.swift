import XCTest
import SwiftData
@testable import CourseMate

private final class SpyAIService: AIService, @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0

    let response: ChatResponse
    let error: Error?

    init(
        response: ChatResponse = ChatResponse(answer: "spy answer", insufficientEvidence: false),
        error: Error? = nil
    ) {
        self.response = response
        self.error = error
    }

    var chatCallCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return count
    }

    private func increment() {
        lock.lock()
        count += 1
        lock.unlock()
    }

    func chat(request: ChatRequest) async throws -> ChatResponse {
        increment()
        if let error {
            throw error
        }
        return response
    }

    func generateQuiz(request: QuizGenerateRequest) async throws -> GeneratedQuiz {
        throw QuizGenerationError.unsupportedTopic
    }
}

private actor BlockingAIService: AIService {
    private(set) var chatCallCount = 0
    private var continuation: CheckedContinuation<ChatResponse, Error>?
    private let response: ChatResponse

    init(response: ChatResponse = ChatResponse(answer: "阻塞后的回答", insufficientEvidence: false)) {
        self.response = response
    }

    func chat(request: ChatRequest) async throws -> ChatResponse {
        chatCallCount += 1
        return try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
        }
    }

    func generateQuiz(request: QuizGenerateRequest) async throws -> GeneratedQuiz {
        throw QuizGenerationError.unsupportedTopic
    }

    func release() {
        continuation?.resume(returning: response)
        continuation = nil
    }
}

@MainActor
final class TutorViewModelTests: XCTestCase {
    private var rootDirectory: URL!
    private var paths: AppPaths!
    private var container: ModelContainer!
    private var context: ModelContext!

    override func setUpWithError() throws {
        rootDirectory = FileManager.default.temporaryDirectory
            .appending(path: "TutorViewModelTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: rootDirectory, withIntermediateDirectories: true)
        paths = AppPaths(applicationSupport: rootDirectory)

        let schema = Schema([Course.self, StudyMaterial.self, ChatMessage.self])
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
                "TCP Slow Start 慢启动阶段，拥塞窗口 cwnd 每收到一个 ACK 增加 1 个 MSS，每经过一个 RTT 大约翻倍。",
                "Fast Retransmit 快速重传由连续收到 3 个重复 ACK 触发，发送方立即重传丢失的报文段。",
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

    private func fetchMessages() throws -> [ChatMessage] {
        try context.fetch(
            FetchDescriptor<ChatMessage>(sortBy: [SortDescriptor(\.createdAt, order: .forward)])
        )
    }

    func testDemoAndRealModesCallCorrespondingService() async throws {
        let course = try await makeIndexedCourse()
        let mockSpy = SpyAIService(
            response: ChatResponse(answer: "演示模式回答", insufficientEvidence: false)
        )
        let remoteSpy = SpyAIService(
            response: ChatResponse(answer: "真实模式回答", insufficientEvidence: false)
        )
        let viewModel = TutorViewModel(
            paths: paths,
            indexer: MaterialIndexer(paths: paths),
            mockService: mockSpy,
            remoteService: remoteSpy
        )

        await viewModel.send(
            question: "TCP 慢启动阶段拥塞窗口为什么增长快？",
            courseID: course.id,
            existingMessages: [],
            mode: .demo,
            modelContext: context
        )

        XCTAssertNil(viewModel.errorMessage)
        XCTAssertEqual(mockSpy.chatCallCount, 1)
        XCTAssertEqual(remoteSpy.chatCallCount, 0)
        var messages = try fetchMessages()
        XCTAssertEqual(messages.count, 2)
        let demoAssistant = try XCTUnwrap(messages.first(where: { $0.chatRole == .assistant }))
        XCTAssertEqual(demoAssistant.content, "演示模式回答")
        XCTAssertFalse(demoAssistant.sources.isEmpty)

        await viewModel.send(
            question: "TCP 流量控制中 rwnd 是什么？",
            courseID: course.id,
            existingMessages: messages,
            mode: .real,
            modelContext: context
        )

        XCTAssertNil(viewModel.errorMessage)
        XCTAssertEqual(mockSpy.chatCallCount, 1)
        XCTAssertEqual(remoteSpy.chatCallCount, 1)
        messages = try fetchMessages()
        XCTAssertEqual(messages.count, 4)
        let realAssistant = try XCTUnwrap(messages.last(where: { $0.chatRole == .assistant }))
        XCTAssertEqual(realAssistant.content, "真实模式回答")
        XCTAssertFalse(realAssistant.sources.isEmpty)
    }

    func testRealModeFailureShowsErrorAndRetryDoesNotDuplicateUserMessage() async throws {
        let course = try await makeIndexedCourse()
        let mockSpy = SpyAIService(
            response: ChatResponse(answer: "演示模式重试回答", insufficientEvidence: false)
        )
        let remoteSpy = SpyAIService(error: APIClientError.transport("无法连接到本地后端服务"))
        let viewModel = TutorViewModel(
            paths: paths,
            indexer: MaterialIndexer(paths: paths),
            mockService: mockSpy,
            remoteService: remoteSpy
        )

        await viewModel.send(
            question: "TCP 慢启动阶段拥塞窗口为什么增长快？",
            courseID: course.id,
            existingMessages: [],
            mode: .real,
            modelContext: context
        )

        XCTAssertEqual(remoteSpy.chatCallCount, 1)
        XCTAssertEqual(mockSpy.chatCallCount, 0)
        var messages = try fetchMessages()
        XCTAssertEqual(messages.count, 1)
        XCTAssertEqual(messages.first?.chatRole, .user)
        let errorMessage = try XCTUnwrap(viewModel.errorMessage)
        XCTAssertTrue(errorMessage.contains("无法连接到本地后端服务"))
        XCTAssertTrue(errorMessage.contains("演示模式"))
        XCTAssertTrue(viewModel.canRetryLastFailedPrompt)
        XCTAssertFalse(viewModel.isSending)

        await viewModel.retryLastFailedPrompt(mode: .demo, modelContext: context)

        messages = try fetchMessages()
        XCTAssertEqual(messages.count, 2)
        XCTAssertEqual(messages.filter { $0.chatRole == .user }.count, 1)
        XCTAssertEqual(messages.first(where: { $0.chatRole == .assistant })?.content, "演示模式重试回答")
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertFalse(viewModel.canRetryLastFailedPrompt)
        XCTAssertEqual(mockSpy.chatCallCount, 1)
        XCTAssertEqual(remoteSpy.chatCallCount, 1)
    }

    func testDuplicateSendWhileSendingIsIgnored() async throws {
        let course = try await makeIndexedCourse()
        let blockingService = BlockingAIService()
        let viewModel = TutorViewModel(
            paths: paths,
            indexer: MaterialIndexer(paths: paths),
            mockService: blockingService,
            remoteService: blockingService
        )
        let question = "TCP 慢启动阶段拥塞窗口为什么增长快？"

        let firstSend = Task {
            await viewModel.send(
                question: question,
                courseID: course.id,
                existingMessages: [],
                mode: .demo,
                modelContext: context
            )
        }

        var callCount = 0
        for _ in 0..<200 {
            callCount = await blockingService.chatCallCount
            if callCount > 0 { break }
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTAssertEqual(callCount, 1)
        XCTAssertTrue(viewModel.isSending)

        await viewModel.send(
            question: question,
            courseID: course.id,
            existingMessages: [],
            mode: .demo,
            modelContext: context
        )

        let callCountAfterSecondSend = await blockingService.chatCallCount
        XCTAssertEqual(callCountAfterSecondSend, 1)
        let pendingMessages = try fetchMessages()
        XCTAssertEqual(pendingMessages.filter { $0.chatRole == .user }.count, 1)

        await blockingService.release()
        await firstSend.value

        let finalMessages = try fetchMessages()
        XCTAssertEqual(finalMessages.count, 2)
        XCTAssertFalse(viewModel.isSending)
        XCTAssertNil(viewModel.errorMessage)
    }

    func testIrrelevantQuestionSkipsAIServiceAndReturnsInsufficientAnswer() async throws {
        let course = try await makeIndexedCourse()
        let mockSpy = SpyAIService()
        let remoteSpy = SpyAIService()
        let viewModel = TutorViewModel(
            paths: paths,
            indexer: MaterialIndexer(paths: paths),
            mockService: mockSpy,
            remoteService: remoteSpy
        )

        await viewModel.send(
            question: "这份资料是否解释了 TCP Vegas？",
            courseID: course.id,
            existingMessages: [],
            mode: .demo,
            modelContext: context
        )

        XCTAssertNil(viewModel.errorMessage)
        XCTAssertEqual(mockSpy.chatCallCount, 0)
        XCTAssertEqual(remoteSpy.chatCallCount, 0)
        let messages = try fetchMessages()
        XCTAssertEqual(messages.count, 2)
        let assistant = try XCTUnwrap(messages.first(where: { $0.chatRole == .assistant }))
        XCTAssertTrue(assistant.content.contains("没有提供足够依据"))
        XCTAssertTrue(assistant.sources.isEmpty)
    }
}
