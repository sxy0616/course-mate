import SwiftUI
import SwiftData

struct CourseHomeView: View {
    @Environment(AppContainer.self) private var container
    @Query(sort: \Course.createdAt) private var courses: [Course]
    @Query(sort: \StudyMaterial.importedAt) private var materials: [StudyMaterial]
    @Query(sort: \ChatMessage.createdAt, order: .reverse) private var messages: [ChatMessage]
    @Query(sort: \QuizAttempt.createdAt, order: .reverse) private var attempts: [QuizAttempt]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    if let course = courses.first {
                        heroCard(course)
                        quickEntries(course)
                        overviewSection
                        privacyNote
                    } else if let message = container.startupErrorMessage {
                        startupErrorView(message)
                    } else {
                        loadingView
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .appBackground()
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    // MARK: - 顶部

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text("课伴 CourseMate")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.accent)
                Text("期末复习，从这里开始")
                    .font(.title2.bold())
            }
            Spacer(minLength: 8)
            AIModeBadge(mode: container.aiMode)
        }
    }

    private var lastStudyText: String {
        messages.first.map { $0.createdAt.formatted(date: .abbreviated, time: .shortened) } ?? "尚未开始"
    }

    private var lastAttemptText: String {
        guard let attempt = attempts.first else { return "暂无记录" }
        return "\(attempt.score) 分 · 答对 \(attempt.correctCount)/\(attempt.totalQuestions)"
    }

    private var courseMaterials: [StudyMaterial] {
        guard let course = courses.first else { return [] }
        return materials.filter { $0.courseID == course.id }
    }

    private var totalPageCount: Int {
        courseMaterials.reduce(0) { $0 + $1.pageCount }
    }

    // MARK: - 课程主卡片

    private func heroCard(_ course: Course) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(systemName: "network")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(AppTheme.accent)
                    .frame(width: 44, height: 44)
                    .background(.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 13, style: .continuous))

                VStack(alignment: .leading, spacing: 3) {
                    Text(course.title)
                        .font(.title3.bold())
                        .foregroundStyle(.white)
                    Text("示例课程 · 计算机网络")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.8))
                }
                Spacer(minLength: 0)
            }

            Text(course.summary)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.88))
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 8) {
                heroMetric(value: "\(courseMaterials.count)", unit: "份资料")
                heroMetric(value: "\(totalPageCount)", unit: "页")
                heroMetric(value: attempts.first.map { "\($0.score)" } ?? "—", unit: "最近得分")
            }

            NavigationLink {
                CourseDetailView(course: course)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "play.fill")
                        .font(.caption.weight(.bold))
                    Text("继续学习")
                        .font(.subheadline.weight(.semibold))
                }
                .foregroundStyle(AppTheme.accentDeep)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(.white, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("继续学习")
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.accentGradient, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: AppTheme.accent.opacity(0.3), radius: 18, x: 0, y: 10)
    }

    private func heroMetric(value: String, unit: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.headline.weight(.bold))
                .foregroundStyle(.white)
            Text(unit)
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.75))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
    }

    // MARK: - 快捷入口

    private func quickEntries(_ course: Course) -> some View {
        HStack(spacing: 10) {
            NavigationLink {
                MaterialLibraryView(course: course)
            } label: {
                quickEntry(title: "课程资料", subtitle: "PDF 与索引", systemImage: "doc.text.fill", tint: AppTheme.accent)
            }
            .buttonStyle(.plain)

            NavigationLink {
                TutorChatView(course: course)
            } label: {
                quickEntry(title: "AI 答疑", subtitle: "带页码来源", systemImage: "bubble.left.and.text.bubble.right.fill", tint: AppTheme.indigo)
            }
            .buttonStyle(.plain)

            NavigationLink {
                QuizView(course: course)
            } label: {
                quickEntry(title: "知识点练习", subtitle: "3 道单选题", systemImage: "checklist", tint: AppTheme.teal)
            }
            .buttonStyle(.plain)
        }
    }

    private func quickEntry(
        title: String,
        subtitle: String,
        systemImage: String,
        tint: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            IconTile(systemName: systemImage, tint: tint, size: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard(padding: 12)
    }

    // MARK: - 学习概览

    private var overviewSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "学习概览", subtitle: "最近的提问与测验结果会自动保存在本机")
            HStack(spacing: 12) {
                StatCard(
                    title: "最近学习",
                    value: lastStudyText,
                    systemImage: "clock.fill",
                    tint: AppTheme.indigo
                )
                StatCard(
                    title: "最近测验",
                    value: lastAttemptText,
                    systemImage: "chart.bar.fill",
                    tint: AppTheme.teal
                )
            }
        }
    }

    private var privacyNote: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "lock.shield.fill")
                .foregroundStyle(AppTheme.accent)
                .font(.footnote)
                .padding(.top, 1)
            Text("回答只基于本地检索到的 1–3 个资料片段，整份 PDF 不会上传；资料与记录均保存在本机。")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .appCard(padding: 14)
    }

    // MARK: - 状态

    private var loadingView: some View {
        HStack(spacing: 12) {
            ProgressView()
            Text("正在准备示例课程…")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
    }

    private func startupErrorView(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("示例课程加载失败", systemImage: "exclamationmark.triangle.fill")
                .font(.headline)
                .foregroundStyle(AppTheme.amber)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Button("重试") {
                container.retryBootstrap()
            }
            .buttonStyle(FilledActionButtonStyle())
        }
        .appCard()
    }
}

#Preview {
    let container = AppContainer.preview()
    return CourseHomeView()
        .environment(container)
        .modelContainer(container.modelContainer)
}
