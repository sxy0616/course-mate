import SwiftUI
import SwiftData

struct CourseDetailView: View {
    let course: Course

    var body: some View {
        List {
            Section {
                Text(course.summary)
                    .foregroundStyle(.secondary)
            }

            Section("学习入口") {
                NavigationLink {
                    MaterialLibraryView(course: course)
                } label: {
                    Label("课程资料", systemImage: "doc.text")
                }
                NavigationLink {
                    TutorChatView(course: course)
                } label: {
                    Label("AI 答疑", systemImage: "bubble.left.and.text.bubble.right")
                }

                NavigationLink {
                    QuizView(course: course)
                } label: {
                    Label("知识点练习", systemImage: "checklist")
                }
            }
        }
        .navigationTitle(course.title)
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
