import SwiftUI
import SwiftData

struct CourseDetailView: View {
    let course: Course

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                summaryCard
                entriesSection
                hintCard
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .appBackground()
        .navigationTitle(course.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                IconTile(systemName: "network", tint: AppTheme.accent, size: 38)
                VStack(alignment: .leading, spacing: 2) {
                    Text("课程简介")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(course.title)
                        .font(.headline)
                }
            }
            Text(course.summary)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .appCard()
    }

    private var entriesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "学习入口", subtitle: "按「资料 → 答疑 → 练习」的顺序完成一轮复习")
            entryCard(
                title: "课程资料",
                subtitle: "查看 PDF、导入新资料并建立检索索引",
                systemImage: "doc.text.fill",
                tint: AppTheme.accent
            ) {
                MaterialLibraryView(course: course)
            }
            entryCard(
                title: "AI 答疑",
                subtitle: "基于课程资料回答，并标注材料与页码",
                systemImage: "bubble.left.and.text.bubble.right.fill",
                tint: AppTheme.indigo
            ) {
                TutorChatView(course: course)
            }
            entryCard(
                title: "知识点练习",
                subtitle: "生成 3 道单选题，提交后查看解析与薄弱点",
                systemImage: "checklist",
                tint: AppTheme.teal
            ) {
                QuizView(course: course)
            }
        }
    }

    private func entryCard<Destination: View>(
        title: String,
        subtitle: String,
        systemImage: String,
        tint: Color,
        @ViewBuilder destination: () -> Destination
    ) -> some View {
        NavigationLink {
            destination()
        } label: {
            HStack(spacing: 14) {
                IconTile(systemName: systemImage, tint: tint, size: 44)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 6)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .appCard()
        }
        .buttonStyle(.plain)
    }

    private var hintCard: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "lightbulb.fill")
                .font(.footnote)
                .foregroundStyle(AppTheme.amber)
                .padding(.top, 1)
            Text("建议演示顺序：查看资料 → 提问并核对来源页码 → 生成练习并答错一题 → 在「复习记录」查看薄弱点 → 针对性复习。")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .appCard(padding: 14)
    }
}

#Preview {
    let container = AppContainer.preview()
    let context = container.modelContainer.mainContext
    let course = (try? context.fetch(FetchDescriptor<Course>()).first)
        ?? Course(title: "计算机网络", summary: "示例课程")
    return NavigationStack {
        CourseDetailView(course: course)
    }
    .environment(container)
    .modelContainer(container.modelContainer)
}
