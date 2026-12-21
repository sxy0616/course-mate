import XCTest
@testable import CourseMate

final class MaterialIndexerTests: XCTestCase {
    private var rootDirectory: URL!
    private var paths: AppPaths!

    override func setUpWithError() throws {
        rootDirectory = FileManager.default.temporaryDirectory
            .appending(path: "MaterialIndexerTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: rootDirectory, withIntermediateDirectories: true)
        paths = AppPaths(applicationSupport: rootDirectory)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: rootDirectory)
    }

    private func makeIndexer(maxChars: Int = 600) -> MaterialIndexer {
        MaterialIndexer(paths: paths, chunker: TextChunker(maxChars: maxChars))
    }

    private func makePDF(pageTexts: [String]) throws -> URL {
        let url = rootDirectory.appending(path: "\(UUID().uuidString).pdf")
        try TestPDFFactory.makePDF(at: url, pageTexts: pageTexts)
        return url
    }

    func testIndexWritesChunksWithCorrectMetadataAndJSON() async throws {
        let materialID = UUID()
        let title = "Test Material"
        let pdfURL = try makePDF(pageTexts: [
            "Slow Start doubles cwnd every RTT.",
            "Flow Control uses receive window rwnd."
        ])

        let result = try await makeIndexer().index(
            materialID: materialID,
            materialTitle: title,
            pdfURL: pdfURL
        )

        XCTAssertEqual(result.pageCount, 2)
        XCTAssertEqual(Set(result.chunks.map(\.pageNumber)), [1, 2])
        XCTAssertEqual(result.chunks.count, 2)

        for chunk in result.chunks {
            XCTAssertFalse(chunk.id.isEmpty)
            XCTAssertEqual(chunk.materialID, materialID)
            XCTAssertEqual(chunk.materialTitle, title)
            XCTAssertFalse(chunk.content.isEmpty)
        }

        let pageOneChunks = result.chunks.filter { $0.pageNumber == 1 }
        let pageTwoChunks = result.chunks.filter { $0.pageNumber == 2 }
        XCTAssertTrue(pageOneChunks.contains { $0.content.contains("Slow Start") })
        XCTAssertTrue(pageTwoChunks.contains { $0.content.contains("Flow Control") })

        let indexURL = paths.indexFileURL(for: materialID)
        XCTAssertTrue(FileManager.default.fileExists(atPath: indexURL.path))

        let loaded = try makeIndexer().loadChunks(for: materialID)
        XCTAssertEqual(loaded, result.chunks)
    }

    func testIndexSkipsBlankPagesAndPreservesPageNumbers() async throws {
        let materialID = UUID()
        let pdfURL = try makePDF(pageTexts: ["First searchable page", "", "Third searchable page"])

        let result = try await makeIndexer().index(
            materialID: materialID,
            materialTitle: "Blank Page Material",
            pdfURL: pdfURL
        )

        XCTAssertEqual(result.pageCount, 3)
        XCTAssertEqual(Set(result.chunks.map(\.pageNumber)), [1, 3])
        XCTAssertFalse(result.chunks.contains { $0.pageNumber == 2 })
    }

    func testChunksLongPageIntoMultiplePiecesWithinLimit() async throws {
        let materialID = UUID()
        let longText = String(
            repeating: "TCP slow start increases cwnd by one MSS per ACK, so cwnd roughly doubles every RTT. ",
            count: 10
        )
        let pdfURL = try makePDF(pageTexts: [longText])
        let limit = 150

        let result = try await makeIndexer(maxChars: limit).index(
            materialID: materialID,
            materialTitle: "Long Page",
            pdfURL: pdfURL
        )

        XCTAssertGreaterThan(result.chunks.count, 1)
        XCTAssertEqual(result.chunks.count, Set(result.chunks.map(\.id)).count)
        for chunk in result.chunks {
            XCTAssertEqual(chunk.pageNumber, 1)
            XCTAssertLessThanOrEqual(chunk.content.count, limit)
            XCTAssertFalse(chunk.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        let combined = result.chunks.map(\.content).joined(separator: "\n")
        XCTAssertTrue(combined.contains("cwnd"))
        XCTAssertTrue(combined.contains("RTT"))
    }

    func testChunksDoNotMixContentAcrossPages() async throws {
        let materialID = UUID()
        let pageOneText = String(repeating: "alpha slow start content. ", count: 20)
        let pageTwoText = String(repeating: "beta congestion avoidance content. ", count: 20)
        let pdfURL = try makePDF(pageTexts: [pageOneText, pageTwoText])

        let result = try await makeIndexer(maxChars: 120).index(
            materialID: materialID,
            materialTitle: "Two Pages",
            pdfURL: pdfURL
        )

        let pageOneChunks = result.chunks.filter { $0.pageNumber == 1 }
        let pageTwoChunks = result.chunks.filter { $0.pageNumber == 2 }
        XCTAssertFalse(pageOneChunks.isEmpty)
        XCTAssertFalse(pageTwoChunks.isEmpty)
        XCTAssertTrue(pageOneChunks.allSatisfy { !$0.content.contains("beta") })
        XCTAssertTrue(pageTwoChunks.allSatisfy { !$0.content.contains("alpha") })
    }

    func testIndexThrowsFileNotFoundForMissingPDF() async throws {
        let materialID = UUID()
        let missingURL = rootDirectory.appending(path: "missing.pdf")

        do {
            _ = try await makeIndexer().index(
                materialID: materialID,
                materialTitle: "Missing",
                pdfURL: missingURL
            )
            XCTFail("缺少文件时应当抛出错误")
        } catch {
            XCTAssertEqual(error as? PDFTextExtractionError, .fileNotFound)
        }

        XCTAssertFalse(FileManager.default.fileExists(atPath: paths.indexFileURL(for: materialID).path))
    }

    func testIndexThrowsForPDFWithoutText() async throws {
        let materialID = UUID()
        let pdfURL = try makePDF(pageTexts: [""])

        do {
            _ = try await makeIndexer().index(
                materialID: materialID,
                materialTitle: "Blank",
                pdfURL: pdfURL
            )
            XCTFail("无文本页面应当抛出错误")
        } catch {
            XCTAssertEqual(error as? PDFTextExtractionError, .noExtractableText(pageCount: 1))
        }

        XCTAssertFalse(FileManager.default.fileExists(atPath: paths.indexFileURL(for: materialID).path))
    }
}
