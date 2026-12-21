import XCTest
@testable import CourseMate

final class PDFTextExtractorTests: XCTestCase {
    private var temporaryDirectory: URL!

    override func setUpWithError() throws {
        temporaryDirectory = FileManager.default.temporaryDirectory
            .appending(path: "PDFTextExtractorTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: temporaryDirectory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: temporaryDirectory)
    }

    private func makePDF(pageTexts: [String]) throws -> URL {
        let url = temporaryDirectory.appending(path: "\(UUID().uuidString).pdf")
        try TestPDFFactory.makePDF(at: url, pageTexts: pageTexts)
        return url
    }

    func testExtractsPageNumbersStartingAtOne() throws {
        let url = try makePDF(pageTexts: ["Alpha page content", "Beta page content"])

        let document = try PDFTextExtractor().extractDocument(from: url)

        XCTAssertEqual(document.pageCount, 2)
        XCTAssertEqual(document.pages.map(\.pageNumber), [1, 2])
        XCTAssertTrue(document.pages[0].text.contains("Alpha page content"))
        XCTAssertTrue(document.pages[1].text.contains("Beta page content"))
    }

    func testSkipsBlankPagesWhileKeepingOriginalPageNumbers() throws {
        let url = try makePDF(pageTexts: ["First searchable page", "", "Third searchable page"])

        let document = try PDFTextExtractor().extractDocument(from: url)

        XCTAssertEqual(document.pageCount, 3)
        XCTAssertEqual(document.pages.map(\.pageNumber), [1, 3])
        XCTAssertTrue(document.pages[0].text.contains("First searchable page"))
        XCTAssertTrue(document.pages[1].text.contains("Third searchable page"))
    }

    func testThrowsFileNotFoundForMissingFile() {
        let missingURL = temporaryDirectory.appending(path: "missing.pdf")

        XCTAssertThrowsError(try PDFTextExtractor().extractDocument(from: missingURL)) { error in
            XCTAssertEqual(error as? PDFTextExtractionError, .fileNotFound)
        }
    }

    func testThrowsNoExtractableTextForBlankPDF() throws {
        let url = try makePDF(pageTexts: ["", ""])

        XCTAssertThrowsError(try PDFTextExtractor().extractDocument(from: url)) { error in
            XCTAssertEqual(error as? PDFTextExtractionError, .noExtractableText(pageCount: 2))
        }
    }

    func testThrowsUnreadablePDFForCorruptFile() throws {
        let url = temporaryDirectory.appending(path: "corrupt.pdf")
        try Data("this is not a valid pdf".utf8).write(to: url)

        XCTAssertThrowsError(try PDFTextExtractor().extractDocument(from: url)) { error in
            XCTAssertEqual(error as? PDFTextExtractionError, .unreadablePDF)
        }
    }

    func testThrowsUnreadablePDFForEmptyFile() throws {
        let url = temporaryDirectory.appending(path: "empty.pdf")
        try Data().write(to: url)

        XCTAssertThrowsError(try PDFTextExtractor().extractDocument(from: url)) { error in
            XCTAssertEqual(error as? PDFTextExtractionError, .unreadablePDF)
        }
    }
}
