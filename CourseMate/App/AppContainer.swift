import Foundation
import Observation
import SwiftData

@MainActor
@Observable
final class AppContainer {
    private static let aiModeKey = "coursemate.aiMode"

    private let defaults: UserDefaults

    let paths: AppPaths
    let indexer: MaterialIndexer
    let speechService: SpeechService
    let modelContainer: ModelContainer

    private(set) var startupErrorMessage: String?

    var aiMode: AIMode {
        didSet {
            defaults.set(aiMode.rawValue, forKey: Self.aiModeKey)
        }
    }

    init(
        defaults: UserDefaults = .standard,
        paths: AppPaths = .live(),
        isStoredInMemoryOnly: Bool = false
    ) {
        self.defaults = defaults
        self.paths = paths
        self.indexer = MaterialIndexer(paths: paths)
        self.speechService = SpeechService()

        let schema = Schema([Course.self, StudyMaterial.self, ChatMessage.self, QuizAttempt.self])
        do {
            let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: isStoredInMemoryOnly)
            self.modelContainer = try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("无法创建 CourseMate 数据存储：\(error)")
        }

        let stored = defaults.string(forKey: Self.aiModeKey).flatMap(AIMode.init(rawValue:))
        self.aiMode = stored ?? .demo

        bootstrap()
    }

    func retryBootstrap() {
        bootstrap()
    }

    private func bootstrap() {
        do {
            try paths.ensureDirectoriesExist()
            try SampleCourseSeeder(paths: paths).seedIfNeeded(context: modelContainer.mainContext)
            startupErrorMessage = nil
        } catch {
            startupErrorMessage = "示例课程初始化失败：\(error.localizedDescription)"
        }
    }

    static func preview() -> AppContainer {
        let identifier = UUID().uuidString
        let temporaryRoot = FileManager.default.temporaryDirectory
            .appending(path: "CourseMatePreview-\(identifier)", directoryHint: .isDirectory)
        let defaults = UserDefaults(suiteName: "CourseMatePreview-\(identifier)") ?? .standard
        return AppContainer(
            defaults: defaults,
            paths: AppPaths(applicationSupport: temporaryRoot),
            isStoredInMemoryOnly: true
        )
    }
}
