import SwiftUI

struct PDFReaderView: View {
    let title: String
    let fileURL: URL

    @State private var currentPageNumber: Int
    @State private var pageCount: Int

    init(title: String, fileURL: URL, initialPageCount: Int = 0, initialPageNumber: Int = 1) {
        self.title = title
        self.fileURL = fileURL
        _currentPageNumber = State(initialValue: max(1, initialPageNumber))
        _pageCount = State(initialValue: max(0, initialPageCount))
    }

    var body: some View {
        Group {
            if FileManager.default.fileExists(atPath: fileURL.path) {
                PDFKitView(
                    documentURL: fileURL,
                    currentPageNumber: $currentPageNumber,
                    pageCount: $pageCount
                )
            } else {
                ContentUnavailableView(
                    "找不到 PDF 文件",
                    systemImage: "doc.questionmark",
                    description: Text("该资料文件可能已被移除，请重新导入。")
                )
            }
        }
        .safeAreaInset(edge: .bottom) {
            if FileManager.default.fileExists(atPath: fileURL.path) {
                pageControls
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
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
}

#Preview {
    NavigationStack {
        PDFReaderView(
            title: "计算机网络示例讲义",
            fileURL: URL(fileURLWithPath: "/tmp/does-not-exist.pdf")
        )
    }
}
