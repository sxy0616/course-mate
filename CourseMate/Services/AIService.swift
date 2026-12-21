import Foundation

enum QuizGenerationError: LocalizedError, Equatable {
    case insufficientMaterial
    case unsupportedTopic

    var errorDescription: String? {
        switch self {
        case .insufficientMaterial:
            return "当前课程资料没有提供足够依据，无法生成练习题。请先导入相关课程资料或选择其他知识点。"
        case .unsupportedTopic:
            return "演示模式暂不支持该知识点，请选择慢启动、拥塞避免或流量控制。"
        }
    }
}

protocol AIService: Sendable {
    func chat(request: ChatRequest) async throws -> ChatResponse
    func generateQuiz(request: QuizGenerateRequest) async throws -> GeneratedQuiz
}

struct RemoteAIService: AIService {
    let client: APIClient

    init(client: APIClient = APIClient()) {
        self.client = client
    }

    func chat(request: ChatRequest) async throws -> ChatResponse {
        try await client.sendChat(request)
    }

    func generateQuiz(request: QuizGenerateRequest) async throws -> GeneratedQuiz {
        try await client.generateQuiz(request)
    }
}
