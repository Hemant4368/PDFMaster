import Flutter
import Foundation
import PDFKit
import Vision
import CoreImage
import UIKit
import CoreText
import AppTrackingTransparency

struct NativeError: LocalizedError {
  let message: String
  init(_ message: String) { self.message = message }
  var errorDescription: String? { message }
}

final class PdflyNative {
  private static var channel: FlutterMethodChannel?

  static func register(with messenger: FlutterBinaryMessenger) {
    let ch = FlutterMethodChannel(name: "com.pdfly/native", binaryMessenger: messenger)
    let instance = PdflyNative()
    ch.setMethodCallHandler { call, result in
      let args = call.arguments as? [String: Any] ?? [:]
      DispatchQueue.global(qos: .userInitiated).async {
        do {
          let value = try instance.handle(call.method, args)
          DispatchQueue.main.async { result(value) }
        } catch {
          DispatchQueue.main.async {
            result(FlutterError(code: "native_error", message: error.localizedDescription, details: nil))
          }
        }
      }
    }
    channel = ch
  }

  // MARK: - Dispatch

  private func handle(_ method: String, _ args: [String: Any]) throws -> Any {
    switch method {
    case "pdfInfo": return try pdfInfo(args)
    case "extractText": return try extractText(args)
    case "renderPages": return try renderPages(args)
    case "merge": return try merge(args)
    case "extractPages": return try extractPages(args)
    case "splitMany": return try splitMany(args)
    case "organize": return try organize(args)
    case "rotate": return try rotate(args)
    case "compress": return try compress(args)
    case "addPageNumbers": return try addPageNumbers(args)
    case "addWatermark": return try addWatermark(args)
    case "protect": return try protect(args)
    case "unlock": return try unlock(args)
    case "crop": return try crop(args)
    case "repair": return try repair(args)
    case "stampSignature": return try stampSignature(args)
    case "applyOverlays": return try applyOverlays(args)
    case "ocrPdf": return try ocrPdf(args)
    case "enhanceScan": return try enhanceScan(args)
    case "requestTrackingAuthorization": return requestTrackingAuthorization()
    default: throw NativeError("Unknown native method: \(method)")
    }
  }

