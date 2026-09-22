import CoreGraphics
import Foundation
import SwiftUI
import UIKit

struct WatermarkOptions: Equatable {
    var text: String = "SAMPLE"
    var opacity: CGFloat = 0.22
    var rotation: CGFloat = -35
    var fontSize: CGFloat = 54
    var fontName: String = "Helvetica-Bold"
    var color: Color = AppTheme.primary
    var position: WatermarkPosition = .center
}

enum WatermarkPosition: String, CaseIterable, Identifiable {
    case topLeft     = "Top Left"
    case topRight    = "Top Right"
    case center      = "Center"
    case bottomLeft  = "Bottom Left"
    case bottomRight = "Bottom Right"
    var id: String { rawValue }
}

enum PDFExportFormat: String, CaseIterable, Identifiable {
    case jpg = "JPG"
    case png = "PNG"
    var id: String { rawValue }
}

enum PDFQuality: String, CaseIterable, Identifiable {
    case low      = "Low"
    case balanced = "Balanced"
    case high     = "High"
    var id: String { rawValue }

    var imageCompression: CGFloat {
        switch self {
        case .low:      0.45
        case .balanced: 0.72
        case .high:     0.95
        }
    }

    var renderScale: CGFloat {
        switch self {
        case .low:      0.6
        case .balanced: 1.0
        case .high:     1.5
        }
    }
}

enum PDFPageOrientation: String, CaseIterable, Identifiable {
    case portrait = "Portrait", landscape = "Landscape"
    var id: String { rawValue }
}

enum PDFPageSize: String, CaseIterable, Identifiable {
    case a4 = "A4 (297×210 mm)", fit = "Fit", usLetter = "US Letter (215×279 mm)"
    var id: String { rawValue }

    func rect(orientation: PDFPageOrientation, imageSize: CGSize = .zero) -> CGRect {
        let base: CGSize
        switch self {
        case .a4:       base = CGSize(width: 595.28, height: 841.89)
        case .usLetter: base = CGSize(width: 612, height: 792)
        case .fit:
            let maxW: CGFloat = 595.28
            let scale = imageSize.width > 0 ? min(1, maxW / imageSize.width) : 1
            return CGRect(origin: .zero, size: CGSize(width: imageSize.width * scale, height: imageSize.height * scale))
        }
        switch orientation {
        case .portrait:
            let s = base.width <= base.height ? base : CGSize(width: base.height, height: base.width)
            return CGRect(origin: .zero, size: s)
        case .landscape:
            let s = base.width >= base.height ? base : CGSize(width: base.height, height: base.width)
            return CGRect(origin: .zero, size: s)
        }
    }
}

enum PDFMarginSize: String, CaseIterable, Identifiable {
    case none = "No margin", small = "Small", big = "Big"
    var id: String { rawValue }
    var points: CGFloat { switch self { case .none: 0; case .small: 18; case .big: 36 } }
}

enum HTMLScreenSize: String, CaseIterable, Identifiable {
    case yourScreen  = "Your screen"
    case desktopHD   = "Desktop HD (1920px)"
    case desktop     = "Desktop (1440px)"
    case tablet      = "Tablet (768px)"
    case mobile      = "Mobile (320px)"
    var id: String { rawValue }
    var width: CGFloat {
        switch self {
        case .yourScreen: return UIScreen.main.bounds.width
        case .desktopHD:  return 1920
        case .desktop:    return 1440
        case .tablet:     return 768
        case .mobile:     return 320
        }
    }
}

enum HTMLPageSize: String, CaseIterable, Identifiable {
    case a3       = "A3 (297×420 mm)"
    case a4       = "A4 (297×210 mm)"
    case a5       = "A5 (148×210 mm)"
    case usLetter = "US Letter (216×279 mm)"
    var id: String { rawValue }

