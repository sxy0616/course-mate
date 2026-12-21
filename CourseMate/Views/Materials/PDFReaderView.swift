import SwiftUI
import PDFKit

struct PDFReaderView: View {
    private enum DocumentState: Equatable, Sendable {
        case checking
        case ready
        case missing
        case unreadable
        case empty
    }

    let title: String
    let fileURL: URL

    @State private var currentPageNumber: Int
    @State private var pageCount: Int
    @State private var documentState: DocumentState = .checking

    init(title: String, fileURL: URL, initialPageCount: Int = 0, initialPageNumber: Int = 1) {
        self.title = title
        self.fileURL = fileURL
        _currentPageNumber = State(initialValue: max(1, initialPageNumber))
        _pageCount = State(initialValue: max(0, initialPageCount))
    }

    var body: some View {
        Group {
            switch documentState {
            case .checking:
                ProgressView("正在打开 PDF…")
            case .ready:
                PDFKitView(
                    documentURL: fileURL,
                    currentPageNumber: $currentPageNumber,
                    pageCount: $pageCount
                )
            case .missing:
                ContentUnavailableView(
                    "找不到 PDF 文件",
                    systemImage: "doc.questionmark",
                    description: Text("该资料文件可能已被移除，请重新导入。")
                )
            case .unreadable:
                ContentUnavailableView(
                    "无法打开 PDF 文件",
                    systemImage: "exclamationmark.triangle",
                    description: Text("该 PDF 文件可能已损坏或不是有效的 PDF。")
                )
            case .empty:
                ContentUnavailableView(
                    "PDF 内容为空",
                    systemImage: "doc",
                    description: Text("该 PDF 文件没有任何页面。")
                )
            }
        }
        .safeAreaInset(edge: .bottom) {
            if documentState == .ready {
                pageControls
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: fileURL) {
            await inspectDocument()
        }
    }

    private var pageControls: some View {
        HStack {
            Button {
                if currentPageNumber > 1 {
                    currentPageNumber -= 1
                }
            } label: {
                Label("上一页", systemImage: "chevron.left")
            }
            .disabled(currentPageNumber <= 1)

            Spacer()

            Text(pageCount > 0 ? "第 \(currentPageNumber) / \(pageCount) 页" : "第 \(currentPageNumber) 页")
                .font(.footnote.monospacedDigit())
                .foregroundStyle(.secondary)

            Spacer()

            Button {
                if currentPageNumber < pageCount {
                    currentPageNumber += 1
                }
            } label: {
                Label("下一页", systemImage: "chevron.right")
            }
            .disabled(pageCount == 0 || currentPageNumber >= pageCount)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(.bar, ignoresSafeAreaEdges: .bottom)
    }

    private func inspectDocument() async {
        let url = fileURL
        guard FileManager.default.fileExists(atPath: url.path) else {
            documentState = .missing
            return
        }

        let resolvedState: DocumentState = await Task.detached(priority: .userInitiated) {
            guard let document = PDFDocument(url: url) else { return .unreadable }
            return document.pageCount > 0 ? .ready : .empty
        }.value

        if Task.isCancelled {
            return
        }
        documentState = resolvedState
        if resolvedState == .ready, let document = PDFDocument(url: url) {
            pageCount = document.pageCount
            currentPageNumber = min(max(1, currentPageNumber), document.pageCount)
        }
    }
}

#Preview {
    NavigationStack {
        PDFReaderView(
            title: "计算机网络示例讲义",
            fileURL: URL(fileURLWithPath: "/tmp/does-not-exist.pdf")
        )
    }
}
