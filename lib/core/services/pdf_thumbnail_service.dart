import 'dart:typed_data';

import 'package:pdfx/pdfx.dart';

class PdfPageThumb {
  const PdfPageThumb({
    required this.page,
    required this.aspect,
    required this.bytes,
  });

  /// 1-based page number.
  final int page;

  /// Rendered height / width ratio (after page rotation).
  final double aspect;
  final Uint8List bytes;
}

/// Renders page previews for editor screens using pdfx. Used by Organize, Crop
/// and Sign panels; failures are surfaced to callers so a fallback placeholder
/// can be shown instead of blocking the editor.
class PdfThumbnailService {
  const PdfThumbnailService();

  Future<void> renderAllPages(
    String path, {
    double targetWidth = 220,
    int maxPages = 300,
    required void Function(PdfPageThumb thumb) onPage,
  }) async {
    final doc = await PdfDocument.openFile(path);
    try {
      final count = doc.pagesCount;
      final limit = count < maxPages ? count : maxPages;
      for (var i = 1; i <= limit; i++) {
        final page = await doc.getPage(i);
        try {
          final w = page.width;
          final h = page.height;
          final aspect = (w > 0 && h > 0) ? h / w : 1.414;
          final ph = (targetWidth * aspect).clamp(40.0, 2400.0).toDouble();
          final rendered = await page.render(
            width: targetWidth,
            height: ph,
            format: PdfPageImageFormat.jpeg,
            quality: 80,
            backgroundColor: '#FFFFFF',
          );
          if (rendered != null) {
            onPage(
              PdfPageThumb(page: i, aspect: aspect, bytes: rendered.bytes),
            );
          }
        } finally {
          await page.close();
        }
      }
    } finally {
      await doc.close();
    }
  }

  Future<Uint8List?> renderSinglePage(
    String path,
    int page, {
    double targetWidth = 560,
  }) async {
    final doc = await PdfDocument.openFile(path);
    try {
      if (page < 1 || page > doc.pagesCount) return null;
      final p = await doc.getPage(page);
      try {
        final w = p.width;
        final h = p.height;
        if (w <= 0 || h <= 0) return null;
        final ph = (targetWidth * h / w).clamp(40.0, 3200.0).toDouble();
        final rendered = await p.render(
          width: targetWidth,
          height: ph,
          format: PdfPageImageFormat.jpeg,
          quality: 85,
          backgroundColor: '#FFFFFF',
        );
        return rendered?.bytes;
      } finally {
        await p.close();
      }
    } finally {
      await doc.close();
    }
  }
}
