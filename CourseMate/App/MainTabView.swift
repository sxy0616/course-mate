import SwiftUI

struct MainTabView: View {
    var body: some View {
        TabView {
            CourseHomeView()
                .tabItem {
                    Label("课程", systemImage: "book.closed")
                }

            StudyReportView()
                .tabItem {
                    Label("复习记录", systemImage: "chart.bar.doc.horizontal")
                }

            SettingsView()
                .tabItem {
                    Label("设置", systemImage: "gearshape")
                }
        }
    }
}

#Preview {
    let container = AppContainer.preview()
    MainTabView()
        .environment(container)
        .modelContainer(container.modelContainer)
}
