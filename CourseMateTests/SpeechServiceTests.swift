import XCTest
@testable import CourseMate

@MainActor
final class SpeechServiceTests: XCTestCase {
    func testToggleWithEmptyTextReportsErrorAndDoesNotSpeak() {
        let service = SpeechService()

        service.toggleSpeaking(id: "empty", text: "   \n  ")

        XCTAssertNil(service.speakingItemID)
        XCTAssertFalse(service.isSpeaking)
        XCTAssertEqual(service.errorMessage, "暂无可朗读的文本。")

        service.clearError()
        XCTAssertNil(service.errorMessage)
    }

    func testToggleSameItemStartsThenStops() {
        let service = SpeechService()

        service.toggleSpeaking(id: "answer-1", text: "这是朗读测试文本。")
        XCTAssertEqual(service.speakingItemID, "answer-1")
        XCTAssertTrue(service.isSpeaking(id: "answer-1"))

        service.toggleSpeaking(id: "answer-1", text: "这是朗读测试文本。")
        XCTAssertNil(service.speakingItemID)
        XCTAssertFalse(service.isSpeaking)
    }

    func testSwitchingToAnotherItemStopsPreviousAndStopResetsState() {
        let service = SpeechService()

        service.toggleSpeaking(id: "a", text: "第一段内容。")
        service.toggleSpeaking(id: "b", text: "第二段内容。")

        XCTAssertEqual(service.speakingItemID, "b")
        XCTAssertFalse(service.isSpeaking(id: "a"))
        XCTAssertTrue(service.isSpeaking(id: "b"))

        service.stop()
        XCTAssertNil(service.speakingItemID)
        XCTAssertFalse(service.isSpeaking)
    }
}