  private func requestTrackingAuthorization() -> [String: Any] {
    if #available(iOS 14, *) {
      if ATTrackingManager.trackingAuthorizationStatus == .notDetermined {
        let sem = DispatchSemaphore(value: 0)
        var status: ATTrackingManager.AuthorizationStatus = .notDetermined
        DispatchQueue.main.async {
          ATTrackingManager.requestTrackingAuthorization { result in
            status = result
            sem.signal()
          }
        }
        _ = sem.wait(timeout: .now() + 60)
        return ["status": status.rawValue]
      }
      return ["status": ATTrackingManager.trackingAuthorizationStatus.rawValue]
    }
    return ["status": 3]
  }

  // MARK: - Helpers

  private func url(_ path: String) -> URL { URL(fileURLWithPath: path) }

  private func ensureParent(_ path: String) throws {
    try FileManager.default.createDirectory(at: url(path).deletingLastPathComponent(), withIntermediateDirectories: true)
  }

  private func fileSize(_ path: String) -> Int {
    (try? FileManager.default.attributesOfItem(atPath: path)[.size] as? Int) ?? 0
  }

  private func loadDocument(_ path: String, password: String? = nil) throws -> PDFDocument {
    guard let doc = PDFDocument(url: url(path)) else {
      throw NativeError("Unable to open PDF file.")
    }
    if doc.isLocked {
      let pw = password ?? ""
      if !doc.unlock(withPassword: pw) || doc.isLocked {
        throw NativeError("This PDF is password protected. Enter the correct password to continue.")
      }
    }
    return doc
  }

  private func saveDocument(_ doc: PDFDocument, to path: String) throws -> [String: Any] {
    try ensureParent(path)
    guard doc.write(to: url(path)) else { throw NativeError("Unable to write PDF file.") }
    return ["path": path, "pages": doc.pageCount, "size": fileSize(path)]
  }

  private func str(_ args: [String: Any], _ key: String, _ fallback: String = "") -> String {
    if let v = args[key] as? String { return v }
    return fallback
  }

  private func dbl(_ args: [String: Any], _ key: String, _ fallback: Double) -> Double {
    if let v = args[key] as? Double { return v }
    if let v = args[key] as? Int { return Double(v) }
    if let v = args[key] as? NSNumber { return v.doubleValue }
    return fallback
  }

  private func bool(_ args: [String: Any], _ key: String, _ fallback: Bool = false) -> Bool {
    if let v = args[key] as? Bool { return v }
    if let v = args[key] as? NSNumber { return v.boolValue }
    return fallback
  }

  private func int(_ args: [String: Any], _ key: String, _ fallback: Int = 0) -> Int {
    if let v = args[key] as? Int { return v }
    if let v = args[key] as? NSNumber { return v.intValue }
    if let v = args[key] as? Double { return Int(v) }
    return fallback
  }

  private func color(_ hex: String, alpha: CGFloat = 1) -> UIColor {
    var s = hex.trimmingCharacters(in: .whitespacesAndNewlines)
    if s.hasPrefix("#") { s.removeFirst() }
    if s.count == 3 { s = s.map { "\($0)\($0)" }.joined() }
    var value: UInt64 = 0
    Scanner(string: s).scanHexInt64(&value)
    let r = CGFloat((value & 0xFF0000) >> 16) / 255.0
    let g = CGFloat((value & 0x00FF00) >> 8) / 255.0
    let b = CGFloat(value & 0x0000FF) / 255.0
    return UIColor(red: r, green: g, blue: b, alpha: alpha)
  }

  private func font(size: CGFloat, bold: Bool, italic: Bool) -> UIFont {
    let base = UIFont.systemFont(ofSize: size, weight: bold ? .bold : .regular)
    if !italic { return base }
    let desc = base.fontDescriptor.withSymbolicTraits(.traitItalic) ?? base.fontDescriptor
    return UIFont(descriptor: desc, size: size)
  }

  private struct RasterPage {
    let image: UIImage
    let pixelSize: CGSize
    let pointSize: CGSize
  }

  /// Renders a PDF page (including its rotation) into a bitmap at the requested DPI.
  private func rasterize(_ page: PDFPage, dpi: CGFloat) -> RasterPage? {
    let box = page.bounds(for: .mediaBox)
    let rot = ((page.rotation % 360) + 360) % 360
    let swapped = rot == 90 || rot == 270
    let pointSize = swapped ? CGSize(width: box.height, height: box.width) : box.size
    let scale = dpi / 72.0
    let pxW = max(1, Int((pointSize.width * scale).rounded()))
    let pxH = max(1, Int((pointSize.height * scale).rounded()))
    guard let ctx = CGContext(
      data: nil, width: pxW, height: pxH, bitsPerComponent: 8, bytesPerRow: 0,
      space: CGColorSpaceCreateDeviceRGB(),
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return nil }
    ctx.setFillColor(UIColor.white.cgColor)
    ctx.fill(CGRect(x: 0, y: 0, width: pxW, height: pxH))
    if let pageRef = page.pageRef {
      let w = box.width
      let h = box.height
      ctx.saveGState()
      // CGPDFPage drawing happens in the page's unrotated media box coordinates.
      // Apply the page rotation so the bitmap matches the displayed orientation.
      switch rot {
      case 90:
        ctx.translateBy(x: 0, y: w * scale)
        ctx.rotate(by: -.pi / 2)
      case 180:
        ctx.translateBy(x: w * scale, y: h * scale)
        ctx.rotate(by: .pi)
      case 270:
        ctx.translateBy(x: h * scale, y: 0)
        ctx.rotate(by: .pi / 2)
      default:
        break
      }
      ctx.scaleBy(x: scale, y: scale)
      if box.minX != 0 || box.minY != 0 {
        ctx.translateBy(x: -box.minX, y: -box.minY)
      }
      ctx.drawPDFPage(pageRef)
      ctx.restoreGState()
    }
    guard let cg = ctx.makeImage() else { return nil }
    return RasterPage(image: UIImage(cgImage: cg), pixelSize: CGSize(width: pxW, height: pxH), pointSize: pointSize)
  }

  private func imageData(_ image: UIImage, format: String, quality: CGFloat) -> Data? {
    if format == "png" { return image.pngData() }
    return image.jpegData(compressionQuality: quality)
  }

  // MARK: - Info & text

  private func pdfInfo(_ args: [String: Any]) throws -> Any {
    let path = str(args, "path")
    guard let doc = PDFDocument(url: url(path)) else { throw NativeError("Unable to open PDF file.") }
    let encrypted = doc.isEncrypted
    let locked = doc.isLocked
    let password = str(args, "password")
    if locked && !password.isEmpty { _ = doc.unlock(withPassword: password) }
    var pages: [[String: Any]] = []
    if !doc.isLocked {
      for i in 0..<doc.pageCount {
        guard let page = doc.page(at: i) else { continue }
        let b = page.bounds(for: .mediaBox)
        let rot = ((page.rotation % 360) + 360) % 360
        let swapped = rot == 90 || rot == 270
        let display = swapped ? CGSize(width: b.height, height: b.width) : b.size
        pages.append(["width": display.width, "height": display.height, "rotation": page.rotation])
      }
    }
    return [
      "pages": doc.pageCount,
      "encrypted": encrypted,
      "locked": doc.isLocked,
      "title": doc.documentAttributes?[PDFDocumentAttribute.titleAttribute] as? String ?? "",
      "author": doc.documentAttributes?[PDFDocumentAttribute.authorAttribute] as? String ?? "",
      "pageSizes": pages,
    ]
  }

  private func extractText(_ args: [String: Any]) throws -> Any {
    let doc = try loadDocument(str(args, "path"), password: str(args, "password"))
    var chunks: [String] = []
    for i in 0..<doc.pageCount {
      let text = doc.page(at: i)?.string ?? ""
      chunks.append(text)
    }
    return ["text": chunks.joined(separator: "\n\n"), "pages": doc.pageCount, "pageTexts": chunks]
  }

  // MARK: - Rendering

  private func renderPages(_ args: [String: Any]) throws -> Any {
    let doc = try loadDocument(str(args, "path"), password: str(args, "password"))
    let outputDir = str(args, "outputDir")
    let format = str(args, "format", "jpg")
    let ext = format == "png" ? "png" : "jpg"
    let dpi = dbl(args, "dpi", 150)
    let quality = CGFloat(dbl(args, "quality", 0.85))
    let baseName = str(args, "baseName", "page")
    var indices: [Int] = []
    if let raw = args["pages"] as? [Any] {
      indices = raw.compactMap { ($0 as? NSNumber)?.intValue }
    } else {
      indices = Array(1...max(1, doc.pageCount))
    }
    try FileManager.default.createDirectory(at: url(outputDir), withIntermediateDirectories: true)
    var files: [String] = []
    for (offset, pageNumber) in indices.enumerated() {
      guard let page = doc.page(at: pageNumber - 1), let raster = rasterize(page, dpi: CGFloat(dpi)) else { continue }
      guard let data = imageData(raster.image, format: format, quality: quality) else { continue }
      let name = "\(baseName)_\(String(format: "%02d", offset + 1)).\(ext)"
      let out = url(outputDir).appendingPathComponent(name).path
      try data.write(to: url(out))
      files.append(out)
    }
    return ["files": files, "count": files.count]
  }

  // MARK: - Merge / split / organize / rotate

  private func merge(_ args: [String: Any]) throws -> Any {
    let paths = (args["paths"] as? [String]) ?? []
    let outputPath = str(args, "outputPath")
    guard !paths.isEmpty else { throw NativeError("Select at least one PDF file.") }
    let out = PDFDocument()
    var expectedPages = 0
    for path in paths {
      let doc = try loadDocument(path)
      for i in 0..<doc.pageCount {
        if let page = doc.page(at: i) {
          out.insert(page, at: out.pageCount)
          expectedPages += 1
        }
      }
    }
    guard out.pageCount == expectedPages else { throw NativeError("Unable to merge the selected PDF files.") }
    return try saveDocument(out, to: outputPath)
  }

  private func extractPages(_ args: [String: Any]) throws -> Any {
    let doc = try loadDocument(str(args, "path"), password: str(args, "password"))
    let outputPath = str(args, "outputPath")
    let raw = (args["pages"] as? [Any]) ?? []
    let pages = raw.compactMap { ($0 as? NSNumber)?.intValue }.filter { $0 >= 1 && $0 <= doc.pageCount }
    guard !pages.isEmpty else { throw NativeError("No valid pages were selected.") }
    let out = PDFDocument()
    for p in pages {
      if let page = doc.page(at: p - 1) { out.insert(page, at: out.pageCount) }
    }
    return try saveDocument(out, to: outputPath)
  }

  private func splitMany(_ args: [String: Any]) throws -> Any {
    let doc = try loadDocument(str(args, "path"), password: str(args, "password"))
    let outputDir = str(args, "outputDir")
    let baseName = str(args, "baseName", "split")
    let groups = (args["groups"] as? [[Any]]) ?? []
    try FileManager.default.createDirectory(at: url(outputDir), withIntermediateDirectories: true)
    var files: [String] = []
    for (idx, group) in groups.enumerated() {
      let pages = group.compactMap { ($0 as? NSNumber)?.intValue }.filter { $0 >= 1 && $0 <= doc.pageCount }
      if pages.isEmpty { continue }
      let out = PDFDocument()
      for p in pages {
        if let page = doc.page(at: p - 1) { out.insert(page, at: out.pageCount) }
      }
      let path = url(outputDir).appendingPathComponent("\(baseName)_\(String(format: "%02d", idx + 1)).pdf").path
      guard out.write(to: url(path)) else { throw NativeError("Unable to write split output.") }
      files.append(path)
    }
    return ["files": files, "count": files.count]
  }

  private func organize(_ args: [String: Any]) throws -> Any {
    let doc = try loadDocument(str(args, "path"), password: str(args, "password"))
    let order = ((args["order"] as? [Any]) ?? []).compactMap { ($0 as? NSNumber)?.intValue }
    let rotations = ((args["rotations"] as? [Any]) ?? []).compactMap { ($0 as? NSNumber)?.intValue }
    guard !order.isEmpty else { throw NativeError("No pages were selected.") }
    let out = PDFDocument()
    for (index, pageNumber) in order.enumerated() {
      guard pageNumber >= 1, pageNumber <= doc.pageCount, let page = doc.page(at: pageNumber - 1) else { continue }
      if index < rotations.count, rotations[index] != 0 {
        page.rotation = ((page.rotation + rotations[index]) % 360 + 360) % 360
      }
      out.insert(page, at: out.pageCount)
    }
    return try saveDocument(out, to: str(args, "outputPath"))
  }

  private func rotate(_ args: [String: Any]) throws -> Any {
    let doc = try loadDocument(str(args, "path"), password: str(args, "password"))
    let rotations = ((args["rotations"] as? [Any]) ?? []).compactMap { ($0 as? NSNumber)?.intValue }
    let all = int(args, "allRotation", 0)
    for i in 0..<doc.pageCount {
      guard let page = doc.page(at: i) else { continue }
      let delta = rotations.count == doc.pageCount ? rotations[i] : all
      if delta != 0 {
        page.rotation = ((page.rotation + delta) % 360 + 360) % 360
      }
    }
    return try saveDocument(doc, to: str(args, "outputPath"))
  }

  // MARK: - Compression (JPEG pages embedded directly via PDF DCTDecode)

  private func compress(_ args: [String: Any]) throws -> Any {
    let inputPath = str(args, "path")
    let outputPath = str(args, "outputPath")
    let level = str(args, "level", "recommended")
    let doc = try loadDocument(inputPath)
    let (dpi, quality): (CGFloat, CGFloat)
    switch level {
    case "extreme": (dpi, quality) = (72, 0.42)
    case "low": (dpi, quality) = (150, 0.82)
    default: (dpi, quality) = (110, 0.64)
    }
    var pages: [(jpeg: Data, pixel: CGSize, point: CGSize)] = []
    for i in 0..<doc.pageCount {
      guard let page = doc.page(at: i), let raster = rasterize(page, dpi: dpi) else { continue }
      guard let jpeg = raster.image.jpegData(compressionQuality: quality) else { continue }
      pages.append((jpeg, raster.pixelSize, raster.pointSize))
    }
    guard !pages.isEmpty else { throw NativeError("Unable to read PDF pages for compression.") }
    let data = buildImagePDF(pages: pages)
    try ensureParent(outputPath)
    try data.write(to: url(outputPath))
    return [
      "path": outputPath,
      "pages": pages.count,
      "originalBytes": fileSize(inputPath),
      "outputBytes": data.count,
      "size": data.count,
    ]
  }

  private func buildImagePDF(pages: [(jpeg: Data, pixel: CGSize, point: CGSize)]) -> Data {
    var out = Data()
    var offsets: [Int] = []
    let count = pages.count
    // Object 1 = Catalog, Object 2 = Pages, then 3 objects per page.
    func append(_ s: String) { out.append(s.data(using: .ascii) ?? Data()) }
    func beginObj(_ id: Int) { offsets.append(out.count); append("\(id) 0 obj\n") }
    append("%PDF-1.4\n")
    out.append(Data([0x25, 0xE2, 0xE3, 0xCF, 0xD3, 0x0A]))
    // Reserve offsets in object order 1...total
    let totalObjects = 2 + count * 3
    offsets = Array(repeating: 0, count: totalObjects + 1)
    offsets[1] = out.count
    append("1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n")
    offsets[2] = out.count
    let kids = (0..<count).map { "\(3 + $0 * 3) 0 R" }.joined(separator: " ")
    append("2 0 obj\n<< /Type /Pages /Kids [\(kids)] /Count \(count) >>\nendobj\n")
    for (i, page) in pages.enumerated() {
      let pageId = 3 + i * 3
      let contentId = pageId + 1
      let imageId = pageId + 2
      let w = String(format: "%.2f", page.point.width)
      let h = String(format: "%.2f", page.point.height)
      let pw = Int(page.pixel.width)
      let ph = Int(page.pixel.height)
      offsets[pageId] = out.count
      append("\(pageId) 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 \(w) \(h)] /Resources << /XObject << /Im0 \(imageId) 0 R >> >> /Contents \(contentId) 0 R >>\nendobj\n")
      let stream = "q \(w) 0 0 \(h) 0 0 cm /Im0 Do Q\n"
      offsets[contentId] = out.count
      append("\(contentId) 0 obj\n<< /Length \(stream.utf8.count) >>\nstream\n\(stream)endstream\nendobj\n")
      offsets[imageId] = out.count
      append("\(imageId) 0 obj\n<< /Type /XObject /Subtype /Image /Width \(pw) /Height \(ph) /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode /Length \(page.jpeg.count) >>\nstream\n")
      out.append(page.jpeg)
      append("\nendstream\nendobj\n")
    }
    let xrefOffset = out.count
    append("xref\n0 \(totalObjects + 1)\n")
    append("0000000000 65535 f \n")
    for id in 1...totalObjects {
      append(String(format: "%010d 00000 n \n", offsets[id]))
    }
    append("trailer\n<< /Size \(totalObjects + 1) /Root 1 0 R >>\nstartxref\n\(xrefOffset)\n%%EOF\n")
    return out
  }

  // MARK: - Vector-preserving page overlay pipeline

  /// Rebuilds the PDF with CoreGraphics while invoking `overlay` for each page.
  /// The overlay context is in PDF page coordinates (origin bottom-left, y up).
  private func rebuildPDF(
    path: String,
    outputPath: String,
    password: String? = nil,
    onlyPages: Set<Int>? = nil,
    overlay: (CGContext, CGRect, Int) throws -> Void
  ) throws {
    guard let cgDoc = CGPDFDocument(url(path) as CFURL) else { throw NativeError("Unable to open PDF file.") }
    if cgDoc.isEncrypted {
      _ = cgDoc.unlockWithPassword(password ?? "")
    }
    if cgDoc.isEncrypted && !cgDoc.isUnlocked {
      throw NativeError("This PDF is password protected. Enter the correct password to continue.")
    }
    let pageCount = cgDoc.numberOfPages
    guard pageCount > 0 else { throw NativeError("PDF has no pages.") }
    let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 612, height: 792))
    let data = renderer.pdfData { ctx in
      for index in 1...pageCount {
        guard let page = cgDoc.page(at: index) else { continue }
        let box = page.getBoxRect(.cropBox)
        let rot = page.rotationAngle
        let swapped = ((rot % 360) + 360) % 360 == 90 || ((rot % 360) + 360) % 360 == 270
        let size = swapped ? CGSize(width: box.height, height: box.width) : box.size
        let pageRect = CGRect(origin: .zero, size: size)
        ctx.beginPage(withBounds: pageRect, pageInfo: [:])
        let cg = ctx.cgContext
        // Draw the original page vector content.
        cg.saveGState()
        cg.translateBy(x: 0, y: pageRect.height)
        cg.scaleBy(x: 1, y: -1)
        let transform = page.getDrawingTransform(.cropBox, rect: pageRect, rotate: 0, preserveAspectRatio: true)
        cg.concatenate(transform)
        cg.drawPDFPage(page)
        cg.restoreGState()
        // Draw overlays in PDF-style y-up coordinates.
        if onlyPages == nil || onlyPages!.contains(index) {
          cg.saveGState()
          cg.translateBy(x: 0, y: pageRect.height)
          cg.scaleBy(x: 1, y: -1)
          try? overlay(cg, pageRect, index)
          cg.restoreGState()
        }
      }
    }
    try ensureParent(outputPath)
    try data.write(to: url(outputPath))
  }

  private func drawLine(_ ctx: CGContext, _ text: String, font: UIFont, color: UIColor, x: CGFloat, baseline: CGFloat, anchor: String = "left") {
    let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color.cgColor]
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attrs))
    let width = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
    var drawX = x
    if anchor == "center" { drawX -= width / 2 }
    if anchor == "right" { drawX -= width }
    ctx.saveGState()
    ctx.textMatrix = .identity
    ctx.textPosition = CGPoint(x: drawX, y: baseline)
    CTLineDraw(line, ctx)
    ctx.restoreGState()
  }

  private func anchorPoint(
    _ ctx: CGContext, _ rect: CGRect, _ text: String, font: UIFont,
    vPosition: String, hPosition: String, vOffset: CGFloat, hOffset: CGFloat
  ) -> (x: CGFloat, baseline: CGFloat, anchor: String) {
    let margin: CGFloat = 28
    let lineHeight = font.lineHeight
    var baseline: CGFloat = margin + font.descender + 2
    switch vPosition {
    case "top": baseline = rect.height - margin - font.ascender
    case "middle": baseline = rect.height / 2 - lineHeight / 4
    default: baseline = margin + font.descender + 4
    }
    baseline += vOffset
    var x: CGFloat = margin
    var anchor = "left"
    switch hPosition {
    case "center": x = rect.width / 2; anchor = "center"
    case "right": x = rect.width - margin; anchor = "right"
    default: x = margin; anchor = "left"
    }
    x += hOffset
    return (x, baseline, anchor)
  }

  private func addPageNumbers(_ args: [String: Any]) throws -> Any {
    let format = str(args, "format", "{n}")
    let fontSize = CGFloat(dbl(args, "fontSize", 14))
    let bold = bool(args, "bold")
    let italic = bool(args, "italic")
    let textColor = color(str(args, "color", "#000000"))
    let vPosition = str(args, "vPosition", "bottom")
    let hPosition = str(args, "hPosition", "center")
    let vOffset = CGFloat(dbl(args, "vOffset", 0))
    let hOffset = CGFloat(dbl(args, "hOffset", 0))
    let startNumber = int(args, "startNumber", 1)
    let f = font(size: fontSize, bold: bold, italic: italic)
    let outputPath = str(args, "outputPath")
    let total = try loadDocument(str(args, "path"), password: str(args, "password")).pageCount
    try rebuildPDF(path: str(args, "path"), outputPath: outputPath, password: str(args, "password")) { ctx, rect, index in
      let n = index + startNumber - 1
      let text = format.replacingOccurrences(of: "{n}", with: "\(n)").replacingOccurrences(of: "{total}", with: "\(total)")
      let p = self.anchorPoint(ctx, rect, text, font: f, vPosition: vPosition, hPosition: hPosition, vOffset: vOffset, hOffset: hOffset)
      self.drawLine(ctx, text, font: f, color: textColor, x: p.x, baseline: p.baseline, anchor: p.anchor)
    }
    return ["path": outputPath, "pages": total, "size": fileSize(outputPath)]
  }

  private func addWatermark(_ args: [String: Any]) throws -> Any {
    let text = str(args, "text")
    let imagePath = str(args, "imagePath")
    let fontSize = CGFloat(dbl(args, "fontSize", 28))
    let bold = bool(args, "bold", true)
    let italic = bool(args, "italic")
    let opacity = CGFloat(dbl(args, "opacity", 0.25))
    let angle = CGFloat(dbl(args, "rotation", -35))
    let vPosition = str(args, "vPosition", "middle")
    let hPosition = str(args, "hPosition", "center")
    let vOffset = CGFloat(dbl(args, "vOffset", 0))
    let hOffset = CGFloat(dbl(args, "hOffset", 0))
    let textColor = color(str(args, "color", "#000000"), alpha: opacity)
    let f = font(size: fontSize, bold: bold, italic: italic)
    let scale = CGFloat(dbl(args, "imageScale", 0.45))
    let watermarkImage: UIImage? = imagePath.isEmpty ? nil : UIImage(contentsOfFile: imagePath)
    if text.isEmpty && watermarkImage == nil {
      throw NativeError("Enter watermark text or choose a watermark image.")
    }
    let outputPath = str(args, "outputPath")
    try rebuildPDF(path: str(args, "path"), outputPath: outputPath, password: str(args, "password")) { ctx, rect, _ in
      if let image = watermarkImage, text.isEmpty {
        let iw = rect.width * scale
        let ih = iw * image.size.height / max(image.size.width, 1)
        var centerX = rect.width / 2
        var centerY = rect.height / 2
        if hPosition == "left" { centerX = rect.minX + 28 + iw / 2 }
        if hPosition == "right" { centerX = rect.maxX - 28 - iw / 2 }
        if vPosition == "top" { centerY = rect.maxY - 28 - ih / 2 }
        if vPosition == "bottom" { centerY = rect.minY + 28 + ih / 2 }
        centerX += hOffset
        centerY += vOffset
        ctx.saveGState()
        ctx.setAlpha(opacity)
        ctx.translateBy(x: centerX, y: centerY)
        ctx.rotate(by: angle * .pi / 180)
        ctx.translateBy(x: -iw / 2, y: ih / 2)
        ctx.scaleBy(x: 1, y: -1)
        if let cg = image.cgImage { ctx.draw(cg, in: CGRect(x: 0, y: 0, width: iw, height: ih)) }
        ctx.restoreGState()
        return
      }
      let attrs: [NSAttributedString.Key: Any] = [.font: f, .foregroundColor: textColor.cgColor]
      let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attrs))
      let width = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
      var px = rect.width / 2
      var py = rect.height / 2
      if hPosition == "left" { px = 28 + width / 2 }
      if hPosition == "right" { px = rect.width - 28 - width / 2 }
      if vPosition == "top" { py = rect.height - 48 }
      if vPosition == "bottom" { py = 48 }
      px += hOffset
      py += vOffset
      ctx.saveGState()
      ctx.translateBy(x: px, y: py)
      ctx.rotate(by: angle * .pi / 180)
      ctx.textMatrix = .identity
      ctx.textPosition = CGPoint(x: -width / 2, y: -fontSize * 0.35)
      CTLineDraw(line, ctx)
      ctx.restoreGState()
    }
    return ["path": outputPath, "size": fileSize(outputPath)]
  }

  // MARK: - Security

  private func protect(_ args: [String: Any]) throws -> Any {
    let doc = try loadDocument(str(args, "path"), password: str(args, "password"))
    let userPassword = str(args, "userPassword")
    guard !userPassword.isEmpty else { throw NativeError("Enter a password.") }
    let ownerPassword = str(args, "ownerPassword", userPassword)
    let options: [PDFDocumentWriteOption: Any] = [
      PDFDocumentWriteOption.userPasswordOption: userPassword,
      PDFDocumentWriteOption.ownerPasswordOption: ownerPassword,
    ]
    let outputPath = str(args, "outputPath")
    try ensureParent(outputPath)
    guard doc.write(to: url(outputPath), withOptions: options) else {
      throw NativeError("Unable to encrypt the PDF.")
    }
    return ["path": outputPath, "pages": doc.pageCount, "size": fileSize(outputPath)]
  }

  private func unlock(_ args: [String: Any]) throws -> Any {
    let inputPath = str(args, "path")
    let outputPath = str(args, "outputPath")
    let password = str(args, "password")
    let doc = try loadDocument(inputPath, password: password)
    let pages = doc.pageCount
    // Rebuild into a fresh PDF context so the encryption dictionary is removed.
    try rebuildPDF(path: inputPath, outputPath: outputPath, password: password) { _, _, _ in }
    return ["path": outputPath, "pages": pages, "size": fileSize(outputPath)]
  }

  // MARK: - Crop

  private func crop(_ args: [String: Any]) throws -> Any {
    let doc = try loadDocument(str(args, "path"), password: str(args, "password"))
    let outputPath = str(args, "outputPath")
    let margins = args["margins"] as? [String: Any] ?? [:]
    let left = CGFloat(dbl(margins, "left", 0))
    let right = CGFloat(dbl(margins, "right", 0))
    let top = CGFloat(dbl(margins, "top", 0))
    let bottom = CGFloat(dbl(margins, "bottom", 0))
    guard left + right < 0.9 && top + bottom < 0.9 else {
      throw NativeError("Crop margins are too large for this page.")
    }
    let onlyPages: Set<Int>? = {
      guard let raw = args["pages"] as? [Any], !raw.isEmpty else { return nil }
      return Set(raw.compactMap { ($0 as? NSNumber)?.intValue })
    }()
    for i in 0..<doc.pageCount {
      guard let page = doc.page(at: i) else { continue }
      if let only = onlyPages, !only.contains(i + 1) { continue }
      let b = page.bounds(for: .mediaBox)
      let newRect = CGRect(
        x: b.minX + b.width * left,
        y: b.minY + b.height * bottom,
        width: b.width * (1 - left - right),
        height: b.height * (1 - top - bottom)
      )
      page.setBounds(newRect, for: .cropBox)
      page.setBounds(newRect, for: .mediaBox)
    }
    return try saveDocument(doc, to: outputPath)
  }

  private func repair(_ args: [String: Any]) throws -> Any {
    let inputPath = str(args, "path")
    let outputPath = str(args, "outputPath")
    guard let doc = PDFDocument(url: url(inputPath)) else {
      // Attempt CoreGraphics recovery
      guard let cg = CGPDFDocument(url(inputPath) as CFURL), cg.numberOfPages > 0 else {
        throw NativeError("This PDF appears to be severely damaged and could not be recovered.")
      }
      let recovered = PDFDocument()
      for i in 1...cg.numberOfPages {
        if let page = PDFDocument(url: url(inputPath))?.page(at: i - 1) {
          recovered.insert(page, at: recovered.pageCount)
        }
      }
      if recovered.pageCount == 0 { throw NativeError("This PDF could not be recovered.") }
      return try saveDocument(recovered, to: outputPath)
    }
    if doc.isLocked { throw NativeError("This PDF is password protected. Unlock it first.") }
    guard doc.pageCount > 0 else { throw NativeError("This PDF contains no readable pages.") }
    let result = try saveDocument(doc, to: outputPath)
    var info = result
    info["repaired"] = true
    return info
  }

  // MARK: - Signatures & text overlays

  private func stampSignature(_ args: [String: Any]) throws -> Any {
    let outputPath = str(args, "outputPath")
    let pageNumber = int(args, "page", 1)
    let x = CGFloat(dbl(args, "x", 0.6))
    let yTop = CGFloat(dbl(args, "y", 0.75))
    let w = CGFloat(dbl(args, "width", 0.28))
    let h = CGFloat(dbl(args, "height", 0.12))
    let imagePath = str(args, "imagePath")
    guard let image = UIImage(contentsOfFile: imagePath), let cgImage = image.cgImage else {
      throw NativeError("Signature image could not be loaded.")
    }
    try rebuildPDF(path: str(args, "path"), outputPath: outputPath, password: str(args, "password"), onlyPages: [pageNumber]) { ctx, rect, _ in
      let pw = rect.width * w
      let ph = rect.height * h
      let px = rect.minX + rect.width * x
      let py = rect.maxY - rect.height * yTop - ph
      ctx.saveGState()
      ctx.translateBy(x: px, y: py + ph)
      ctx.scaleBy(x: 1, y: -1)
      ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: pw, height: ph))
      ctx.restoreGState()
    }
    return ["path": outputPath, "size": fileSize(outputPath)]
  }

  private func applyOverlays(_ args: [String: Any]) throws -> Any {
    let outputPath = str(args, "outputPath")
    let overlays = args["overlays"] as? [[String: Any]] ?? []
    try rebuildPDF(path: str(args, "path"), outputPath: outputPath, password: str(args, "password")) { ctx, rect, index in
      for item in overlays {
        let page = (item["page"] as? NSNumber)?.intValue ?? 0
        if page != 0 && page != index { continue }
        let text = (item["text"] as? String) ?? ""
        if text.isEmpty { continue }
        let fontSize = CGFloat((item["fontSize"] as? NSNumber)?.doubleValue ?? 16)
        let bold = (item["bold"] as? Bool) ?? false
        let italic = (item["italic"] as? Bool) ?? false
        let opacity = CGFloat((item["opacity"] as? NSNumber)?.doubleValue ?? 1.0)
        let textColor = self.color((item["color"] as? String) ?? "#000000", alpha: opacity)
        let f = self.font(size: fontSize, bold: bold, italic: italic)
        let x = CGFloat((item["x"] as? NSNumber)?.doubleValue ?? 0.1) * rect.width + rect.minX
        let yTop = CGFloat((item["y"] as? NSNumber)?.doubleValue ?? 0.1) * rect.height
        let width = CGFloat((item["width"] as? NSNumber)?.doubleValue ?? 0.8) * rect.width
        let lines = text.components(separatedBy: "\n")
        var baseline = rect.maxY - yTop - f.ascender
        for lineText in lines {
          self.drawWrappedLine(ctx, lineText, font: f, color: textColor, x: x, baseline: baseline, maxWidth: width)
          baseline -= f.lineHeight * 1.25
        }
      }
    }
    return ["path": outputPath, "size": fileSize(outputPath)]
  }

  private func drawWrappedLine(_ ctx: CGContext, _ text: String, font: UIFont, color: UIColor, x: CGFloat, baseline: CGFloat, maxWidth: CGFloat) {
    let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color.cgColor]
    let attributed = NSAttributedString(string: text, attributes: attrs)
    let typesetter = CTTypesetterCreateWithAttributedString(attributed)
    let length = attributed.length
    var start = 0
    var currentBaseline = baseline
    while start < length {
      let count = max(1, CTTypesetterSuggestLineBreak(typesetter, start, Double(maxWidth)))
      let line = CTTypesetterCreateLine(typesetter, CFRange(location: start, length: count))
      ctx.saveGState()
      ctx.textMatrix = .identity
      ctx.textPosition = CGPoint(x: x, y: currentBaseline)
      CTLineDraw(line, ctx)
      ctx.restoreGState()
      start += count
      currentBaseline -= font.lineHeight * 1.25
    }
  }

  // MARK: - OCR (Vision) & searchable PDF

  private func ocrPdf(_ args: [String: Any]) throws -> Any {
    let doc = try loadDocument(str(args, "path"), password: str(args, "password"))
    let languages = (args["languages"] as? [String]) ?? ["en-US"]
    let outputPath = str(args, "outputPath")
    let createSearchable = bool(args, "createSearchable", true)
    let dpi: CGFloat = 150

    struct OcrPage {
      let text: String
      let lines: [(text: String, box: CGRect)]
      let image: UIImage
      let pointSize: CGSize
    }
    var pages: [OcrPage] = []
    for i in 0..<doc.pageCount {
      guard let page = doc.page(at: i), let raster = rasterize(page, dpi: dpi), let cg = raster.image.cgImage else { continue }
      let request = VNRecognizeTextRequest()
      request.recognitionLevel = .accurate
      request.usesLanguageCorrection = true
      request.recognitionLanguages = languages
      let handler = VNImageRequestHandler(cgImage: cg, options: [:])
      try handler.perform([request])
      let observations = request.results ?? []
      var lines: [(String, CGRect)] = []
      for obs in observations {
        guard let candidate = obs.topCandidates(1).first else { continue }
        lines.append((candidate.string, obs.boundingBox))
      }
      pages.append(OcrPage(
        text: lines.map { $0.0 }.joined(separator: "\n"),
        lines: lines,
        image: raster.image,
        pointSize: raster.pointSize
      ))
    }
    if createSearchable && !outputPath.isEmpty {
      let first = pages.first?.pointSize ?? CGSize(width: 612, height: 792)
      let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: first))
      let data = renderer.pdfData { ctx in
        for page in pages {
          let rect = CGRect(origin: .zero, size: page.pointSize)
          ctx.beginPage(withBounds: rect, pageInfo: [:])
          page.image.draw(in: rect)
          let cg = ctx.cgContext
          cg.saveGState()
          // Flip into PDF-style y-up coordinates.
          cg.translateBy(x: 0, y: rect.height)
          cg.scaleBy(x: 1, y: -1)
          cg.setTextDrawingMode(.invisible)
          for line in page.lines {
            let box = line.box
            let fontSize = max(4, box.height * rect.height * 0.86)
            let f = self.font(size: fontSize, bold: false, italic: false)
            let attrs: [NSAttributedString.Key: Any] = [.font: f]
            let ctLine = CTLineCreateWithAttributedString(NSAttributedString(string: line.text, attributes: attrs))
            cg.textMatrix = .identity
            cg.textPosition = CGPoint(x: box.minX * rect.width, y: box.minY * rect.height)
            CTLineDraw(ctLine, cg)
          }
          cg.restoreGState()
        }
      }
      try ensureParent(outputPath)
      try data.write(to: url(outputPath))
    }
    var result: [String: Any] = [
      "text": pages.map { $0.text }.joined(separator: "\n\n"),
      "pageCount": pages.count,
      "pageTexts": pages.map { $0.text },
    ]
    if createSearchable && !outputPath.isEmpty {
      result["path"] = outputPath
      result["size"] = fileSize(outputPath)
    }
    return result
  }

  // MARK: - Scanner enhancement (Vision document segmentation + CoreImage)

  private func enhanceScan(_ args: [String: Any]) throws -> Any {
    let inputPath = str(args, "path")
    let outputPath = str(args, "outputPath")
    let doEnhance = bool(args, "enhance", true)
    let detect = bool(args, "detect", true)
    guard let uiImage = UIImage(contentsOfFile: inputPath), let cgImage = uiImage.cgImage else {
      throw NativeError("Image could not be loaded.")
    }
    let ciInput = CIImage(cgImage: cgImage)
    var output = ciInput
    var detected = false
    if detect {
      let request = VNDetectDocumentSegmentationRequest()
      let handler = VNImageRequestHandler(ciImage: ciInput, options: [:])
      try? handler.perform([request])
      if let obs = request.results?.first, obs.confidence > 0.4 {
        let extent = ciInput.extent
        func pt(_ p: CGPoint) -> CGPoint {
          return CGPoint(x: extent.origin.x + p.x * extent.width, y: extent.origin.y + p.y * extent.height)
        }
        let topLeft = pt(obs.topLeft)
        let topRight = pt(obs.topRight)
        let bottomLeft = pt(obs.bottomLeft)
        let bottomRight = pt(obs.bottomRight)
        if let filter = CIFilter(name: "CIPerspectiveCorrection") {
          filter.setValue(ciInput, forKey: kCIInputImageKey)
          filter.setValue(CIVector(cgPoint: bottomLeft), forKey: "inputBottomLeft")
          filter.setValue(CIVector(cgPoint: bottomRight), forKey: "inputBottomRight")
          filter.setValue(CIVector(cgPoint: topLeft), forKey: "inputTopLeft")
          filter.setValue(CIVector(cgPoint: topRight), forKey: "inputTopRight")
          if let result = filter.outputImage, result.extent.width > 50, result.extent.height > 50 {
            output = result
            detected = true
          }
        }
      }
    }
    if doEnhance {
      if let controls = CIFilter(name: "CIColorControls") {
        controls.setValue(output, forKey: kCIInputImageKey)
        controls.setValue(0.02, forKey: kCIInputBrightnessKey)
        controls.setValue(1.18, forKey: kCIInputContrastKey)
        controls.setValue(0.0, forKey: kCIInputSaturationKey)
        if let o = controls.outputImage { output = o }
      }
      if let sharpen = CIFilter(name: "CISharpenLuminance") {
        sharpen.setValue(output, forKey: kCIInputImageKey)
        sharpen.setValue(0.35, forKey: kCIInputSharpnessKey)
        if let o = sharpen.outputImage { output = o }
      }
    }
    let context = CIContext(options: nil)
    guard let outCG = context.createCGImage(output, from: output.extent) else {
      throw NativeError("Unable to process the scanned image.")
    }
    let outImage = UIImage(cgImage: outCG)
    guard let data = outImage.jpegData(compressionQuality: 0.9) else {
      throw NativeError("Unable to save the processed scan.")
    }
    try ensureParent(outputPath)
    try data.write(to: url(outputPath))
    return [
      "path": outputPath,
      "detected": detected,
      "width": outCG.width,
      "height": outCG.height,
    ]
  }
}
