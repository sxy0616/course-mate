import Foundation

struct AppPaths: Sendable {
    let applicationSupport: URL

    init(applicationSupport: URL = AppPaths.live().applicationSupport) {
        self.applicationSupport = applicationSupport
    }

    static func live() -> AppPaths {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return AppPaths(applicationSupport: base)
    }

    var materialsDirectory: URL {
        applicationSupport.appending(path: "Materials", directoryHint: .isDirectory)
    }

    var indexesDirectory: URL {
        applicationSupport.appending(path: "Indexes", directoryHint: .isDirectory)
    }

    func materialFileURL(named storedFileName: String) -> URL {
        materialsDirectory.appending(path: storedFileName)
    }

    func indexFileURL(for materialID: UUID) -> URL {
        indexesDirectory.appending(path: "\(materialID.uuidString).json")
    }

    func ensureDirectoriesExist() throws {
        let fileManager = FileManager.default
        try fileManager.createDirectory(at: materialsDirectory, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: indexesDirectory, withIntermediateDirectories: true)
    }
}
