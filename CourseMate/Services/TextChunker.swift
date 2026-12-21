import Foundation

struct TextChunker: Sendable {
    let maxChars: Int

    init(maxChars: Int = 600) {
        self.maxChars = max(1, maxChars)
    }

    func chunks(forPages pages: [PDFTextPage], materialID: UUID, materialTitle: String) -> [TextChunk] {
        var result: [TextChunk] = []

        for page in pages {
            let contents = splitPageText(page.text)
            for (index, content) in contents.enumerated() {
                result.append(
                    TextChunk(
                        id: "\(materialID.uuidString)-p\(page.pageNumber)-c\(index)",
                        materialID: materialID,
                        materialTitle: materialTitle,
                        pageNumber: page.pageNumber,
                        content: content
                    )
                )
            }
        }

        return result
    }

    private func splitPageText(_ text: String) -> [String] {
        let normalized = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")

        let lines = normalized
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        var chunks: [String] = []
        var current = ""

        func flush() {
            let trimmed = current.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                chunks.append(trimmed)
            }
            current = ""
        }

        for line in lines {
            let pieces = splitLongLine(line)
            for piece in pieces {
                if current.isEmpty {
                    current = piece
                } else if current.count + 1 + piece.count <= maxChars {
                    current += "\n" + piece
                } else {
                    flush()
                    current = piece
                }
            }
        }
        flush()

        return chunks
    }

    private func splitLongLine(_ line: String) -> [String] {
        guard line.count > maxChars else { return [line] }

        var pieces: [String] = []
        var remaining = line

        while remaining.count > maxChars {
            let endIndex = remaining.index(remaining.startIndex, offsetBy: maxChars)
            let prefix = remaining[..<endIndex]

            if let breakIndex = prefix.lastIndex(where: { "。！？；.!?; ".contains($0) }) {
                let cutIndex = remaining.index(after: breakIndex)
                let piece = String(remaining[..<cutIndex]).trimmingCharacters(in: .whitespaces)
                if !piece.isEmpty {
                    pieces.append(piece)
                }
                remaining = String(remaining[cutIndex...]).trimmingCharacters(in: .whitespaces)
            } else {
                pieces.append(String(prefix))
                remaining = String(remaining[endIndex...])
            }
        }

        if !remaining.isEmpty {
            pieces.append(remaining)
        }

        return pieces
    }
}
