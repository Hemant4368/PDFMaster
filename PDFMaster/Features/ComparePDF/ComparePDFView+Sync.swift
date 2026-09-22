import SwiftUI
import PDFKit

class SyncScrollCoordinator: NSObject, ObservableObject, UIScrollViewDelegate {
    var leftScrollView: UIScrollView?
    var rightScrollView: UIScrollView?
    var isSyncing = true
    private var isProgrammaticScroll = false

    func register(pdfView: PDFView, side: String) {
        // PDFView contains a UIScrollView internally
        guard let scrollView = pdfView.subviews.compactMap({ $0 as? UIScrollView }).first else { return }
        if side == "Left" {
            leftScrollView = scrollView
        } else {
            rightScrollView = scrollView
        }
        scrollView.delegate = self
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        guard isSyncing, !isProgrammaticScroll else { return }
        
        let otherScrollView = (scrollView === leftScrollView) ? rightScrollView : leftScrollView
        guard let other = otherScrollView else { return }

        isProgrammaticScroll = true
        let relativeY = scrollView.contentOffset.y / max(1, scrollView.contentSize.height - scrollView.bounds.height)
        let newY = relativeY * max(1, other.contentSize.height - other.bounds.height)
        
        other.contentOffset = CGPoint(x: other.contentOffset.x, y: newY)
        isProgrammaticScroll = false
    }
}

struct SyncablePDFKitView: UIViewRepresentable {
    let url: URL
    let side: String
    @ObservedObject var coordinator: SyncScrollCoordinator

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.autoScales = true
        view.backgroundColor = .systemBackground
        view.document = PDFDocument(url: url)
        coordinator.register(pdfView: view, side: side)
        return view
    }

    func updateUIView(_ uiView: PDFView, context: Context) {
        if uiView.document?.documentURL != url {
            uiView.document = PDFDocument(url: url)
        }
    }
}
