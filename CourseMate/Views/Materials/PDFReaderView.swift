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

    private var pageProgress: Double {
        guard pageCount > 0 else { return 0 }
        return min(max(Double(currentPageNumber) / Double(pageCount), 0), 1)
    }

    var body: some View {
        Group {
            switch documentState {
            case .checking:
                ProgressView("正在打开 PDF…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .ready:
                PDFKitView(
                    documentURL: fileURL,
                    currentPageNumber: $currentPageNumber,
                    pageCount: $pageCount
                )
            case .missing:
                unavailableView(
                    title: "找不到 PDF 文件",
                    systemImage: "doc.questionmark",
                    description: "该资料文件可能已被移除，请重新导入。"
                )
            case .unreadable:
                unavailableView(
                    title: "无法打开 PDF 文件",
                    systemImage: "exclamationmark.triangle",
                    description: "该 PDF 文件可能已损坏或不是有效的 PDF。"
                )
            case .empty:
                unavailableView(
                    title: "PDF 内容为空",
                    systemImage: "doc",
                    description: "该 PDF 文件没有任何页面。"
                )
            }
        }
        .appBackground()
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
        VStack(spacing: 8) {
            ProgressView(value: pageProgress)
                .tint(AppTheme.accent)

            HStack(spacing: 16) {
                pageButton(systemImage: "chevron.left", label: "上一页", enabled: currentPageNumber > 1) {
                    if currentPageNumber > 1 { currentPageNumber -= 1 }
                }

                VStack(spacing: 1) {
                    Text("\(currentPageNumber) / \(max(pageCount, 1))")
                        .font(.subheadline.weight(.semibold).monospacedDigit())
                    Text("页码")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .frame(minWidth: 72)

                pageButton(
                    systemImage: "chevron.right",
                    label: "下一页",
                    enabled: pageCount > 0 && currentPageNumber < pageCount
                ) {
                    if currentPageNumber < pageCount { currentPageNumber += 1 }
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(.regularMaterial)
        .overlay(alignment: .top) {
            Divider()
        }
    }

    private func pageButton(
        systemImage: String,
        label: String,
        enabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.footnote.weight(.bold))
                .foregroundStyle(enabled ? AppTheme.accent : Color.secondary.opacity(0.4))
                .frame(width: 38, height: 38)
                .background(
                    (enabled ? AppTheme.accent : Color.secondary).opacity(0.1),
                    in: Circle()
                )
        }
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    private func unavailableView(
        title: String,
        systemImage: String,
        description: String
    ) -> some View {
        VStack(spacing: 16) {
            IconTile(systemName: systemImage, tint: AppTheme.amber, size: 60)
            VStack(spacing: 6) {
                Text(title)
                    .font(.headline)
                Text(description)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(24)
        .appCard(padding: 24)
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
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
