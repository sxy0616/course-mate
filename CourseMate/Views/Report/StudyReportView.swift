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
                    emptyState
                } else {
                    reportContent
                }
            }
            .appBackground()
            .navigationTitle("复习记录")
        }
    }

    // MARK: - 空状态

    private var emptyState: some View {
        VStack(spacing: 16) {
            IconTile(systemName: "chart.bar.doc.horizontal", tint: AppTheme.accent, size: 64)
            VStack(spacing: 6) {
                Text("暂无学习记录")
                    .font(.title3.bold())
                Text("完成练习后，这里会显示测验次数、平均正确率和需要复习的薄弱知识点。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            if let course = courses.first {
                NavigationLink {
                    QuizView(course: course)
                } label: {
                    Label("去生成第一份练习", systemImage: "wand.and.stars")
                }
                .buttonStyle(FilledActionButtonStyle())
                .padding(.top, 4)
            }
        }
        .padding(24)
        .frame(maxWidth: 420)
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - 报告内容

    private var reportContent: some View {
        let summary = QuizAnalyzer.summary(from: attempts)
        return ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                overviewCard(summary)
                weakPointSection(summary)
                recentSection(summary)
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
    }

    private func overviewCard(_ summary: StudyReportSummary) -> some View {
        let average = summary.averageAccuracy ?? 0
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 18) {
                ScoreRing(score: average, size: 92, lineWidth: 9, caption: "%")
                VStack(alignment: .leading, spacing: 10) {
                    overviewRow(
                        title: "测验次数",
                        value: "\(summary.attemptCount) 次",
                        systemImage: "checklist",
                        tint: AppTheme.accent
                    )
                    overviewRow(
                        title: "需要复习",
                        value: summary.weakPoints.isEmpty ? "暂无" : "\(summary.weakPoints.count) 个知识点",
                        systemImage: "exclamationmark.triangle.fill",
                        tint: summary.weakPoints.isEmpty ? AppTheme.teal : AppTheme.amber
                    )
                }
            }
            Text("平均正确率按全部测验记录计算")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .appCard()
    }

    private func overviewRow(
        title: String,
        value: String,
        systemImage: String,
        tint: Color
    ) -> some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage)
                .font(.caption.weight(.semibold))
                .foregroundStyle(tint)
                .frame(width: 18)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.subheadline.weight(.semibold))
            }
        }
    }

    private func weakPointSection(_ summary: StudyReportSummary) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "薄弱知识点", subtitle: "最近一次答错或累计答错 2 次的知识点")
            if summary.weakPoints.isEmpty {
                HStack(spacing: 10) {
                    IconTile(systemName: "checkmark.seal.fill", tint: AppTheme.teal, size: 34)
                    Text("暂无薄弱知识点，继续保持。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .appCard(padding: 14)
            } else {
                ForEach(summary.weakPoints) { point in
                    weakPointCard(point)
                }
            }
        }
    }

    private func weakPointCard(_ point: WeakPointStat) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(point.knowledgePoint)
                    .font(.headline)
                Spacer(minLength: 4)
                TagChip(text: "需要复习", tint: AppTheme.amber, systemImage: "exclamationmark.triangle.fill")
            }

            Text("\(point.reasonDescription) · 累计答错 \(point.wrongCount) 次 / 共 \(point.totalCount) 题")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if let course = courses.first(where: { $0.id == point.courseID }) {
                NavigationLink {
                    TutorChatView(
                        course: course,
                        initialQuestion: QuizTopic.promptQuestion(for: point.knowledgePoint)
                    )
                } label: {
                    Label("针对该知识点复习", systemImage: "arrow.right.circle.fill")
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(OutlineActionButtonStyle())
            }
        }
        .appCard()
    }

    private func recentSection(_ summary: StudyReportSummary) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "最近测验", subtitle: "最近 5 次练习成绩")
            ForEach(summary.recentAttempts) { attempt in
                recentAttemptRow(attempt)
            }
        }
    }

    private func recentAttemptRow(_ attempt: QuizAttemptSummary) -> some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(spacing: 2) {
                Text("\(attempt.score)")
                    .font(.title3.bold())
                    .foregroundStyle(attempt.score >= 60 ? AppTheme.accent : AppTheme.amber)
                Text("分")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .frame(width: 52, height: 52)
            .background(
                (attempt.score >= 60 ? AppTheme.accent : AppTheme.amber).opacity(0.1),
                in: RoundedRectangle(cornerRadius: 13, style: .continuous)
            )

            VStack(alignment: .leading, spacing: 3) {
                Text(attempt.topic)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text("\(attempt.createdAt.formatted(date: .abbreviated, time: .shortened)) · 答对 \(attempt.correctCount) / \(attempt.totalQuestions) 题")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
        }
        .appCard(padding: 14)
    }
}

#Preview {
    let container = AppContainer.preview()
    return StudyReportView()
        .environment(container)
        .modelContainer(container.modelContainer)
}
