import 'package:flutter/services.dart';

// ignore_for_file: use_null_aware_elements, unnecessary_underscores

import '../utils/formatters.dart';

class NativePdfException implements Exception {
  NativePdfException(this.message);
  final String message;
  @override
  String toString() => message;
}

class PdfInfo {
  const PdfInfo({
    required this.pages,
    required this.encrypted,
    required this.locked,
    required this.title,
    required this.author,
    required this.pageSizes,
  });

  final int pages;
  final bool encrypted;
  final bool locked;
  final String title;
  final String author;
  final List<PageSize> pageSizes;
}

class PageSize {
  const PageSize(this.width, this.height, this.rotation);
  final double width;
  final double height;
  final int rotation;
}

class CompressResult {
  const CompressResult({
    required this.path,
    required this.pages,
    required this.originalBytes,
    required this.outputBytes,
  });
  final String path;
  final int pages;
  final int originalBytes;
  final int outputBytes;
}

class OcrResult {
  const OcrResult({required this.text, required this.pageTexts, this.path});
  final String text;
  final List<String> pageTexts;
  final String? path;
}

class ScanEnhanceResult {
  const ScanEnhanceResult({
    required this.path,
    required this.detected,
    required this.width,
    required this.height,
  });
  final String path;
  final bool detected;
  final int width;
  final int height;
}

/// Abstract contract for PDF operations. Implementations: [NativePdfEngine]
/// (iOS PDFKit + Vision) and fakes used by unit/widget tests.
abstract class PdfEngine {
  Future<PdfInfo> info(String path, {String? password});
  Future<String> extractText(String path, {String? password});
  Future<List<String>> extractPageTexts(String path, {String? password});
  Future<List<String>> renderPages(
    String path,
    String outputDir, {
    int dpi = 150,
    String format = 'jpg',
    double quality = 0.85,
    List<int>? pages,
    String baseName = 'page',
    String? password,
  });
  Future<String> merge(List<String> paths, String outputPath);
  Future<String> extractPages(
    String path,
    List<int> pages,
    String outputPath, {
    String? password,
  });
  Future<List<String>> splitMany(
    String path,
    List<List<int>> groups,
    String outputDir,
    String baseName, {
    String? password,
  });
  Future<String> organize(
    String path,
    List<int> order,
    List<int> rotations,
    String outputPath, {
    String? password,
  });
  Future<String> rotate(
    String path,
    String outputPath, {
    int allRotation = 0,
    List<int>? rotations,
    String? password,
  });
  Future<CompressResult> compress(String path, String outputPath, String level);
  Future<void> addPageNumbers(
    String path,
    String outputPath, {
    required String format,
    required double fontSize,
    required bool bold,
    required bool italic,
    required String colorHex,
    required String vPosition,
    required String hPosition,
    required double vOffset,
    required double hOffset,
    int startNumber = 1,
    String? password,
  });
  Future<void> addWatermark(
    String path,
    String outputPath, {
    String text = '',
    String imagePath = '',
    double fontSize = 40,
    bool bold = true,
    bool italic = false,
    String colorHex = '#000000',
    double opacity = 0.25,
    double rotation = -35,
    String vPosition = 'middle',
    String hPosition = 'center',
    double vOffset = 0,
    double hOffset = 0,
    double imageScale = 0.45,
    String? password,
  });
  Future<void> protect(
    String path,
    String outputPath,
    String userPassword, {
    String? ownerPassword,
    String? password,
  });
  Future<void> unlock(String path, String password, String outputPath);
  Future<void> crop(
    String path,
    String outputPath, {
    required double left,
    required double right,
    required double top,
    required double bottom,
    List<int>? pages,
    String? password,
  });
  Future<int> repair(String path, String outputPath);
  Future<void> stampSignature(
    String path,
    String outputPath, {
    required String imagePath,
    required int page,
    required double x,
    required double y,
    required double width,
    required double height,
    String? password,
  });
  Future<void> applyOverlays(
    String path,
    String outputPath,
    List<Map<String, dynamic>> overlays, {
    String? password,
  });
  Future<OcrResult> ocrPdf(
    String path, {
    required List<String> languages,
    String outputPath = '',
    bool createSearchable = true,
    String? password,
  });
  Future<ScanEnhanceResult> enhanceScan(
    String inputPath,
    String outputPath, {
    bool detect = true,
    bool enhance = true,
  });
}

