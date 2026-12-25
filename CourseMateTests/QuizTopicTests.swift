import XCTest
import SwiftData
@testable import CourseMate

final class QuizTopicTests: XCTestCase {
    func testChapterTopicKeepsChapterScope() {
        let chapter = StudyMaterial(
            courseID: UUID(),
            title: "第06章 传输层",
            storedFileName: "test.pdf",
            pageCount: 43
        )

        let topic = QuizTopic.chapter(chapter)

        XCTAssertEqual(topic.materialID, chapter.id)
        XCTAssertEqual(topic.knowledgePoint, "传输层")
        XCTAssertTrue(topic.topic.contains("第06章"))
        XCTAssertEqual(topic.searchQuery, "第06章 传输层")
    }

    func testWeakPointPromptStaysFocusedOnKnowledgePoint() {
        XCTAssertEqual(
            QuizTopic.promptQuestion(for: "物理层与比特差错"),
            "请说明物理层与比特差错"
        )
    }

    func testMockQuizSupportsTransportLayerChapter() async throws {
        let chapter = StudyMaterial(
            courseID: UUID(),
            title: "第06章 传输层",
            storedFileName: "test.pdf",
            pageCount: 43
        )
        let topic = QuizTopic.chapter(chapter)
        let request = QuizGenerateRequest(
            topic: topic.topic,
            questionCount: 3,
            difficulty: "normal",
            context: [
                ChatRequest.ContextItem(
                    chunkID: "c1",
                    materialTitle: "第06章 传输层",
                    pageNumber: 19,
                    text: "慢启动阶段每收到一个 ACK，cwnd 增加 1 个 MSS。"
                )
            ]
        )

        let quiz = try await MockAIService().generateQuiz(request: request)

        XCTAssertEqual(quiz.questions.count, 3)
    }

    func testMockQuizRejectsChaptersWithoutFixedBank() async {        let chapter = StudyMaterial(
            courseID: UUID(),
            title: "第02章 物理层",
            storedFileName: "test.pdf",
            pageCount: 18
        )
        let topic = QuizTopic.chapter(chapter)
        let request = QuizGenerateRequest(
            topic: topic.topic,
            questionCount: 3,
            difficulty: "normal",
            context: [
                ChatRequest.ContextItem(
                    chunkID: "c1",
                    materialTitle: "第02章 物理层",
                    pageNumber: 3,
                    text: "带宽与数据速率。"
                )
            ]
        )

        do {
            _ = try await MockAIService().generateQuiz(request: request)
            XCTFail("演示模式应对无固定题库的章节给出提示")
        } catch let error as QuizGenerationError {
            XCTAssertEqual(error, .unsupportedTopic)
        } catch {
            XCTFail("应抛出 QuizGenerationError，实际为 \(error)")
        }
    }
}
