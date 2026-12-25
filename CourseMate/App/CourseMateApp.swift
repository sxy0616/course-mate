import SwiftUI

@main
struct CourseMateApp: App {
    @State private var container = AppContainer()

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environment(container)
                .tint(AppTheme.accent)
        }
        .modelContainer(container.modelContainer)
    }
}