class NativePdfEngine implements PdfEngine {
  NativePdfEngine({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('com.pdfly/native');

  final MethodChannel _channel;

  Future<Map<String, dynamic>> _invoke(
    String method, [
    Map<String, dynamic> args = const {},
  ]) async {
    try {
      final result = await _channel.invokeMethod<Map>(method, args);
      return Map<String, dynamic>.from(result ?? const {});
    } on PlatformException catch (e) {
      throw NativePdfException(e.message ?? 'Operation failed.');
    } on MissingPluginException {
      throw NativePdfException(
        'This PDF engine is only available in the iOS build of PDFly.',
      );
    }
  }

  List<String> _stringList(Object? value) =>
      (value as List?)?.map((e) => e.toString()).toList() ?? const [];

  @override
  Future<PdfInfo> info(String path, {String? password}) async {
    final r = await _invoke('pdfInfo', {
      'path': path,
      if (password != null) 'password': password,
    });
    final sizes = (r['pageSizes'] as List? ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .map(
          (e) => PageSize(
            (e['width'] as num?)?.toDouble() ?? 0,
            (e['height'] as num?)?.toDouble() ?? 0,
            (e['rotation'] as num?)?.toInt() ?? 0,
          ),
        )
        .toList();
    return PdfInfo(
      pages: (r['pages'] as num?)?.toInt() ?? 0,
      encrypted: r['encrypted'] == true,
      locked: r['locked'] == true,
      title: r['title'] as String? ?? '',
      author: r['author'] as String? ?? '',
      pageSizes: sizes,
    );
  }

  @override
  Future<String> extractText(String path, {String? password}) async {
    final r = await _invoke('extractText', {
      'path': path,
      if (password != null) 'password': password,
    });
    return r['text'] as String? ?? '';
  }

  @override
  Future<List<String>> extractPageTexts(String path, {String? password}) async {
    final r = await _invoke('extractText', {
      'path': path,
      if (password != null) 'password': password,
    });
    final raw = r['pageTexts'];
    if (raw is List) return raw.map((e) => e?.toString() ?? '').toList();
    final text = r['text'] as String? ?? '';
    return text.isEmpty ? const [] : [text];
  }

  @override
  Future<List<String>> renderPages(
    String path,
    String outputDir, {
    int dpi = 150,
    String format = 'jpg',
    double quality = 0.85,
    List<int>? pages,
    String baseName = 'page',
    String? password,
  }) async {
    final r = await _invoke('renderPages', {
      'path': path,
      'outputDir': outputDir,
      'dpi': dpi,
      'format': format,
      'quality': quality,
      'baseName': baseName,
      if (pages != null) 'pages': pages,
      if (password != null) 'password': password,
    });
    return _stringList(r['files']);
  }

  @override
  Future<String> merge(List<String> paths, String outputPath) async {
    final r = await _invoke('merge', {
      'paths': paths,
      'outputPath': outputPath,
    });
    return r['path'] as String? ?? outputPath;
  }

  @override
  Future<String> extractPages(
    String path,
    List<int> pages,
    String outputPath, {
    String? password,
  }) async {
    final r = await _invoke('extractPages', {
      'path': path,
      'pages': pages,
      'outputPath': outputPath,
      if (password != null) 'password': password,
    });
    return r['path'] as String? ?? outputPath;
  }

  @override
  Future<List<String>> splitMany(
    String path,
    List<List<int>> groups,
    String outputDir,
    String baseName, {
    String? password,
  }) async {
    final r = await _invoke('splitMany', {
      'path': path,
      'groups': groups,
      'outputDir': outputDir,
      'baseName': baseName,
      if (password != null) 'password': password,
    });
    return _stringList(r['files']);
  }

  @override
  Future<String> organize(
    String path,
    List<int> order,
    List<int> rotations,
    String outputPath, {
    String? password,
  }) async {
    final r = await _invoke('organize', {
      'path': path,
      'order': order,
      'rotations': rotations,
      'outputPath': outputPath,
      if (password != null) 'password': password,
    });
    return r['path'] as String? ?? outputPath;
  }

  @override
  Future<String> rotate(
    String path,
    String outputPath, {
    int allRotation = 0,
    List<int>? rotations,
    String? password,
  }) async {
    final r = await _invoke('rotate', {
      'path': path,
      'outputPath': outputPath,
      'allRotation': allRotation,
      if (rotations != null) 'rotations': rotations,
      if (password != null) 'password': password,
    });
    return r['path'] as String? ?? outputPath;
  }

  @override
  Future<CompressResult> compress(
    String path,
    String outputPath,
    String level,
  ) async {
    final r = await _invoke('compress', {
      'path': path,
      'outputPath': outputPath,
      'level': level,
    });
    return CompressResult(
      path: r['path'] as String? ?? outputPath,
      pages: (r['pages'] as num?)?.toInt() ?? 0,
      originalBytes: (r['originalBytes'] as num?)?.toInt() ?? 0,
      outputBytes: (r['outputBytes'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  Future<void> addPageNumbers(
    String path,
    String outputPath, {
    required String format,
    required double fontSize,
    required bool bold,
    required bool italic,
    required String colorHex,
    required String vPosition,
    required String hPosition,
    required double vOffset,
    required double hOffset,
    int startNumber = 1,
    String? password,
  }) async {
    await _invoke('addPageNumbers', {
      'path': path,
      'outputPath': outputPath,
      'format': format,
      'fontSize': fontSize,
      'bold': bold,
      'italic': italic,
      'color': colorHex,
      'vPosition': vPosition,
      'hPosition': hPosition,
      'vOffset': vOffset,
      'hOffset': hOffset,
      'startNumber': startNumber,
      if (password != null) 'password': password,
    });
  }

  @override
  Future<void> addWatermark(
    String path,
    String outputPath, {
    String text = '',
    String imagePath = '',
    double fontSize = 40,
    bool bold = true,
    bool italic = false,
    String colorHex = '#000000',
    double opacity = 0.25,
    double rotation = -35,
    String vPosition = 'middle',
    String hPosition = 'center',
    double vOffset = 0,
    double hOffset = 0,
    double imageScale = 0.45,
    String? password,
  }) async {
    await _invoke('addWatermark', {
      'path': path,
      'outputPath': outputPath,
      'text': text,
      'imagePath': imagePath,
      'fontSize': fontSize,
      'bold': bold,
      'italic': italic,
      'color': colorHex,
      'opacity': opacity,
      'rotation': rotation,
      'vPosition': vPosition,
      'hPosition': hPosition,
      'vOffset': vOffset,
      'hOffset': hOffset,
      'imageScale': imageScale,
      if (password != null) 'password': password,
    });
  }

  @override
  Future<void> protect(
    String path,
    String outputPath,
    String userPassword, {
    String? ownerPassword,
    String? password,
  }) async {
    await _invoke('protect', {
      'path': path,
      'outputPath': outputPath,
      'userPassword': userPassword,
      'ownerPassword': ownerPassword ?? userPassword,
      if (password != null) 'password': password,
    });
  }

  @override
  Future<void> unlock(String path, String password, String outputPath) async {
    await _invoke('unlock', {
      'path': path,
      'password': password,
      'outputPath': outputPath,
    });
  }

  @override
  Future<void> crop(
    String path,
    String outputPath, {
    required double left,
    required double right,
    required double top,
    required double bottom,
    List<int>? pages,
    String? password,
  }) async {
    await _invoke('crop', {
      'path': path,
      'outputPath': outputPath,
      'margins': {'left': left, 'right': right, 'top': top, 'bottom': bottom},
      if (pages != null && pages.isNotEmpty) 'pages': pages,
      if (password != null) 'password': password,
    });
  }

  @override
  Future<int> repair(String path, String outputPath) async {
    final r = await _invoke('repair', {'path': path, 'outputPath': outputPath});
    return (r['pages'] as num?)?.toInt() ?? 0;
  }

  @override
  Future<void> stampSignature(
    String path,
    String outputPath, {
    required String imagePath,
    required int page,
    required double x,
    required double y,
    required double width,
    required double height,
    String? password,
  }) async {
    await _invoke('stampSignature', {
      'path': path,
      'outputPath': outputPath,
      'imagePath': imagePath,
      'page': page,
      'x': x,
      'y': y,
      'width': width,
      'height': height,
      if (password != null) 'password': password,
    });
  }

  @override
  Future<void> applyOverlays(
    String path,
    String outputPath,
    List<Map<String, dynamic>> overlays, {
    String? password,
  }) async {
    await _invoke('applyOverlays', {
      'path': path,
      'outputPath': outputPath,
      'overlays': overlays,
      if (password != null) 'password': password,
    });
  }

  @override
  Future<OcrResult> ocrPdf(
    String path, {
    required List<String> languages,
    String outputPath = '',
    bool createSearchable = true,
    String? password,
  }) async {
    final r = await _invoke('ocrPdf', {
      'path': path,
      'languages': languages,
      'outputPath': outputPath,
      'createSearchable': createSearchable,
      if (password != null) 'password': password,
    });
    return OcrResult(
      text: r['text'] as String? ?? '',
      pageTexts: _stringList(r['pageTexts']),
      path: (r['path'] as String?)?.isNotEmpty == true
          ? r['path'] as String
          : null,
    );
  }

  @override
  Future<ScanEnhanceResult> enhanceScan(
    String inputPath,
    String outputPath, {
    bool detect = true,
    bool enhance = true,
  }) async {
    final r = await _invoke('enhanceScan', {
      'path': inputPath,
      'outputPath': outputPath,
      'detect': detect,
      'enhance': enhance,
    });
    return ScanEnhanceResult(
      path: r['path'] as String? ?? outputPath,
      detected: r['detected'] == true,
      width: (r['width'] as num?)?.toInt() ?? 0,
      height: (r['height'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Keeps the imported extension helper referenced for fake engines/tests.
String normalizedExtension(String path) => fileExtension(path);
