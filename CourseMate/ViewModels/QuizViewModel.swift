import Foundation
import Observation
import SwiftData

enum QuizLoadingStage: Equatable {
    case retrieving
    case generating

    var title: String {
        switch self {
        case .retrieving:
            return "正在检索课程资料…"
        case .generating:
            return "正在生成练习题…"
        }
    }
}

@MainActor
@Observable
final class QuizViewModel {
    private let materialProvider: CourseMaterialProvider
    private let mockService: AIService
    private let remoteService: AIService

    var selectedTopic: QuizTopic = QuizTopic.presets[0]
    var generatedQuiz: GeneratedQuiz?
    var isLoading = false
    var loadingStage: QuizLoadingStage?
    var errorMessage: String?
    var selectedAnswers: [String: String] = [:]
    var hasSubmitted = false
    var gradeResult: QuizGradeResult?
    var savedAttemptSuccessfully = false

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

    var isAllAnswered: Bool {
        guard let quiz = generatedQuiz, !quiz.questions.isEmpty else { return false }
        return quiz.questions.allSatisfy { selectedAnswers[$0.id] != nil }
    }

    func selectTopic(_ topic: QuizTopic) {
        guard !isLoading else { return }
        selectedTopic = topic
    }

    func selectChapter(_ chapter: StudyMaterial) {
        guard !isLoading else { return }
        selectedTopic = QuizTopic.chapter(chapter)
    }

    func generateQuiz(
        courseID: UUID,
        mode: AIMode,
        modelContext: ModelContext
    ) async {
        guard !isLoading else { return }
        isLoading = true
        loadingStage = .retrieving
        errorMessage = nil
        generatedQuiz = nil
        selectedAnswers = [:]
        hasSubmitted = false
        gradeResult = nil
        savedAttemptSuccessfully = false
        defer {
            isLoading = false
            loadingStage = nil
        }

        let topic = selectedTopic
        let materials: [StudyMaterial]
        do {
            materials = try await materialProvider.ensureIndexedMaterials(
                for: courseID,
                context: modelContext
            )
        } catch {
            errorMessage = "读取课程资料失败：\(error.localizedDescription)"
            return
        }

        let scopedMaterials: [StudyMaterial]
        if let materialID = topic.materialID {
            let filtered = materials.filter { $0.id == materialID }
            scopedMaterials = filtered.isEmpty ? materials : filtered
        } else {
            scopedMaterials = materials
        }

        let retrieved = await materialProvider.retrieveChunks(query: topic.searchQuery, from: scopedMaterials)
        guard !retrieved.isEmpty else {
            errorMessage = QuizGenerationError.insufficientMaterial.localizedDescription
            return
        }

        let request = QuizGenerateRequest(
            topic: topic.topic,
            questionCount: 3,
            difficulty: "normal",
            context: retrieved.map {
                ChatRequest.ContextItem(
                    chunkID: $0.id,
                    materialTitle: $0.materialTitle,
                    pageNumber: $0.pageNumber,
                    text: $0.content
                )
            }
        )

        loadingStage = .generating
        let service: AIService = (mode == .demo) ? mockService : remoteService
        do {
            let quiz = try await service.generateQuiz(request: request)
            generatedQuiz = quiz
        } catch let error as QuizGenerationError {
            errorMessage = error.localizedDescription
        } catch {
            errorMessage = "\(error.localizedDescription) 可检查后端服务，或在设置中切换到演示模式后重试。"
        }
    }

    func selectAnswer(optionID: String, for question: QuizQuestion) {
        guard !hasSubmitted, generatedQuiz != nil else { return }
        selectedAnswers[question.id] = optionID
    }

    func submit(courseID: UUID, modelContext: ModelContext) {
        guard !isLoading, !hasSubmitted, let quiz = generatedQuiz else { return }
        guard isAllAnswered else {
            errorMessage = "请先完成所有题目再提交。"
            return
        }
        errorMessage = nil

        let result = QuizGrader.grade(quiz: quiz, answers: selectedAnswers)
        let attempt = QuizAttempt(
            courseID: courseID,
            topic: quiz.topic,
            score: result.score,
            totalQuestions: result.totalQuestions,
            correctCount: result.correctCount,
            records: result.records,
            weakPoints: result.incorrectKnowledgePoints
        )
        modelContext.insert(attempt)
        gradeResult = result
        hasSubmitted = true

        do {
            try modelContext.save()
            savedAttemptSuccessfully = true
        } catch {
            savedAttemptSuccessfully = false
            errorMessage = "保存测验记录失败：\(error.localizedDescription)"
        }
    }

    func resetQuiz() {
        generatedQuiz = nil
        selectedAnswers = [:]
        hasSubmitted = false
        gradeResult = nil
        savedAttemptSuccessfully = false
        errorMessage = nil
    }
}
