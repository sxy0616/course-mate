import Foundation
import SwiftData

enum MaterialIndexStatus: String, CaseIterable {
    case pending
    case indexing
    case ready
    case failed
}

@Model
final class StudyMaterial {
    @Attribute(.unique) var id: UUID
    var courseID: UUID
    var title: String
    var storedFileName: String
    var pageCount: Int
    var importedAt: Date
    var indexStatus: String

    init(
        id: UUID = UUID(),
        courseID: UUID,
        title: String,
        storedFileName: String,
        pageCount: Int,
        importedAt: Date = .now,
        indexStatus: String = MaterialIndexStatus.pending.rawValue
    ) {
        self.id = id
        self.courseID = courseID
        self.title = title
        self.storedFileName = storedFileName
        self.pageCount = pageCount
        self.importedAt = importedAt
        self.indexStatus = indexStatus
    }

    var status: MaterialIndexStatus {
        get { MaterialIndexStatus(rawValue: indexStatus) ?? .pending }
        set { indexStatus = newValue.rawValue }
    }
}
