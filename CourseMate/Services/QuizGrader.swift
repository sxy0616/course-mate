import Foundation

struct QuizGradeResult: Equatable, Sendable {
    let records: [QuizAnswerRecord]
    let correctCount: Int
    let totalQuestions: Int
    let score: Int
    let incorrectKnowledgePoints: [String]
}

enum QuizGrader {
    static func grade(quiz: GeneratedQuiz, answers: [String: String]) -> QuizGradeResult {
        let records = quiz.questions.map { question -> QuizAnswerRecord in
            let selected = answers[question.id]
            return QuizAnswerRecord(
                question: question,
                selectedOptionID: selected,
                isCorrect: selected == question.correctOptionID
            )
        }
        let total = records.count
        let correct = records.filter(\.isCorrect).count
        let score = total > 0
            ? Int((Double(correct) / Double(total) * 100).rounded())
            : 0

        var seen = Set<String>()
        var incorrectKnowledgePoints: [String] = []
        for record in records where !record.isCorrect {
            let point = record.question.knowledgePoint
            if seen.insert(point).inserted {
                incorrectKnowledgePoints.append(point)
            }
        }

        return QuizGradeResult(
            records: records,
            correctCount: correct,
            totalQuestions: total,
            score: score,
            incorrectKnowledgePoints: incorrectKnowledgePoints
        )
    }
}

struct WeakPointStat: Identifiable, Equatable, Sendable {
    let courseID: UUID
    let knowledgePoint: String
    let wrongCount: Int
    let totalCount: Int
    let lastWasIncorrect: Bool
    let lastAttemptAt: Date

    var id: String { "\(courseID.uuidString)-\(knowledgePoint)" }

    var reasonDescription: String {
        lastWasIncorrect ? "最近一次练习答错" : "累计答错 \(wrongCount) 次"
    }
}

struct QuizAttemptSummary: Identifiable, Equatable, Sendable {
    let id: UUID
    let courseID: UUID
    let topic: String
    let score: Int
    let correctCount: Int
    let totalQuestions: Int
    let createdAt: Date
}

struct StudyReportSummary: Equatable, Sendable {
    let attemptCount: Int
    let averageAccuracy: Int?
    let recentAttempts: [QuizAttemptSummary]
    let weakPoints: [WeakPointStat]
}

enum QuizAnalyzer {
    private struct MutableWeakPoint {
        let courseID: UUID
        var wrongCount = 0
        var totalCount = 0
        var lastWasIncorrect = false
        var lastAttemptAt: Date
    }

    static func weakPoints(from attempts: [QuizAttempt]) -> [WeakPointStat] {
        let orderedAttempts = attempts.sorted { lhs, rhs in
            if lhs.createdAt != rhs.createdAt { return lhs.createdAt < rhs.createdAt }
            return lhs.id.uuidString < rhs.id.uuidString
        }

        var stats: [String: MutableWeakPoint] = [:]
        for attempt in orderedAttempts {
            var perPoint: [String: (wrong: Int, total: Int)] = [:]
            for record in attempt.records {
                let point = record.question.knowledgePoint
                var counts = perPoint[point] ?? (0, 0)
                counts.total += 1
                if !record.isCorrect {
                    counts.wrong += 1
                }
                perPoint[point] = counts
            }

            for (point, counts) in perPoint {
                let key = "\(attempt.courseID.uuidString)|\(point)"
                var stat = stats[key] ?? MutableWeakPoint(
                    courseID: attempt.courseID,
                    lastAttemptAt: attempt.createdAt
                )
                stat.wrongCount += counts.wrong
                stat.totalCount += counts.total
                stat.lastWasIncorrect = counts.wrong > 0
                stat.lastAttemptAt = attempt.createdAt
                stats[key] = stat
            }
        }

        return stats.compactMap { key, stat -> WeakPointStat? in
            guard stat.lastWasIncorrect || stat.wrongCount >= 2 else { return nil }
            let knowledgePoint = String(key.split(separator: "|", maxSplits: 1).last ?? "")
            return WeakPointStat(
                courseID: stat.courseID,
                knowledgePoint: knowledgePoint,
                wrongCount: stat.wrongCount,
                totalCount: stat.totalCount,
                lastWasIncorrect: stat.lastWasIncorrect,
                lastAttemptAt: stat.lastAttemptAt
            )
        }
        .sorted { lhs, rhs in
            if lhs.lastAttemptAt != rhs.lastAttemptAt { return lhs.lastAttemptAt > rhs.lastAttemptAt }
            if lhs.wrongCount != rhs.wrongCount { return lhs.wrongCount > rhs.wrongCount }
            return lhs.knowledgePoint < rhs.knowledgePoint
        }
    }

    static func summary(from attempts: [QuizAttempt], recentLimit: Int = 5) -> StudyReportSummary {
        let orderedAttempts = attempts.sorted { lhs, rhs in
            if lhs.createdAt != rhs.createdAt { return lhs.createdAt < rhs.createdAt }
            return lhs.id.uuidString < rhs.id.uuidString
        }

        let accuracies = orderedAttempts.compactMap { attempt -> Double? in
            guard attempt.totalQuestions > 0 else { return nil }
            return Double(attempt.correctCount) / Double(attempt.totalQuestions)
        }
        let averageAccuracy: Int? = accuracies.isEmpty
            ? nil
            : Int((accuracies.reduce(0, +) / Double(accuracies.count) * 100).rounded())

        let recentAttempts = orderedAttempts
            .reversed()
            .prefix(max(1, recentLimit))
            .map { attempt in
                QuizAttemptSummary(
                    id: attempt.id,
                    courseID: attempt.courseID,
                    topic: attempt.topic,
                    score: attempt.score,
                    correctCount: attempt.correctCount,
                    totalQuestions: attempt.totalQuestions,
                    createdAt: attempt.createdAt
                )
            }

        return StudyReportSummary(
            attemptCount: orderedAttempts.count,
            averageAccuracy: averageAccuracy,
            recentAttempts: recentAttempts,
            weakPoints: weakPoints(from: orderedAttempts)
        )
    }
}
