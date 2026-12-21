import XCTest
import SwiftData
@testable import CourseMate

final class QuizGraderTests: XCTestCase {
    private func makeQuestion(
        id: String,
        knowledgePoint: String,
        correctOptionID: String = "A"
    ) -> QuizQuestion {
        QuizQuestion(
            id: id,
            knowledgePoint: knowledgePoint,
            question: "题目 \(id)",
            options: [
                QuizOption(id: "A", text: "选项 A"),
                QuizOption(id: "B", text: "选项 B"),
                QuizOption(id: "C", text: "选项 C"),
                QuizOption(id: "D", text: "选项 D")
            ],
            correctOptionID: correctOptionID,
            explanation: "解析 \(id)"
        )
    }

    private func makeQuiz() -> GeneratedQuiz {
        GeneratedQuiz(
            id: "quiz-1",
            topic: "TCP Slow Start",
            questions: [
                makeQuestion(id: "q1", knowledgePoint: "Slow Start"),
                makeQuestion(id: "q2", knowledgePoint: "Slow Start"),
                makeQuestion(id: "q3", knowledgePoint: "Flow Control")
            ]
        )
    }

    private func makeAttempt(
        records: [QuizAnswerRecord],
        courseID: UUID = UUID(),
        createdAt: Date
    ) -> QuizAttempt {
        let correctCount = records.filter(\.isCorrect).count
        let score = records.isEmpty ? 0 : Int((Double(correctCount) / Double(records.count) * 100).rounded())
        return QuizAttempt(
            courseID: courseID,
            topic: "TCP Slow Start",
            score: score,
            totalQuestions: records.count,
            correctCount: correctCount,
            records: records,
            weakPoints: [],
            createdAt: createdAt
        )
    }

    private func record(_ id: String, point: String, correct: Bool, createdAt: Date? = nil) -> QuizAttempt {
        let question = makeQuestion(id: id, knowledgePoint: point)
        let answer = QuizAnswerRecord(
            question: question,
            selectedOptionID: correct ? question.correctOptionID : "B",
            isCorrect: correct
        )
        return makeAttempt(records: [answer], createdAt: createdAt ?? Date())
    }

    func testGradeCalculatesScoreAndIncorrectKnowledgePoints() {
        let quiz = makeQuiz()
        let result = QuizGrader.grade(quiz: quiz, answers: ["q1": "A", "q2": "B", "q3": "B"])

        XCTAssertEqual(result.totalQuestions, 3)
        XCTAssertEqual(result.correctCount, 1)
        XCTAssertEqual(result.score, 33)
        XCTAssertEqual(result.records.map(\.isCorrect), [true, false, false])
        XCTAssertEqual(result.records.map(\.selectedOptionID), ["A", "B", "B"])
        XCTAssertEqual(result.incorrectKnowledgePoints, ["Slow Start", "Flow Control"])
    }

    func testGradeRoundsPartialScoreAndHandlesMissingAnswers() {
        let quiz = makeQuiz()
        let result = QuizGrader.grade(quiz: quiz, answers: ["q1": "A", "q2": "A"])

        XCTAssertEqual(result.correctCount, 2)
        XCTAssertEqual(result.score, 67)
        XCTAssertNil(result.records[2].selectedOptionID)
        XCTAssertFalse(result.records[2].isCorrect)
        XCTAssertEqual(result.incorrectKnowledgePoints, ["Flow Control"])
    }

    func testGradeAllCorrectAndEmptyQuiz() {
        let quiz = makeQuiz()
        let allCorrect = QuizGrader.grade(
            quiz: quiz,
            answers: ["q1": "A", "q2": "A", "q3": "A"]
        )
        XCTAssertEqual(allCorrect.score, 100)
        XCTAssertTrue(allCorrect.incorrectKnowledgePoints.isEmpty)

        let emptyQuiz = GeneratedQuiz(id: "empty", topic: "Empty", questions: [])
        let emptyResult = QuizGrader.grade(quiz: emptyQuiz, answers: [:])
        XCTAssertEqual(emptyResult.score, 0)
        XCTAssertEqual(emptyResult.totalQuestions, 0)
        XCTAssertTrue(emptyResult.incorrectKnowledgePoints.isEmpty)
    }

