import Foundation
import PDFKit

struct PDFTextPage: Equatable, Sendable {
    let pageNumber: Int // 从 1 开始
    let text: String
}

struct PDFTextDocument: Equatable, Sendable {
    let pageCount: Int
    let pages: [PDFTextPage]
}

enum PDFTextExtractionError: Error, LocalizedError, Equatable {
    case fileNotFound
    case unreadablePDF
    case noExtractableText(pageCount: Int)

    var errorDescription: String? {
        switch self {
        case .fileNotFound:
            return "找不到要解析的 PDF 文件。"
        case .unreadablePDF:
            return "无法读取该 PDF 文件，文件可能已损坏或不是有效的 PDF。"
        case .noExtractableText:
            return "未提取到可搜索文字，该 PDF 可能是扫描版或空文档。"
        }
    }
}

struct PDFTextExtractor: Sendable {
    func extractDocument(from url: URL) throws -> PDFTextDocument {
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory),
              !isDirectory.boolValue else {
            throw PDFTextExtractionError.fileNotFound
        }

        guard let document = PDFDocument(url: url) else {
            throw PDFTextExtractionError.unreadablePDF
        }

        let pageCount = document.pageCount
        guard pageCount > 0 else {
            throw PDFTextExtractionError.noExtractableText(pageCount: 0)
        }

        var pages: [PDFTextPage] = []
        for index in 0..<pageCount {
            guard let page = document.page(at: index) else { continue }
            let rawText = page.string ?? ""
            let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue } // 空页跳过，但保留原始页码
            pages.append(PDFTextPage(pageNumber: index + 1, text: trimmed))
        }

        guard !pages.isEmpty else {
            throw PDFTextExtractionError.noExtractableText(pageCount: pageCount)
        }

        return PDFTextDocument(pageCount: pageCount, pages: pages)
    }
}
