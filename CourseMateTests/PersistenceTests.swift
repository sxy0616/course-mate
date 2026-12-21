import XCTest
import SwiftData
@testable import CourseMate

@MainActor
final class PersistenceTests: XCTestCase {
    private var rootDirectory: URL!

    override func setUpWithError() throws {
        rootDirectory = FileManager.default.temporaryDirectory
            .appending(path: "PersistenceTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: rootDirectory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: rootDirectory)
    }

    func testAllModelsPersistAcrossContainerReopen() throws {
        let storeURL = rootDirectory.appending(path: "CourseMate.store")
        let schema = Schema([Course.self, StudyMaterial.self, ChatMessage.self, QuizAttempt.self])

        let courseID = UUID()
        let materialID = UUID()
        let quizQuestion = QuizQuestion(
            id: "persist-q1",
            knowledgePoint: "Slow Start",
            question: "慢启动阶段 cwnd 如何增长？",
            options: [
                QuizOption(id: "A", text: "指数增长"),
                QuizOption(id: "B", text: "线性增长"),
                QuizOption(id: "C", text: "不变"),
                QuizOption(id: "D", text: "下降")
            ],
            correctOptionID: "A",
            explanation: "每 RTT 约翻倍。"
        )

        do {
            let configuration = ModelConfiguration(schema: schema, url: storeURL)
            let container = try ModelContainer(for: schema, configurations: [configuration])
            let context = ModelContext(container)

            context.insert(Course(id: courseID, title: "计算机网络", summary: "持久化测试课程"))
            context.insert(
                StudyMaterial(
                    id: materialID,
                    courseID: courseID,
                    title: "测试讲义",
                    storedFileName: "\(materialID.uuidString).pdf",
                    pageCount: 3,
                    indexStatus: MaterialIndexStatus.ready.rawValue
                )
            )
            context.insert(
                ChatMessage(
                    courseID: courseID,
                    role: .assistant,
                    content: "持久化回答",
                    sources: [
                        ChatSourceReference(
                            id: "persist-source-1",
                            materialID: materialID,
                            materialTitle: "测试讲义",
                            pageNumber: 2
                        )
                    ]
                )
            )
            context.insert(
                QuizAttempt(
                    courseID: courseID,
                    topic: "TCP Slow Start",
                    score: 67,
                    totalQuestions: 3,
                    correctCount: 2,
                    records: [
                        QuizAnswerRecord(
                            question: quizQuestion,
                            selectedOptionID: "B",
                            isCorrect: false
                        )
                    ],
                    weakPoints: ["Slow Start"]
                )
            )
            try context.save()
        }

        let reopenedConfiguration = ModelConfiguration(schema: schema, url: storeURL)
        let reopenedContainer = try ModelContainer(for: schema, configurations: [reopenedConfiguration])
        let reopenedContext = ModelContext(reopenedContainer)

        let courses = try reopenedContext.fetch(FetchDescriptor<Course>())
        XCTAssertEqual(courses.count, 1)
        XCTAssertEqual(courses.first?.id, courseID)
        XCTAssertEqual(courses.first?.title, "计算机网络")

        let materials = try reopenedContext.fetch(FetchDescriptor<StudyMaterial>())
        XCTAssertEqual(materials.count, 1)
        XCTAssertEqual(materials.first?.id, materialID)
        XCTAssertEqual(materials.first?.status, .ready)
        XCTAssertEqual(materials.first?.pageCount, 3)

        let messages = try reopenedContext.fetch(FetchDescriptor<ChatMessage>())
        XCTAssertEqual(messages.count, 1)
        XCTAssertEqual(messages.first?.content, "持久化回答")
        XCTAssertEqual(messages.first?.chatRole, .assistant)
        XCTAssertEqual(messages.first?.sources.first?.pageNumber, 2)
        XCTAssertEqual(messages.first?.sources.first?.materialID, materialID)

        let attempts = try reopenedContext.fetch(FetchDescriptor<QuizAttempt>())
        XCTAssertEqual(attempts.count, 1)
        XCTAssertEqual(attempts.first?.score, 67)
        XCTAssertEqual(attempts.first?.records.first?.question.id, "persist-q1")
        XCTAssertEqual(attempts.first?.records.first?.selectedOptionID, "B")
        XCTAssertEqual(attempts.first?.weakPoints, ["Slow Start"])
    }

    func testLivePathsUseApplicationSupportDirectory() {
        let paths = AppPaths.live()
        XCTAssertTrue(paths.applicationSupport.path.contains("Application Support"))
        XCTAssertTrue(paths.materialsDirectory.path.hasPrefix(paths.applicationSupport.path))
        XCTAssertTrue(paths.indexesDirectory.path.hasPrefix(paths.applicationSupport.path))
        XCTAssertEqual(paths.materialFileURL(named: "abc.pdf").lastPathComponent, "abc.pdf")
        XCTAssertEqual(paths.indexFileURL(for: UUID()).pathExtension, "json")
    }
}
