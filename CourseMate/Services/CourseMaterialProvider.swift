import Foundation
import SwiftData

/// 统一的课程资料索引与检索入口，供 AI 答疑与知识点练习共用，避免两处重复实现。
@MainActor
struct CourseMaterialProvider {
    let paths: AppPaths
    let indexer: MaterialIndexer
    let retriever: KeywordRetriever

    init(
        paths: AppPaths = .live(),
        indexer: MaterialIndexer? = nil,
        retriever: KeywordRetriever = KeywordRetriever()
    ) {
        self.paths = paths
        self.indexer = indexer ?? MaterialIndexer(paths: paths)
        self.retriever = retriever
    }

    /// 确保课程资料已建立索引：等待中或中断的资料会重新索引；失败状态保留给资料库页手动重试。
    func ensureIndexedMaterials(for courseID: UUID, context: ModelContext) async throws -> [StudyMaterial] {
        let materials = try context.fetch(
            FetchDescriptor<StudyMaterial>(predicate: #Predicate { $0.courseID == courseID })
        )

        for material in materials where material.status == .pending || material.status == .indexing {
            material.status = .indexing
            try context.save()

            do {
                let result = try await indexer.index(
                    materialID: material.id,
                    materialTitle: material.title,
                    pdfURL: paths.materialFileURL(named: material.storedFileName)
                )
                material.pageCount = result.pageCount
                material.status = .ready
            } catch {
                material.status = .failed
            }
            try context.save()
        }

        return materials
    }

    func retrieveChunks(query: String, from materials: [StudyMaterial]) async -> [RetrievedChunk] {
        let readyIDs = materials.filter { $0.status == .ready }.map(\.id)
        guard !readyIDs.isEmpty else { return [] }

        let indexer = self.indexer
        let retriever = self.retriever
        return await Task.detached(priority: .userInitiated) {
            var chunks: [TextChunk] = []
            for materialID in readyIDs {
                if let loaded = try? indexer.loadChunks(for: materialID) {
                    chunks.append(contentsOf: loaded)
                }
            }
            return retriever.retrieve(query: query, from: chunks)
        }.value
    }
}
