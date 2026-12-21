import XCTest
import SwiftData
@testable import CourseMate

@MainActor
final class MaterialLibraryViewModelTests: XCTestCase {
    private var rootDirectory: URL!
    private var paths: AppPaths!
    private var container: ModelContainer!
    private var context: ModelContext!

    override func setUpWithError() throws {
        rootDirectory = FileManager.default.temporaryDirectory
            .appending(path: "MaterialLibraryViewModelTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: rootDirectory, withIntermediateDirectories: true)
        paths = AppPaths(applicationSupport: rootDirectory)

        let schema = Schema([Course.self, StudyMaterial.self])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        container = try ModelContainer(for: schema, configurations: [configuration])
        context = ModelContext(container)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: rootDirectory)
    }

    func testImportPDFCopiesToSandboxAndIndexes() async throws {
        let course = Course(title: "Test Course", summary: "Test Summary")
        context.insert(course)
        try context.save()

        let sourceURL = rootDirectory.appending(path: "import-source.pdf")
        try TestPDFFactory.makePDF(
            at: sourceURL,
            pageTexts: ["First page about slow start", "Second page about flow control"]
        )
        let viewModel = MaterialLibraryViewModel(paths: paths)

        await viewModel.importPDF(from: sourceURL, into: course, context: context)

        XCTAssertNil(viewModel.importErrorMessage)
        let materials = try context.fetch(FetchDescriptor<StudyMaterial>())
        XCTAssertEqual(materials.count, 1)
        let material = try XCTUnwrap(materials.first)
        XCTAssertEqual(material.courseID, course.id)
        XCTAssertEqual(material.title, "import-source")
        XCTAssertEqual(material.pageCount, 2)
        XCTAssertEqual(material.status, .ready)

        let storedURL = paths.materialFileURL(named: material.storedFileName)
        XCTAssertTrue(FileManager.default.fileExists(atPath: storedURL.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: paths.indexFileURL(for: material.id).path))

        let chunks = try MaterialIndexer(paths: paths).loadChunks(for: material.id)
        XCTAssertEqual(Set(chunks.map(\.pageNumber)), [1, 2])
    }

    func testImportPDFWithoutTextMarksMaterialFailed() async throws {
        let course = Course(title: "Test Course", summary: "Test Summary")
        context.insert(course)
        try context.save()

        let sourceURL = rootDirectory.appending(path: "blank.pdf")
        try TestPDFFactory.makePDF(at: sourceURL, pageTexts: ["", ""])
        let viewModel = MaterialLibraryViewModel(paths: paths)

        await viewModel.importPDF(from: sourceURL, into: course, context: context)

        XCTAssertNil(viewModel.importErrorMessage)
        let materials = try context.fetch(FetchDescriptor<StudyMaterial>())
        let material = try XCTUnwrap(materials.first)
        XCTAssertEqual(material.status, .failed)
        XCTAssertEqual(material.pageCount, 2)
        let message = viewModel.indexErrorMessage(for: material)
        XCTAssertEqual(message, "未提取到可搜索文字，该 PDF 可能是扫描版或空文档。")
    }
}
