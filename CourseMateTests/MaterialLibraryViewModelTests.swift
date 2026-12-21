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

    func testImportCorruptPDFMarksMaterialFailedWithoutCrash() async throws {
        let course = Course(title: "Test Course", summary: "Test Summary")
        context.insert(course)
        try context.save()

        let sourceURL = rootDirectory.appending(path: "corrupt.pdf")
        try Data("not a pdf".utf8).write(to: sourceURL)
        let viewModel = MaterialLibraryViewModel(paths: paths)

        await viewModel.importPDF(from: sourceURL, into: course, context: context)

        XCTAssertNil(viewModel.importErrorMessage)
        let materials = try context.fetch(FetchDescriptor<StudyMaterial>())
        let material = try XCTUnwrap(materials.first)
        XCTAssertEqual(material.status, .failed)
        let message = viewModel.indexErrorMessage(for: material)
        XCTAssertEqual(message, "无法读取该 PDF 文件，文件可能已损坏或不是有效的 PDF。")
    }

    func testImportMissingFileShowsErrorAndCreatesNoMaterial() async throws {
        let course = Course(title: "Test Course", summary: "Test Summary")
        context.insert(course)
        try context.save()

        let missingURL = rootDirectory.appending(path: "missing.pdf")
        let viewModel = MaterialLibraryViewModel(paths: paths)

        await viewModel.importPDF(from: missingURL, into: course, context: context)

        let message = try XCTUnwrap(viewModel.importErrorMessage)
        XCTAssertTrue(message.contains("导入 PDF 失败"))
        XCTAssertTrue(try context.fetch(FetchDescriptor<StudyMaterial>()).isEmpty)
    }

    func testDeleteMaterialRemovesModelPDFAndIndex() async throws {
        let course = Course(title: "Test Course", summary: "Test Summary")
        context.insert(course)
        try context.save()

        let sourceURL = rootDirectory.appending(path: "to-delete.pdf")
        try TestPDFFactory.makePDF(at: sourceURL, pageTexts: ["Deletable content"])
        let viewModel = MaterialLibraryViewModel(paths: paths)
        await viewModel.importPDF(from: sourceURL, into: course, context: context)

        let material = try XCTUnwrap(try context.fetch(FetchDescriptor<StudyMaterial>()).first)
        let storedURL = paths.materialFileURL(named: material.storedFileName)
        let indexURL = paths.indexFileURL(for: material.id)
        XCTAssertTrue(FileManager.default.fileExists(atPath: storedURL.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: indexURL.path))

        viewModel.deleteMaterial(material, context: context)

        XCTAssertNil(viewModel.importErrorMessage)
        XCTAssertTrue(try context.fetch(FetchDescriptor<StudyMaterial>()).isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath: storedURL.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: indexURL.path))
    }

    func testDeleteMaterialFailureKeepsMaterialAndShowsError() async throws {
        let course = Course(title: "Test Course", summary: "Test Summary")
        context.insert(course)
        try context.save()

        let sourceURL = rootDirectory.appending(path: "keep.pdf")
        try TestPDFFactory.makePDF(at: sourceURL, pageTexts: ["Keep content"])
        let viewModel = MaterialLibraryViewModel(paths: paths)
        await viewModel.importPDF(from: sourceURL, into: course, context: context)

        let material = try XCTUnwrap(try context.fetch(FetchDescriptor<StudyMaterial>()).first)
        let storedURL = paths.materialFileURL(named: material.storedFileName)

        try FileManager.default.setAttributes(
            [.posixPermissions: 0o555],
            ofItemAtPath: paths.materialsDirectory.path
        )
        defer {
            try? FileManager.default.setAttributes(
                [.posixPermissions: 0o755],
                ofItemAtPath: paths.materialsDirectory.path
            )
        }

        viewModel.deleteMaterial(material, context: context)

        let message = try XCTUnwrap(viewModel.importErrorMessage)
        XCTAssertTrue(message.contains("删除资料失败"))
        XCTAssertEqual(try context.fetch(FetchDescriptor<StudyMaterial>()).count, 1)
        XCTAssertTrue(FileManager.default.fileExists(atPath: storedURL.path))
    }
}
