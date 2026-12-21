import Foundation
import SwiftData

@Model
final class Course {
    @Attribute(.unique) var id: UUID
    var title: String
    var summary: String
    var createdAt: Date

    init(
        id: UUID = UUID(),
        title: String,
        summary: String,
        createdAt: Date = .now
    ) {
        self.id = id
        self.title = title
        self.summary = summary
        self.createdAt = createdAt
    }
}
