import Foundation

protocol AIService: Sendable {
    func chat(request: ChatRequest) async throws -> ChatResponse
}

struct RemoteAIService: AIService {
    let client: APIClient

    init(client: APIClient = APIClient()) {
        self.client = client
    }

    func chat(request: ChatRequest) async throws -> ChatResponse {
        try await client.sendChat(request)
    }
}
