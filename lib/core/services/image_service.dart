import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../utils/formatters.dart';

class ImageOpResult {
  const ImageOpResult({
    required this.path,
    required this.originalBytes,
    required this.outputBytes,
    required this.width,
    required this.height,
  });
  final String path;
  final int originalBytes;
  final int outputBytes;
  final int width;
  final int height;
}

class ImageOpException implements Exception {
  ImageOpException(this.message);
  final String message;
  @override
  String toString() => message;
}

class ImageService {
  Future<ImageOpResult> compressImage(
    String inputPath,
    String outputPath, {
    int quality = 75,
    int? maxDimension,
  }) {
    return Isolate.run(
      () => _compressSync(inputPath, outputPath, quality, maxDimension),
    );
  }

  Future<ImageOpResult> toJpg(String inputPath, String outputPath) {
    return Isolate.run(() => _toJpgSync(inputPath, outputPath));
  }

  Future<ImageOpResult> fromJpg(String inputPath, String outputPath) {
    return Isolate.run(() => _fromJpgSync(inputPath, outputPath));
  }

  Future<ImageOpResult> resize(
    String inputPath,
    String outputPath, {
    int? width,
    int? height,
    double? percent,
  }) {
    return Isolate.run(
      () => _resizeSync(inputPath, outputPath, width, height, percent),
    );
  }
}

img.Image _decodeOrThrow(String path) {
  final file = File(path);
  if (!file.existsSync()) throw ImageOpException('Image file not found.');
  final bytes = file.readAsBytesSync();
  final decoded = img.decodeImage(bytes);
  if (decoded == null) {
    throw ImageOpException('Unsupported or unreadable image format.');
  }
  return img.bakeOrientation(decoded);
}

img.Image _flattenOnWhite(img.Image src) {
  if (!src.hasAlpha) return src.convert(numChannels: 3);
  final out = img.Image(width: src.width, height: src.height, numChannels: 3);
  for (var y = 0; y < src.height; y++) {
    for (var x = 0; x < src.width; x++) {
      final p = src.getPixel(x, y);
      final a = p.a / 255.0;
      final r = (p.r * a + 255 * (1 - a)).round().clamp(0, 255);
      final g = (p.g * a + 255 * (1 - a)).round().clamp(0, 255);
      final b = (p.b * a + 255 * (1 - a)).round().clamp(0, 255);
      out.setPixelRgb(x, y, r, g, b);
    }
  }
  return out;
}

void _write(Uint8List bytes, String path) {
  final file = File(path);
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(bytes, flush: true);
}

ImageOpResult _compressSync(
  String inputPath,
  String outputPath,
  int quality,
  int? maxDimension,
) {
  final originalBytes = File(inputPath).lengthSync();
  var image = _decodeOrThrow(inputPath);
  if (maxDimension != null && maxDimension > 0) {
    final longest = image.width > image.height ? image.width : image.height;
    if (longest > maxDimension) {
      final scale = maxDimension / longest;
      image = img.copyResize(
        image,
        width: (image.width * scale).round().clamp(1, 100000),
        height: (image.height * scale).round().clamp(1, 100000),
        interpolation: img.Interpolation.average,
      );
    }
  }
  final ext = fileExtension(inputPath);
  Uint8List bytes;
  if (ext == 'png') {
    bytes = Uint8List.fromList(img.encodePng(image, level: 9));
  } else {
    final flat = _flattenOnWhite(image);
    bytes = Uint8List.fromList(
      img.encodeJpg(flat, quality: quality.clamp(10, 100)),
    );
  }
  _write(bytes, outputPath);
  return ImageOpResult(
    path: outputPath,
    originalBytes: originalBytes,
    outputBytes: bytes.length,
    width: image.width,
    height: image.height,
  );
}

ImageOpResult _toJpgSync(String inputPath, String outputPath) {
  final originalBytes = File(inputPath).lengthSync();
  final image = _flattenOnWhite(_decodeOrThrow(inputPath));
  final bytes = Uint8List.fromList(img.encodeJpg(image, quality: 92));
  _write(bytes, outputPath);
  return ImageOpResult(
    path: outputPath,
    originalBytes: originalBytes,
    outputBytes: bytes.length,
    width: image.width,
    height: image.height,
  );
}

ImageOpResult _fromJpgSync(String inputPath, String outputPath) {
  final originalBytes = File(inputPath).lengthSync();
  final image = _decodeOrThrow(inputPath);
  final bytes = Uint8List.fromList(img.encodePng(image, level: 6));
  _write(bytes, outputPath);
  return ImageOpResult(
    path: outputPath,
    originalBytes: originalBytes,
    outputBytes: bytes.length,
    width: image.width,
    height: image.height,
  );
}

ImageOpResult _resizeSync(
  String inputPath,
  String outputPath,
  int? width,
  int? height,
  double? percent,
) {
  final originalBytes = File(inputPath).lengthSync();
  final image = _decodeOrThrow(inputPath);
  int targetW;
  int targetH;
  if (percent != null && percent > 0) {
    targetW = (image.width * percent / 100).round().clamp(1, 100000);
    targetH = (image.height * percent / 100).round().clamp(1, 100000);
  } else if (width != null && width > 0 && height != null && height > 0) {
    targetW = width;
    targetH = height;
  } else if (width != null && width > 0) {
    targetW = width;
    targetH = (image.height * width / image.width).round().clamp(1, 100000);
  } else if (height != null && height > 0) {
    targetH = height;
    targetW = (image.width * height / image.height).round().clamp(1, 100000);
  } else {
    throw ImageOpException('Enter a target width or height.');
  }
  final resized = img.copyResize(
    image,
    width: targetW,
    height: targetH,
    interpolation: img.Interpolation.average,
  );
  final ext = fileExtension(outputPath);
  Uint8List bytes;
  if (ext == 'png') {
    bytes = Uint8List.fromList(img.encodePng(resized, level: 6));
  } else if (ext == 'webp') {
    bytes = Uint8List.fromList(
      img.encodeJpg(_flattenOnWhite(resized), quality: 92),
    );
  } else {
    bytes = Uint8List.fromList(
      img.encodeJpg(_flattenOnWhite(resized), quality: 92),
    );
  }
  _write(bytes, outputPath);
  return ImageOpResult(
    path: outputPath,
    originalBytes: originalBytes,
    outputBytes: bytes.length,
    width: targetW,
    height: targetH,
  );
}
