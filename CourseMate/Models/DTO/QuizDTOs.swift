import Foundation

struct QuizOption: Codable, Identifiable, Equatable, Sendable {
    let id: String
    let text: String
}

struct QuizQuestion: Codable, Identifiable, Equatable, Sendable {
    let id: String
    let knowledgePoint: String
    let question: String
    let options: [QuizOption]
    let correctOptionID: String
    let explanation: String
}

struct GeneratedQuiz: Codable, Identifiable, Equatable, Sendable {
    let id: String
    let topic: String
    let questions: [QuizQuestion]
}

struct QuizGenerateRequest: Codable, Equatable, Sendable {
    let topic: String
    let questionCount: Int
    let difficulty: String
    let context: [ChatRequest.ContextItem]
}

struct QuizAnswerRecord: Codable, Equatable, Sendable {
    let question: QuizQuestion
    let selectedOptionID: String?
    let isCorrect: Bool
}
