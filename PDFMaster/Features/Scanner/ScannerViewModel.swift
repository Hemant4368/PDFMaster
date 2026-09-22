import PDFKit
import SwiftData
import SwiftUI

@MainActor
final class ScannerViewModel: ObservableObject {
    @Published var scannedImages: [UIImage] = []
    @Published var title = "Scanned Document"
    @Published var savedDocument: DocumentRecord?
    @Published var isSaving = false
    @Published var errorMessage: String?

    var canSave: Bool { !scannedImages.isEmpty && !title.trimmingCharacters(in: .whitespaces).isEmpty }

    func save(modelContext: ModelContext, colorMode: ScanColorMode, quality: PDFQuality) {
        Task {
            isSaving = true
            defer { isSaving = false }
            do {
                let processedImages = processImages(scannedImages, with: colorMode)
                let data = try await PDFProcessingService.shared.makePDF(from: processedImages, quality: quality)
                let url = try await FileStorageService.shared.save(data: data, suggestedName: title, extension: "pdf")
                let size = await FileStorageService.shared.fileSize(at: url)
                let record = DocumentRecord(title: url.displayTitle, fileName: url.lastPathComponent, fileSize: size, pageCount: scannedImages.count)
                modelContext.insert(record)
                try modelContext.save()
                savedDocument = record
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func processImages(_ images: [UIImage], with mode: ScanColorMode) -> [UIImage] {
        guard mode != .color else { return images }
        let context = CIContext()
        return images.compactMap { image in
            guard let ciImage = CIImage(image: image) else { return image }
            let filterName = mode == .grayscale ? "CIPhotoEffectMono" : "CIPhotoEffectNoir"
            guard let filter = CIFilter(name: filterName) else { return image }
            filter.setValue(ciImage, forKey: kCIInputImageKey)
            guard let outputImage = filter.outputImage,
                  let cgImage = context.createCGImage(outputImage, from: outputImage.extent) else { return image }
            return UIImage(cgImage: cgImage, scale: image.scale, orientation: image.imageOrientation)
        }
    }
}
