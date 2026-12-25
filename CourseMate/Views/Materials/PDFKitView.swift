import SwiftUI
import PDFKit

struct PDFKitView: UIViewRepresentable {
    let documentURL: URL
    @Binding var currentPageNumber: Int
    @Binding var pageCount: Int

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> PDFView {
        let pdfView = PDFView()
        pdfView.autoScales = true
        pdfView.displayMode = .singlePageContinuous
        pdfView.displayDirection = .vertical
        pdfView.pageShadowsEnabled = true
        pdfView.backgroundColor = .systemGroupedBackground

        if let document = PDFDocument(url: documentURL) {
            pdfView.document = document
            let total = document.pageCount
            let targetPage = max(1, currentPageNumber)
            context.coordinator.applyInitialPage(
                in: pdfView,
                targetPage: targetPage,
                document: document
            )
            DispatchQueue.main.async {
                if pageCount != total {
                    pageCount = total
                }
            }
        }

        context.coordinator.pdfView = pdfView
        context.coordinator.startObservingPageChanges()

        return pdfView
    }

    func updateUIView(_ pdfView: PDFView, context: Context) {
        guard let document = pdfView.document, document.pageCount > 0 else { return }

        if pageCount != document.pageCount {
            let total = document.pageCount
            DispatchQueue.main.async {
                if pageCount != total {
                    pageCount = total
                }
            }
        }

        // 初次定位未完成时，交给 applyInitialPage 重试，避免被 PDFView 布局时
        // 自动跳回第 1 页的通知覆盖。
        guard context.coordinator.hasAppliedInitialPage else {
            context.coordinator.applyInitialPage(
                in: pdfView,
                targetPage: max(1, currentPageNumber),
                document: document
            )
            return
        }

        let targetIndex = max(0, min(currentPageNumber - 1, document.pageCount - 1))
        let currentIndex = pdfView.currentPage.map { document.index(for: $0) } ?? -1
        if currentIndex != targetIndex, let page = document.page(at: targetIndex) {
            pdfView.go(to: page)
        }
    }

    final class Coordinator: NSObject {
        var parent: PDFKitView
        weak var pdfView: PDFView?
        var hasAppliedInitialPage = false
        private var initialAttempts = 0
        private var pageChangeObserver: NSObjectProtocol?

        init(_ parent: PDFKitView) {
            self.parent = parent
        }

        /// PDFView 在加入视图层级并完成布局前可能把当前页重置为第 1 页，
        /// 因此定位后要校验一次，必要时重试，确认成功后才接收用户翻页通知。
        func applyInitialPage(in pdfView: PDFView, targetPage: Int, document: PDFDocument) {
            guard !hasAppliedInitialPage, document.pageCount > 0 else { return }
            let targetIndex = max(0, min(targetPage - 1, document.pageCount - 1))

            DispatchQueue.main.asyncAfter(deadline: .now() + (initialAttempts == 0 ? 0.05 : 0.15)) { [weak self, weak pdfView] in
                guard let self, let pdfView, let currentDocument = pdfView.document else { return }
                if let page = currentDocument.page(at: targetIndex) {
                    pdfView.go(to: page)
                }

                DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self, weak pdfView] in
                    guard let self, let pdfView, let settledDocument = pdfView.document else { return }
                    let settledIndex = pdfView.currentPage.map { settledDocument.index(for: $0) } ?? -1
                    if settledIndex == targetIndex || self.initialAttempts >= 3 {
                        self.hasAppliedInitialPage = true
                    } else {
                        self.initialAttempts += 1
                        self.applyInitialPage(
                            in: pdfView,
                            targetPage: targetPage,
                            document: settledDocument
                        )
                    }
                }
            }
        }

        func startObservingPageChanges() {
            pageChangeObserver = NotificationCenter.default.addObserver(
                forName: .PDFViewPageChanged,
                object: pdfView,
                queue: .main
            ) { [weak self] _ in
                guard let self,
                      self.hasAppliedInitialPage,
                      let pdfView = self.pdfView,
                      let document = pdfView.document,
                      let currentPage = pdfView.currentPage else { return }
                let pageNumber = document.index(for: currentPage) + 1
                if self.parent.currentPageNumber != pageNumber {
                    self.parent.currentPageNumber = pageNumber
                }
            }
        }

        deinit {
            if let pageChangeObserver {
                NotificationCenter.default.removeObserver(pageChangeObserver)
            }
        }
    }
}
