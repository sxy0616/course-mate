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
    private struct FailedPrompt {
        let question: String
        let courseID: UUID
        let history: [ChatRequest.HistoryItem]
    }

    private let materialProvider: CourseMaterialProvider
    private let mockService: AIService
    private let remoteService: AIService
    private var failedPrompt: FailedPrompt?

    var isSending = false
    var loadingStage: TutorLoadingStage?
    var errorMessage: String?

    var canRetryLastFailedPrompt: Bool {
        failedPrompt != nil
    }

    init(
        paths: AppPaths = .live(),
        indexer: MaterialIndexer? = nil,
        retriever: KeywordRetriever = KeywordRetriever(),
        mockService: AIService = MockAIService(),
        remoteService: AIService? = nil
    ) {
        self.materialProvider = CourseMaterialProvider(
            paths: paths,
            indexer: indexer,
            retriever: retriever
        )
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
        failedPrompt = nil
        defer {
            isSending = false
            loadingStage = nil
        }

        let history = existingMessages.suffix(6).map {
            ChatRequest.HistoryItem(role: $0.chatRole.rawValue, content: $0.content)
        }
        let userMessage = ChatMessage(courseID: courseID, role: .user, content: trimmed)
        modelContext.insert(userMessage)
        guard save(modelContext) else {
            modelContext.delete(userMessage)
            return
        }

        await requestAnswer(
            question: trimmed,
            courseID: courseID,
            history: Array(history),
            mode: mode,
            modelContext: modelContext
        )
    }

    /// 真实模式请求失败后重试同一条问题，不重复写入用户消息。
    func retryLastFailedPrompt(mode: AIMode, modelContext: ModelContext) async {
        guard let failed = failedPrompt, !isSending else { return }

        isSending = true
        loadingStage = .retrieving
        errorMessage = nil
        defer {
            isSending = false
            loadingStage = nil
        }

        await requestAnswer(
            question: failed.question,
            courseID: failed.courseID,
            history: failed.history,
            mode: mode,
            modelContext: modelContext
        )
    }

    private func requestAnswer(
        question: String,
        courseID: UUID,
        history: [ChatRequest.HistoryItem],
        mode: AIMode,
        modelContext: ModelContext
    ) async {
        let materials: [StudyMaterial]
        do {
            materials = try await materialProvider.ensureIndexedMaterials(
                for: courseID,
                context: modelContext
            )
        } catch {
            failedPrompt = FailedPrompt(question: question, courseID: courseID, history: history)
            errorMessage = "读取课程资料失败：\(error.localizedDescription)"
            return
        }

        let retrieved = await materialProvider.retrieveChunks(query: question, from: materials)

        guard !retrieved.isEmpty else {
            let message = ChatMessage(
                courseID: courseID,
                role: .assistant,
                content: "当前课程资料没有提供足够依据。未在已索引资料中检索到与该问题相关的内容，建议先导入相关资料或换一个更具体的问题。",
                sources: []
            )
            modelContext.insert(message)
            if save(modelContext) {
                failedPrompt = nil
            } else {
                modelContext.delete(message)
                failedPrompt = FailedPrompt(question: question, courseID: courseID, history: history)
            }
            return
        }

        let request = ChatRequest(
            question: question,
            context: retrieved.map {
                ChatRequest.ContextItem(
                    chunkID: $0.id,
                    materialTitle: $0.materialTitle,
                    pageNumber: $0.pageNumber,
                    text: $0.content
                )
            },
            history: history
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
            if save(modelContext) {
                failedPrompt = nil
            } else {
                modelContext.delete(assistantMessage)
                failedPrompt = FailedPrompt(question: question, courseID: courseID, history: history)
            }
        } catch {
            failedPrompt = FailedPrompt(question: question, courseID: courseID, history: history)
            errorMessage = "\(error.localizedDescription) 可检查后端服务，或在设置中切换到演示模式后重试。"
        }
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

    @discardableResult
    private func save(_ context: ModelContext) -> Bool {
        do {
            try context.save()
            return true
        } catch {
            errorMessage = "保存对话记录失败：\(error.localizedDescription)"
            return false
        }
    }
}
