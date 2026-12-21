import Foundation
import SwiftData

@Model
final class ChatMessage {
    @Attribute(.unique) var id: UUID
    var courseID: UUID
    var role: String
    var content: String
    var sourcePagesJSON: String
    var createdAt: Date

    init(
        id: UUID = UUID(),
        courseID: UUID,
        role: ChatRole,
        content: String,
        sources: [ChatSourceReference] = [],
        createdAt: Date = .now
    ) {
        self.id = id
        self.courseID = courseID
        self.role = role.rawValue
        self.content = content
        self.sourcePagesJSON = Self.encodeSources(sources)
        self.createdAt = createdAt
    }

    var chatRole: ChatRole {
        ChatRole(rawValue: role) ?? .assistant
    }

    var sources: [ChatSourceReference] {
        guard let data = sourcePagesJSON.data(using: .utf8) else { return [] }
        return (try? JSONDecoder().decode([ChatSourceReference].self, from: data)) ?? []
    }

    static func encodeSources(_ sources: [ChatSourceReference]) -> String {
        guard !sources.isEmpty else { return "[]" }
        let encoder = JSONEncoder()
        guard let data = try? encoder.encode(sources),
              let string = String(data: data, encoding: .utf8) else {
            return "[]"
        }
        return string
    }
}