    func testWeakPointMarkedWhenLatestAttemptWrong() {
        let courseID = UUID()
        let attempt = makeAttempt(
            records: [
                QuizAnswerRecord(
                    question: makeQuestion(id: "q1", knowledgePoint: "Slow Start"),
                    selectedOptionID: "B",
                    isCorrect: false
                )
            ],
            courseID: courseID,
            createdAt: Date(timeIntervalSince1970: 100)
        )

        let points = QuizAnalyzer.weakPoints(from: [attempt])

        XCTAssertEqual(points.count, 1)
        XCTAssertEqual(points[0].knowledgePoint, "Slow Start")
        XCTAssertTrue(points[0].lastWasIncorrect)
        XCTAssertEqual(points[0].wrongCount, 1)
        XCTAssertEqual(points[0].courseID, courseID)
    }

    func testWeakPointClearsAfterLatestAttemptCorrectWhenCumulativeErrorsBelowTwo() {
        let courseID = UUID()
        let first = record("q1", point: "Slow Start", correct: false, createdAt: Date(timeIntervalSince1970: 100))
        let firstWithCourse = makeAttempt(
            records: first.records,
            courseID: courseID,
            createdAt: Date(timeIntervalSince1970: 100)
        )
        let second = makeAttempt(
            records: [
                QuizAnswerRecord(
                    question: makeQuestion(id: "q2", knowledgePoint: "Slow Start"),
                    selectedOptionID: "A",
                    isCorrect: true
                )
            ],
            courseID: courseID,
            createdAt: Date(timeIntervalSince1970: 200)
        )

        let points = QuizAnalyzer.weakPoints(from: [second, firstWithCourse])

        XCTAssertTrue(points.isEmpty)
    }

    func testWeakPointRemainsAfterLatestCorrectWhenCumulativeErrorsAtLeastTwo() {
        let courseID = UUID()
        let wrong1 = makeAttempt(
            records: [
                QuizAnswerRecord(
                    question: makeQuestion(id: "q1", knowledgePoint: "Congestion Avoidance"),
                    selectedOptionID: "B",
                    isCorrect: false
                )
            ],
            courseID: courseID,
            createdAt: Date(timeIntervalSince1970: 100)
        )
        let wrong2 = makeAttempt(
            records: [
                QuizAnswerRecord(
                    question: makeQuestion(id: "q2", knowledgePoint: "Congestion Avoidance"),
                    selectedOptionID: "B",
                    isCorrect: false
                )
            ],
            courseID: courseID,
            createdAt: Date(timeIntervalSince1970: 200)
        )
        let correctLatest = makeAttempt(
            records: [
                QuizAnswerRecord(
                    question: makeQuestion(id: "q3", knowledgePoint: "Congestion Avoidance"),
                    selectedOptionID: "A",
                    isCorrect: true
                )
            ],
            courseID: courseID,
            createdAt: Date(timeIntervalSince1970: 300)
        )

        let points = QuizAnalyzer.weakPoints(from: [correctLatest, wrong1, wrong2])

        XCTAssertEqual(points.count, 1)
        XCTAssertEqual(points[0].knowledgePoint, "Congestion Avoidance")
        XCTAssertFalse(points[0].lastWasIncorrect)
        XCTAssertEqual(points[0].wrongCount, 2)
        XCTAssertEqual(points[0].totalCount, 3)
        XCTAssertEqual(points[0].reasonDescription, "累计答错 2 次")
    }

