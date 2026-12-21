import Foundation

struct TextChunk: Codable, Identifiable, Equatable, Sendable {
    let id: String
    let materialID: UUID
    let materialTitle: String
    let pageNumber: Int // 从 1 开始
    let content: String
}
