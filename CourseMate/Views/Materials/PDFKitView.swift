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
            DispatchQueue.main.async {
                let index = max(0, min(targetPage - 1, max(document.pageCount - 1, 0)))
                if let page = document.page(at: index) {
                    pdfView.go(to: page)
                }
                context.coordinator.hasAppliedInitialPage = true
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
        private var pageChangeObserver: NSObjectProtocol?

        init(_ parent: PDFKitView) {
            self.parent = parent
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