    func testWeakPointUsesLatestAttemptAcrossAttemptOrder() {
        let courseID = UUID()
        // 同一次练习中该知识点既有正确也有错误，也应视为最近一次练习答错。
        let mixed = makeAttempt(
            records: [
                QuizAnswerRecord(
                    question: makeQuestion(id: "q1", knowledgePoint: "Flow Control"),
                    selectedOptionID: "A",
                    isCorrect: true
                ),
                QuizAnswerRecord(
                    question: makeQuestion(id: "q2", knowledgePoint: "Flow Control"),
                    selectedOptionID: "B",
                    isCorrect: false
                )
            ],
            courseID: courseID,
            createdAt: Date(timeIntervalSince1970: 100)
        )
        let laterCorrect = makeAttempt(
            records: [
                QuizAnswerRecord(
                    question: makeQuestion(id: "q3", knowledgePoint: "Flow Control"),
                    selectedOptionID: "A",
                    isCorrect: true
                )
            ],
            courseID: courseID,
            createdAt: Date(timeIntervalSince1970: 200)
        )

        let pointsAfterMixed = QuizAnalyzer.weakPoints(from: [mixed])
        XCTAssertEqual(pointsAfterMixed.count, 1)
        XCTAssertTrue(pointsAfterMixed[0].lastWasIncorrect)

        let pointsAfterLaterCorrect = QuizAnalyzer.weakPoints(from: [laterCorrect, mixed])
        XCTAssertTrue(pointsAfterLaterCorrect.isEmpty)
    }

    func testSummaryComputesCountsAverageRecentScoresAndWeakPoints() {
        let courseID = UUID()
        let attempt1 = makeAttempt(
            records: [
                QuizAnswerRecord(question: makeQuestion(id: "q1", knowledgePoint: "Slow Start"), selectedOptionID: "A", isCorrect: true),
                QuizAnswerRecord(question: makeQuestion(id: "q2", knowledgePoint: "Slow Start"), selectedOptionID: "B", isCorrect: false),
                QuizAnswerRecord(question: makeQuestion(id: "q3", knowledgePoint: "Slow Start"), selectedOptionID: "A", isCorrect: true)
            ],
            courseID: courseID,
            createdAt: Date(timeIntervalSince1970: 100)
        )
        let attempt2 = makeAttempt(
            records: [
                QuizAnswerRecord(question: makeQuestion(id: "q4", knowledgePoint: "Flow Control"), selectedOptionID: "A", isCorrect: true),
                QuizAnswerRecord(question: makeQuestion(id: "q5", knowledgePoint: "Flow Control"), selectedOptionID: "A", isCorrect: true),
                QuizAnswerRecord(question: makeQuestion(id: "q6", knowledgePoint: "Flow Control"), selectedOptionID: "A", isCorrect: true)
            ],
            courseID: courseID,
            createdAt: Date(timeIntervalSince1970: 200)
        )

        let summary = QuizAnalyzer.summary(from: [attempt1, attempt2], recentLimit: 1)

        XCTAssertEqual(summary.attemptCount, 2)
        // (2/3 + 3/3) / 2 = 83.33% -> 83
        XCTAssertEqual(summary.averageAccuracy, 83)
        XCTAssertEqual(summary.recentAttempts.count, 1)
        XCTAssertEqual(summary.recentAttempts[0].createdAt, Date(timeIntervalSince1970: 200))
        XCTAssertEqual(summary.recentAttempts[0].score, 100)
        XCTAssertEqual(summary.weakPoints.map(\.knowledgePoint), ["Slow Start"])
    }

    @MainActor
    func testAttemptJSONRoundTripAndInvalidJSONFallback() throws {
        let quiz = makeQuiz()
        let result = QuizGrader.grade(quiz: quiz, answers: ["q1": "A", "q2": "B", "q3": "B"])
        let attempt = QuizAttempt(
            courseID: UUID(),
            topic: quiz.topic,
            score: result.score,
            totalQuestions: result.totalQuestions,
            correctCount: result.correctCount,
            records: result.records,
            weakPoints: result.incorrectKnowledgePoints
        )

        XCTAssertEqual(attempt.records, result.records)
        XCTAssertEqual(attempt.weakPoints, ["Slow Start", "Flow Control"])

        let invalid = QuizAttempt(
            courseID: UUID(),
            topic: "Broken",
            score: 0,
            totalQuestions: 0,
            correctCount: 0,
            records: [],
            weakPoints: []
        )
        invalid.questionsAndAnswersJSON = "not-json"
        invalid.weakPointsJSON = "not-json"
        XCTAssertTrue(invalid.records.isEmpty)
        XCTAssertTrue(invalid.weakPoints.isEmpty)
    }
}
