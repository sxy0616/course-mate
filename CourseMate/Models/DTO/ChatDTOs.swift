import Foundation

enum ChatRole: String, Codable, Sendable {
    case user
    case assistant
}

struct ChatRequest: Codable, Equatable, Sendable {
    struct ContextItem: Codable, Equatable, Sendable {
        let chunkID: String
        let materialTitle: String
        let pageNumber: Int
        let text: String
    }

    struct HistoryItem: Codable, Equatable, Sendable {
        let role: String
        let content: String
    }

    let question: String
    let context: [ContextItem]
    let history: [HistoryItem]
}

struct ChatResponse: Codable, Equatable, Sendable {
    let answer: String
    let insufficientEvidence: Bool
}

struct ChatSourceReference: Codable, Identifiable, Equatable, Sendable {
    let id: String
    let materialID: UUID
    let materialTitle: String
    let pageNumber: Int
}

struct APIErrorEnvelope: Codable, Equatable, Sendable {
    struct ErrorDetail: Codable, Equatable, Sendable {
        let code: String
        let message: String
    }

    let error: ErrorDetail
}

struct HealthResponse: Codable, Equatable, Sendable {
    let status: String
    let providerConfigured: Bool
}
