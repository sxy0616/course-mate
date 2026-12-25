import XCTest
@testable import CourseMate

final class MarkdownTextTests: XCTestCase {
    func testAttributedMarkdownRemovesBoldMarkers() {
        let text = "**物理层**负责在介质上传输*比特流*。"

        XCTAssertEqual(String(text.markdownAttributed.characters), "物理层负责在介质上传输比特流。")
        XCTAssertEqual(text.markdownPlainText, "物理层负责在介质上传输比特流。")
    }

    func testPlainTextKeepsNewlines() {
        let text = "第一段\n\n- 要点一\n- 要点二"

        XCTAssertEqual(text.markdownPlainText, "第一段\n\n- 要点一\n- 要点二")
    }
}