    func paperRect(orientation: PDFPageOrientation) -> CGRect {
        let base: CGSize
        switch self {
        case .a3:       base = CGSize(width: 841.89, height: 1190.55)
        case .a4:       base = CGSize(width: 595.28, height: 841.89)
        case .a5:       base = CGSize(width: 419.53, height: 595.28)
        case .usLetter: base = CGSize(width: 612, height: 792)
        }
        switch orientation {
        case .portrait:
            let s = base.width <= base.height ? base : CGSize(width: base.height, height: base.width)
            return CGRect(origin: .zero, size: s)
        case .landscape:
            let s = base.width >= base.height ? base : CGSize(width: base.height, height: base.width)
            return CGRect(origin: .zero, size: s)
        }
    }
}

enum PageNumberPosition: String, CaseIterable, Identifiable {
    case bottomCenter = "Bottom Center"
    case bottomLeft   = "Bottom Left"
    case bottomRight  = "Bottom Right"
    case topCenter    = "Top Center"
    case topLeft      = "Top Left"
    case topRight     = "Top Right"
    var id: String { rawValue }
}

// MARK: - Compare PDF
struct CompareOptions: Equatable {
    var syncScroll: Bool = true
    var continuousScroll: Bool = false
    var showPageNumbers: Bool = true
}

// MARK: - Office → PDF (Word, PPT, Excel)
struct OfficeConversionOptions: Equatable {
    var outputName: String = ""
    var orientation: PDFPageOrientation = .portrait
    var quality: PDFQuality = .balanced
    var margin: PDFMarginSize = .small
}

// MARK: - PDF → Word
struct PDFToWordOptions: Equatable {
    var ocrLanguages: [String] = ["en-US"]
    var outputFormat: WordOutputFormat = .rtf
    var pageRange: PageRange = .all
}

enum WordOutputFormat: String, CaseIterable, Identifiable {
    case rtf = "RTF (Word-compatible)"
    case txt = "Plain Text"
    var id: String { rawValue }
}

// MARK: - PDF → Excel
struct PDFToExcelOptions: Equatable {
    var ocrLanguages: [String] = ["en-US"]
    var delimiter: CSVDelimiter = .comma
    var pageRange: PageRange = .all
}

enum CSVDelimiter: String, CaseIterable, Identifiable {
    case comma     = "Comma (,)"
    case tab       = "Tab"
    case semicolon = "Semicolon (;)"
    var id: String { rawValue }
}

// MARK: - PDF → PowerPoint
struct PDFToPPTOptions: Equatable {
    var imageFormat: PDFExportFormat = .jpg
    var quality: PDFQuality = .balanced
    var pageRange: PageRange = .all
}

// MARK: - Shared
enum PageRange: String, CaseIterable, Identifiable {
    case all    = "All Pages"
    case custom = "Custom Range"
    var id: String { rawValue }
}

// MARK: - Scan
enum ScanColorMode: String, CaseIterable, Identifiable {
    case color = "Color", grayscale = "Grayscale", blackAndWhite = "Black & White"
    var id: String { rawValue }
}

// MARK: - PDF/A
enum PDFAConformance: String, CaseIterable, Identifiable {
    case pdfA1b = "PDF/A-1b", pdfA2b = "PDF/A-2b"
    var id: String { rawValue }
}

// MARK: - Page Number Format
enum PageNumberFormat: String, CaseIterable, Identifiable {
    case arabic = "1, 2, 3", romanLower = "i, ii, iii", romanUpper = "I, II, III"
    var id: String { rawValue }
}

// MARK: - Text Font
enum TxtFontFamily: String, CaseIterable, Identifiable {
    case systemDefault = "System", courier = "Courier", georgia = "Georgia", helvetica = "Helvetica"
    var id: String { rawValue }
}

// MARK: - Signature
enum SignatureInkColor: String, CaseIterable, Identifiable {
    case black = "Black", blue = "Blue", red = "Red"
    var id: String { rawValue }
    var uiColor: UIColor {
        switch self { case .black: .black; case .blue: .systemBlue; case .red: .systemRed }
    }
}

// MARK: - Redaction
enum RedactionFillColor: String, CaseIterable, Identifiable {
    case black = "Black", white = "White", gray = "Gray"
    var id: String { rawValue }
    var uiColor: UIColor {
        switch self { case .black: .black; case .white: .white; case .gray: .gray }
    }
}
