import Foundation
import Observation
import SwiftData

enum TutorLoadingStage: Equatable {
    case retrieving
    case thinking

    var title: String {
        switch self {
        case .retrieving:
            return "正在检索课程资料…"
        case .thinking:
            return "正在生成回答…"
        }
    }
}

@MainActor
@Observable
final class TutorViewModel {
    private let paths: AppPaths
    private let indexer: MaterialIndexer
    private let retriever: KeywordRetriever
    private let mockService: AIService
    private let remoteService: AIService

    var isSending = false
    var loadingStage: TutorLoadingStage?
    var errorMessage: String?

    init(
        paths: AppPaths = .live(),
        indexer: MaterialIndexer? = nil,
        retriever: KeywordRetriever = KeywordRetriever(),
        mockService: AIService = MockAIService(),
        remoteService: AIService? = nil
    ) {
        self.paths = paths
        self.indexer = indexer ?? MaterialIndexer(paths: paths)
        self.retriever = retriever
        self.mockService = mockService
        self.remoteService = remoteService ?? RemoteAIService()
    }

    func send(
        question: String,
        courseID: UUID,
        existingMessages: [ChatMessage],
        mode: AIMode,
        modelContext: ModelContext
    ) async {
        let trimmed = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isSending else { return }

        isSending = true
        loadingStage = .retrieving
        errorMessage = nil
        defer {
            isSending = false
            loadingStage = nil
        }

        let userMessage = ChatMessage(courseID: courseID, role: .user, content: trimmed)
        modelContext.insert(userMessage)
        save(modelContext)

        let materials = await ensureIndexedMaterials(for: courseID, context: modelContext)
        let retrieved = await retrieveChunks(question: trimmed, from: materials)

        guard !retrieved.isEmpty else {
            let message = ChatMessage(
                courseID: courseID,
                role: .assistant,
                content: "当前课程资料没有提供足够依据。未在已索引资料中检索到与该问题相关的内容，建议先导入相关资料或换一个更具体的问题。",
                sources: []
            )
            modelContext.insert(message)
            save(modelContext)
            return
        }

        let history = existingMessages.suffix(6).map {
            ChatRequest.HistoryItem(role: $0.chatRole.rawValue, content: $0.content)
        }
        let request = ChatRequest(
            question: trimmed,
            context: retrieved.map {
                ChatRequest.ContextItem(
                    chunkID: $0.id,
                    materialTitle: $0.materialTitle,
                    pageNumber: $0.pageNumber,
                    text: $0.content
                )
            },
            history: Array(history)
        )
        let sources = deduplicatedSources(from: retrieved)

        loadingStage = .thinking
        let service: AIService = (mode == .demo) ? mockService : remoteService
        do {
            let response = try await service.chat(request: request)
            let assistantMessage = ChatMessage(
                courseID: courseID,
                role: .assistant,
                content: response.answer,
                sources: response.insufficientEvidence ? [] : sources
            )
            modelContext.insert(assistantMessage)
            save(modelContext)
        } catch {
            errorMessage = "\(error.localizedDescription) 可检查后端服务，或在设置中切换到演示模式后重试。"
        }
    }

    private func ensureIndexedMaterials(for courseID: UUID, context: ModelContext) async -> [StudyMaterial] {
        let materials = (try? context.fetch(
            FetchDescriptor<StudyMaterial>(predicate: #Predicate { $0.courseID == courseID })
        )) ?? []

        for material in materials where material.status == .pending || material.status == .indexing {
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
            } catch {
                material.indexStatus = MaterialIndexStatus.failed.rawValue
            }
            save(context)
        }
        return materials
    }

    private func retrieveChunks(question: String, from materials: [StudyMaterial]) async -> [RetrievedChunk] {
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
            return retriever.retrieve(query: question, from: chunks)
        }.value
    }

    private func deduplicatedSources(from chunks: [RetrievedChunk]) -> [ChatSourceReference] {
        var seen = Set<String>()
        var sources: [ChatSourceReference] = []
        for chunk in chunks {
            let key = "\(chunk.materialID.uuidString)-p\(chunk.pageNumber)"
            guard seen.insert(key).inserted else { continue }
            sources.append(
                ChatSourceReference(
                    id: key,
                    materialID: chunk.materialID,
                    materialTitle: chunk.materialTitle,
                    pageNumber: chunk.pageNumber
                )
            )
        }
        return sources
    }

    private func save(_ context: ModelContext) {
        do {
            try context.save()
        } catch {
            errorMessage = "保存对话记录失败：\(error.localizedDescription)"
        }
    }
}
