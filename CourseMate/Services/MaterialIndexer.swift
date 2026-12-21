import Foundation

struct MaterialIndexingResult: Equatable, Sendable {
    let pageCount: Int
    let chunks: [TextChunk]
}

struct MaterialIndexer: Sendable {
    let paths: AppPaths
    let extractor: PDFTextExtractor
    let chunker: TextChunker

    init(
        paths: AppPaths = .live(),
        extractor: PDFTextExtractor = PDFTextExtractor(),
        chunker: TextChunker = TextChunker()
    ) {
        self.paths = paths
        self.extractor = extractor
        self.chunker = chunker
    }

    func index(materialID: UUID, materialTitle: String, pdfURL: URL) async throws -> MaterialIndexingResult {
        let paths = self.paths
        let extractor = self.extractor
        let chunker = self.chunker

        return try await Task.detached(priority: .userInitiated) {
            let document = try extractor.extractDocument(from: pdfURL)
            let chunks = chunker.chunks(
                forPages: document.pages,
                materialID: materialID,
                materialTitle: materialTitle
            )

            try paths.ensureDirectoriesExist()
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(chunks)
            try data.write(to: paths.indexFileURL(for: materialID), options: .atomic)

            return MaterialIndexingResult(pageCount: document.pageCount, chunks: chunks)
        }.value
    }

    func loadChunks(for materialID: UUID) throws -> [TextChunk] {
        let data = try Data(contentsOf: paths.indexFileURL(for: materialID))
        return try JSONDecoder().decode([TextChunk].self, from: data)
    }
}
