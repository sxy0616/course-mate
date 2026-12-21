import Foundation
import Observation
import SwiftData

@MainActor
@Observable
final class MaterialLibraryViewModel {
    private let paths: AppPaths
    private let indexer: MaterialIndexer
    private var indexingMaterialIDs: Set<UUID> = []

    var importErrorMessage: String?
    var indexErrorMessages: [UUID: String] = [:]
    var isImporting = false

    init(paths: AppPaths = .live(), indexer: MaterialIndexer? = nil) {
        self.paths = paths
        self.indexer = indexer ?? MaterialIndexer(paths: paths)
    }

    func importPDF(from sourceURL: URL, into course: Course, context: ModelContext) async {
        guard !isImporting else { return }
        isImporting = true
        defer { isImporting = false }
        importErrorMessage = nil

        let didStartAccessing = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if didStartAccessing {
                sourceURL.stopAccessingSecurityScopedResource()
            }
        }

        let materialID = UUID()
        let storedFileName = "\(materialID.uuidString).pdf"
        let destinationURL = paths.materialFileURL(named: storedFileName)
        var didCopyFile = false
        var insertedMaterial: StudyMaterial?

        do {
            try paths.ensureDirectoriesExist()

            if FileManager.default.fileExists(atPath: destinationURL.path) {
                try FileManager.default.removeItem(at: destinationURL)
            }
            try FileManager.default.copyItem(at: sourceURL, to: destinationURL)
            didCopyFile = true

            let rawTitle = sourceURL.deletingPathExtension().lastPathComponent
            let material = StudyMaterial(
                id: materialID,
                courseID: course.id,
                title: rawTitle.isEmpty ? "未命名资料" : rawTitle,
                storedFileName: storedFileName,
                pageCount: 0,
                importedAt: .now,
                indexStatus: MaterialIndexStatus.pending.rawValue
            )
            context.insert(material)
            insertedMaterial = material
            try context.save()
        } catch {
            if let insertedMaterial {
                context.delete(insertedMaterial)
            }
            if didCopyFile {
                try? FileManager.default.removeItem(at: destinationURL)
            }
            importErrorMessage = "导入 PDF 失败：\(error.localizedDescription)"
            return
        }

        if let insertedMaterial {
            await index(material: insertedMaterial, context: context)
        }
    }

    /// 删除资料时同时清理沙盒中的 PDF 与索引 JSON；文件删除失败时保留资料并提示原因。
    func deleteMaterial(_ material: StudyMaterial, context: ModelContext) {
        importErrorMessage = nil
        let fileManager = FileManager.default
        let fileURL = paths.materialFileURL(named: material.storedFileName)
        let indexURL = paths.indexFileURL(for: material.id)

        do {
            if fileManager.fileExists(atPath: fileURL.path) {
                try fileManager.removeItem(at: fileURL)
            }
            if fileManager.fileExists(atPath: indexURL.path) {
                try fileManager.removeItem(at: indexURL)
            }
        } catch {
            importErrorMessage = "删除资料失败：\(error.localizedDescription)"
            return
        }

        indexErrorMessages[material.id] = nil
        context.delete(material)
        do {
            try context.save()
        } catch {
            context.rollback()
            importErrorMessage = "删除资料失败：\(error.localizedDescription)"
        }
    }

    func indexPendingMaterials(_ materials: [StudyMaterial], context: ModelContext) async {
        let pending = materials.filter { $0.status == .pending || $0.status == .indexing }
        for material in pending {
            await index(material: material, context: context)
        }
    }

    func retryIndexing(for material: StudyMaterial, context: ModelContext) async {
        indexErrorMessages[material.id] = nil
        await index(material: material, context: context)
    }

    func indexErrorMessage(for material: StudyMaterial) -> String? {
        guard material.status == .failed else { return nil }
        return indexErrorMessages[material.id] ?? "未提取到可搜索文字，该 PDF 可能是扫描版或无法解析。"
    }

    func setImportError(_ message: String) {
        importErrorMessage = message
    }

    func clearImportError() {
        importErrorMessage = nil
    }

    private func index(material: StudyMaterial, context: ModelContext) async {
        guard !indexingMaterialIDs.contains(material.id) else { return }
        indexingMaterialIDs.insert(material.id)
        defer { indexingMaterialIDs.remove(material.id) }

        let materialID = material.id
        let title = material.title
        let storedFileName = material.storedFileName

        material.indexStatus = MaterialIndexStatus.indexing.rawValue
        save(context)

        do {
            let result = try await indexer.index(
                materialID: materialID,
                materialTitle: title,
                pdfURL: paths.materialFileURL(named: storedFileName)
            )
            material.pageCount = result.pageCount
            material.indexStatus = MaterialIndexStatus.ready.rawValue
            indexErrorMessages[materialID] = nil
            save(context)
        } catch let error as PDFTextExtractionError {
            if case let .noExtractableText(pageCount) = error {
                material.pageCount = pageCount
            }
            material.indexStatus = MaterialIndexStatus.failed.rawValue
            indexErrorMessages[materialID] = error.errorDescription
            save(context)
        } catch {
            material.indexStatus = MaterialIndexStatus.failed.rawValue
            indexErrorMessages[materialID] = "建立索引失败：\(error.localizedDescription)"
            save(context)
        }
    }

    private func save(_ context: ModelContext) {
        do {
            try context.save()
        } catch {
            importErrorMessage = "保存资料状态失败：\(error.localizedDescription)"
        }
    }
}
