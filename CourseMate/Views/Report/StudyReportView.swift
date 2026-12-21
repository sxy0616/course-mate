import SwiftUI
import SwiftData

struct StudyReportView: View {
    @Query(sort: \QuizAttempt.createdAt, order: .forward)
    private var attempts: [QuizAttempt]
    @Query(sort: \Course.createdAt, order: .forward)
    private var courses: [Course]

    var body: some View {
        NavigationStack {
            Group {
                if attempts.isEmpty {
                    ContentUnavailableView(
                        "暂无学习记录",
                        systemImage: "chart.bar.doc.horizontal",
                        description: Text("完成练习后，这里会显示测验次数、平均正确率和需要复习的薄弱知识点。")
                    )
                } else {
                    reportList
                }
            }
            .navigationTitle("复习记录")
        }
    }

    private var reportList: some View {
        let summary = QuizAnalyzer.summary(from: attempts)
        return List {
            Section("学习概览") {
                LabeledContent("测验次数", value: "\(summary.attemptCount) 次")
                LabeledContent(
                    "平均正确率",
                    value: summary.averageAccuracy.map { "\($0)%" } ?? "—"
                )
            }

            Section {
                if summary.weakPoints.isEmpty {
                    Label("暂无薄弱知识点，继续保持。", systemImage: "checkmark.circle")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(summary.weakPoints) { point in
                        weakPointRow(point)
                    }
                }
            } header: {
                Text("薄弱知识点")
            } footer: {
                Text("规则：某知识点最近一次练习答错，或累计答错至少 2 次，即标记为需要复习。")
            }

            Section("最近测验") {
                ForEach(summary.recentAttempts) { attempt in
                    recentAttemptRow(attempt)
                }
            }
        }
        .listStyle(.insetGrouped)
    }

    private func weakPointRow(_ point: WeakPointStat) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(point.knowledgePoint)
                    .font(.headline)
                Spacer()
                Label("需要复习", systemImage: "exclamationmark.triangle.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.orange)
            }

            Text("\(point.reasonDescription) · 累计答错 \(point.wrongCount) 次 / 共 \(point.totalCount) 题")
                .font(.footnote)
                .foregroundStyle(.secondary)

            if let course = courses.first(where: { $0.id == point.courseID }) {
                NavigationLink {
                    TutorChatView(
                        course: course,
                        initialQuestion: QuizTopic.promptQuestion(for: point.knowledgePoint)
                    )
                } label: {
                    Label("针对该知识点复习", systemImage: "bubble.left.and.text.bubble.right")
                        .font(.subheadline.weight(.medium))
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func recentAttemptRow(_ attempt: QuizAttemptSummary) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(attempt.topic)
                    .font(.subheadline.weight(.medium))
                Text(attempt.createdAt.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text("\(attempt.score) 分")
                    .font(.headline)
                    .foregroundStyle(attempt.score >= 60 ? Color.accentColor : Color.orange)
                Text("答对 \(attempt.correctCount) / \(attempt.totalQuestions) 题")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

#Preview {
    let container = AppContainer.preview()
    return StudyReportView()
        .environment(container)
        .modelContainer(container.modelContainer)
}
