import SwiftUI
import PDFKit

struct RedactInteractivePDFView: UIViewRepresentable {
    let document: PDFDocument
    @Binding var regions: [(pageIndex: Int, rect: CGRect)]
    @Binding var currentPageIndex: Int

    func makeUIView(context: Context) -> UIView {
        let container = UIView()
        let pdfView = PDFView()
        pdfView.document = document
        pdfView.displayMode = .singlePageContinuous
        pdfView.autoScales = true
        pdfView.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(pdfView)

        let gestureOverlay = UIView()
        gestureOverlay.backgroundColor = .clear
        gestureOverlay.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(gestureOverlay)

        NSLayoutConstraint.activate([
            pdfView.topAnchor.constraint(equalTo: container.topAnchor),
            pdfView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            pdfView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            pdfView.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            gestureOverlay.topAnchor.constraint(equalTo: container.topAnchor),
            gestureOverlay.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            gestureOverlay.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            gestureOverlay.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])

        let shapePreview = CAShapeLayer()
        shapePreview.strokeColor = UIColor.red.cgColor
        shapePreview.fillColor = UIColor.black.withAlphaComponent(0.4).cgColor
        shapePreview.lineWidth = 2
        shapePreview.isHidden = true
        gestureOverlay.layer.addSublayer(shapePreview)

        context.coordinator.pdfView = pdfView
        context.coordinator.shapePreview = shapePreview

        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handlePan(_:)))
        gestureOverlay.addGestureRecognizer(pan)
        
        NotificationCenter.default.addObserver(context.coordinator, selector: #selector(Coordinator.pageChanged(_:)), name: .PDFViewPageChanged, object: pdfView)

        return container
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        // Redraw regions as annotations
        guard let pdfView = context.coordinator.pdfView else { return }
        if pdfView.document !== document {
            pdfView.document = document
        }

        // Clear existing temporary annotations
        for i in 0..<document.pageCount {
            guard let page = document.page(at: i) else { continue }
            for ann in page.annotations where ann.contents == "__REDACT__" {
                page.removeAnnotation(ann)
            }
        }

        // Add new ones
        for region in regions {
            guard let page = document.page(at: region.pageIndex) else { continue }
            let rect = region.rect
            // The rect stored in regions is top-left based (as requested by user before). 
            // PDF coordinates are bottom-left.
            let pdfRect = CGRect(x: rect.minX, y: page.bounds(for: .mediaBox).height - rect.maxY, width: rect.width, height: rect.height)
            let ann = PDFAnnotation(bounds: pdfRect, forType: .square, withProperties: nil)
            ann.color = .black
            ann.interiorColor = .black
            ann.contents = "__REDACT__"
            page.addAnnotation(ann)
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(regions: $regions, currentPageIndex: $currentPageIndex)
    }

    final class Coordinator: NSObject {
        @Binding var regions: [(pageIndex: Int, rect: CGRect)]
        @Binding var currentPageIndex: Int
        weak var pdfView: PDFView?
        weak var shapePreview: CAShapeLayer?
        private var dragStart: CGPoint = .zero

        init(regions: Binding<[(pageIndex: Int, rect: CGRect)]>, currentPageIndex: Binding<Int>) {
            _regions = regions
            _currentPageIndex = currentPageIndex
        }
        
        @objc func pageChanged(_ notification: Notification) {
            guard let pdfView, let page = pdfView.currentPage, let index = pdfView.document?.index(for: page) else { return }
            currentPageIndex = index
        }

        @objc func handlePan(_ gesture: UIPanGestureRecognizer) {
            guard let pdfView, let preview = shapePreview else { return }
            let location = gesture.location(in: pdfView)

            switch gesture.state {
            case .began:
                dragStart = location
                preview.isHidden = false
            case .changed:
                let rect = CGRect(x: min(dragStart.x, location.x), y: min(dragStart.y, location.y), width: abs(location.x - dragStart.x), height: abs(location.y - dragStart.y))
                preview.path = UIBezierPath(rect: rect).cgPath
            case .ended:
                preview.isHidden = true
                guard let page = pdfView.currentPage, let pageIndex = pdfView.document?.index(for: page) else { return }
                let startPoint = pdfView.convert(dragStart, to: page)
                let endPoint = pdfView.convert(location, to: page)
                
                // Convert to Top-Left based coordinates as expected by the redaction backend
                let minX = min(startPoint.x, endPoint.x)
                let maxX = max(startPoint.x, endPoint.x)
                let minY = min(startPoint.y, endPoint.y) // PDF coords (bottom-left)
                let maxY = max(startPoint.y, endPoint.y) // PDF coords
                
                let pageHeight = page.bounds(for: .mediaBox).height
                let tlMinY = pageHeight - maxY
                
                let rect = CGRect(x: minX, y: tlMinY, width: maxX - minX, height: maxY - minY)
                if rect.width > 5 && rect.height > 5 {
                    regions.append((pageIndex: pageIndex, rect: rect))
                }
            default:
                preview.isHidden = true
            }
        }
    }
}
