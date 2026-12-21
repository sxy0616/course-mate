import Foundation
import SwiftData

@Model
final class QuizAttempt {
    @Attribute(.unique) var id: UUID
    var courseID: UUID
    var topic: String
    var score: Int
    var totalQuestions: Int
    var correctCount: Int
    var questionsAndAnswersJSON: String
    var weakPointsJSON: String
    var createdAt: Date

    init(
        id: UUID = UUID(),
        courseID: UUID,
        topic: String,
        score: Int,
        totalQuestions: Int,
        correctCount: Int,
        records: [QuizAnswerRecord],
        weakPoints: [String],
        createdAt: Date = .now
    ) {
        self.id = id
        self.courseID = courseID
        self.topic = topic
        self.score = score
        self.totalQuestions = totalQuestions
        self.correctCount = correctCount
        self.questionsAndAnswersJSON = Self.encode(records)
        self.weakPointsJSON = Self.encode(weakPoints)
        self.createdAt = createdAt
    }

    var records: [QuizAnswerRecord] {
        guard let data = questionsAndAnswersJSON.data(using: .utf8) else { return [] }
        return (try? JSONDecoder().decode([QuizAnswerRecord].self, from: data)) ?? []
    }

    var weakPoints: [String] {
        guard let data = weakPointsJSON.data(using: .utf8) else { return [] }
        return (try? JSONDecoder().decode([String].self, from: data)) ?? []
    }

    private static func encode<T: Encodable>(_ value: T) -> String {
        let encoder = JSONEncoder()
        guard let data = try? encoder.encode(value),
              let string = String(data: data, encoding: .utf8) else {
            return "[]"
        }
        return string
    }
}
