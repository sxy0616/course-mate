import SwiftUI
import SwiftData

struct CourseHomeView: View {
    @Environment(AppContainer.self) private var container
    @Query(sort: \Course.createdAt) private var courses: [Course]
    @Query(sort: \ChatMessage.createdAt, order: .reverse) private var messages: [ChatMessage]
    @Query(sort: \QuizAttempt.createdAt, order: .reverse) private var attempts: [QuizAttempt]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    if let course = courses.first {
                        courseCard(course)
                        actionButtons(course)
                    } else if let message = container.startupErrorMessage {
                        startupErrorView(message)
                    } else {
                        loadingView
                    }
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("课程")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("CourseMate")
                    .font(.largeTitle.bold())
                Spacer()
                modeBadge
            }
            Text("课伴 · 面向期末复习的 AI 课程助手")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var modeBadge: some View {
        AIModeBadge(mode: container.aiMode)
    }

    private var lastStudyText: String {
        messages.first.map { $0.createdAt.formatted(date: .abbreviated, time: .shortened) } ?? "尚未开始"
    }

    private var lastAttemptText: String {
        guard let attempt = attempts.first else { return "暂无记录" }
        return "\(attempt.score) 分（\(attempt.correctCount) / \(attempt.totalQuestions) 题）"
    }

    private func courseCard(_ course: Course) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(systemName: "network")
                    .font(.title2)
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 12))

                VStack(alignment: .leading, spacing: 4) {
                    Text(course.title)
                        .font(.title3.bold())
                    Text("示例课程")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Text(course.summary)
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Divider()

            HStack(spacing: 0) {
                statItem(title: "最近学习", value: lastStudyText)
                Divider()
                    .frame(height: 32)
                statItem(title: "最近测验", value: lastAttemptText)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private func statItem(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.subheadline.weight(.medium))
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
    }

    private func actionButtons(_ course: Course) -> some View {
        VStack(spacing: 12) {
            NavigationLink {
                CourseDetailView(course: course)
            } label: {
                Label("继续学习", systemImage: "arrow.right.circle.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.borderedProminent)

            NavigationLink {
                MaterialLibraryView(course: course)
            } label: {
                Label("课程资料", systemImage: "doc.text")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.bordered)
        }
    }

    private var loadingView: some View {
        HStack(spacing: 12) {
            ProgressView()
            Text("正在准备示例课程…")
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private func startupErrorView(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("示例课程加载失败", systemImage: "exclamationmark.triangle")
                .font(.headline)
                .foregroundStyle(.orange)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Button("重试") {
                container.retryBootstrap()
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }
}

#Preview {
    let container = AppContainer.preview()
    return CourseHomeView()
        .environment(container)
        .modelContainer(container.modelContainer)
}
