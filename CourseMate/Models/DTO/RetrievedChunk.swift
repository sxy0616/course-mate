import Foundation

struct RetrievedChunk: Codable, Identifiable, Equatable, Sendable {
    let id: String
    let materialID: UUID
    let materialTitle: String
    let pageNumber: Int // 从 1 开始
    let content: String
    let score: Double

    init(chunk: TextChunk, score: Double) {
        self.id = chunk.id
        self.materialID = chunk.materialID
        self.materialTitle = chunk.materialTitle
        self.pageNumber = chunk.pageNumber
        self.content = chunk.content
        self.score = score
    }
}
