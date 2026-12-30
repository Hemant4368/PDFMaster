import 'dart:io';

import '../utils/formatters.dart';

enum AppLocation { downloads, processed, bin }

extension AppLocationX on AppLocation {
  String get label {
    switch (this) {
      case AppLocation.downloads:
        return 'Downloads';
      case AppLocation.processed:
        return 'Processed files';
      case AppLocation.bin:
        return 'Bin';
    }
  }
}

class AppFile {
  const AppFile({
    required this.path,
    required this.name,
    required this.sizeBytes,
    required this.modified,
    required this.extension,
    required this.location,
  });

  factory AppFile.fromFile(File file, AppLocation location) {
    final stat = file.statSync();
    return AppFile(
      path: file.path,
      name: file.uri.pathSegments.last,
      sizeBytes: stat.size,
      modified: stat.modified,
      extension: fileExtension(file.path),
      location: location,
    );
  }

  final String path;
  final String name;
  final int sizeBytes;
  final DateTime modified;
  final String extension;
  final AppLocation location;

  bool get isPdf => extension == 'pdf';

  bool get isImage => const [
    'jpg',
    'jpeg',
    'png',
    'gif',
    'webp',
    'bmp',
    'heic',
    'tiff',
  ].contains(extension);

  String get typeLabel {
    if (isPdf) return 'PDF';
    if (isImage) return extension.toUpperCase();
    return extension.toUpperCase().isEmpty ? 'FILE' : extension.toUpperCase();
  }

  String get baseName {
    final dot = name.lastIndexOf('.');
    return dot > 0 ? name.substring(0, dot) : name;
  }

  String get sizeLabel => formatBytes(sizeBytes);
  String get dateLabel => formatDateTime(modified);
}
