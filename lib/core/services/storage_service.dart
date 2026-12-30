import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_file.dart';
import '../utils/formatters.dart';

/// Real on-device document store under the app's Documents directory. Files in
/// `Downloads` are imported by the user, `Processed` holds tool outputs and
/// `Bin` implements a restorable trash.
class StorageService {
  late Directory rootDir;
  late Directory downloadsDir;
  late Directory processedDir;
  late Directory binDir;
  late Directory tempDir;
  late Directory thumbsDir;
  SharedPreferences? _prefs;
  bool _initialized = false;
  final List<String> _openedFallback = [];

  Future<void> init() async {
    if (_initialized) return;
    Directory docs;
    try {
      docs = await getApplicationDocumentsDirectory();
    } catch (_) {
      docs = Directory.systemTemp;
    }
    rootDir = Directory(p.join(docs.path, 'PDFly'));
    downloadsDir = Directory(p.join(rootDir.path, 'Downloads'));
    processedDir = Directory(p.join(rootDir.path, 'Processed'));
    binDir = Directory(p.join(rootDir.path, 'Bin'));
    tempDir = Directory(p.join(rootDir.path, 'Temp'));
    thumbsDir = Directory(p.join(rootDir.path, 'Thumbs'));
    for (final d in [downloadsDir, processedDir, binDir, tempDir, thumbsDir]) {
      if (!d.existsSync()) {
        d.createSync(recursive: true);
      }
    }
    try {
      _prefs = await SharedPreferences.getInstance();
    } catch (_) {
      _prefs = null;
    }
    _initialized = true;
  }

  Directory dirFor(AppLocation location) {
    switch (location) {
      case AppLocation.downloads:
        return downloadsDir;
      case AppLocation.processed:
        return processedDir;
      case AppLocation.bin:
        return binDir;
    }
  }

  AppLocation _locationForPath(String path) {
    if (p.isWithin(downloadsDir.path, path)) return AppLocation.downloads;
    if (p.isWithin(binDir.path, path)) return AppLocation.bin;
    return AppLocation.processed;
  }

  String _uniquePath(Directory dir, String fileName) {
    final safe = sanitizeFileName(fileName);
    var candidate = p.join(dir.path, safe);
    if (!File(candidate).existsSync()) return candidate;
    final base = fileBaseName(safe);
    final ext = fileExtension(safe);
    var i = 1;
    while (File(candidate).existsSync()) {
      final suffix = ext.isEmpty ? ' ($i)' : ' ($i).$ext';
      candidate = p.join(dir.path, '$base$suffix');
      i++;
    }
    return candidate;
  }

  Future<AppFile> importFile({
    String? sourcePath,
    Uint8List? bytes,
    String? name,
    AppLocation target = AppLocation.downloads,
  }) async {
    final fileName =
        name ?? (sourcePath != null ? p.basename(sourcePath) : 'document');
    final dest = _uniquePath(dirFor(target), fileName);
    if (sourcePath != null && File(sourcePath).existsSync()) {
      await File(sourcePath).copy(dest);
    } else if (bytes != null) {
      await File(dest).writeAsBytes(bytes, flush: true);
    } else {
      throw const FileSystemException('No file data to import.');
    }
    return AppFile.fromFile(File(dest), target);
  }

  /// Saves a produced output (given a temp path) into the Processed folder and
  /// returns the resulting [AppFile].
  Future<AppFile> saveOutputFromPath(String tempPath, String fileName) async {
    final dest = _uniquePath(processedDir, fileName);
    await File(tempPath).copy(dest);
    return AppFile.fromFile(File(dest), AppLocation.processed);
  }

  Future<AppFile> saveOutputBytes(Uint8List bytes, String fileName) async {
    final dest = _uniquePath(processedDir, fileName);
    await File(dest).writeAsBytes(bytes, flush: true);
    return AppFile.fromFile(File(dest), AppLocation.processed);
  }

  String tempPath(String name) {
    final dir = Directory(
      p.join(tempDir.path, DateTime.now().microsecondsSinceEpoch.toString()),
    );
    dir.createSync(recursive: true);
    return p.join(dir.path, sanitizeFileName(name));
  }

  Directory newTempDir(String label) {
    final dir = Directory(
      p.join(tempDir.path, '${label}_${DateTime.now().microsecondsSinceEpoch}'),
    );
    dir.createSync(recursive: true);
    return dir;
  }

  List<AppFile> list(AppLocation location) {
    final dir = dirFor(location);
    if (!dir.existsSync()) return const [];
    final files = dir
        .listSync()
        .whereType<File>()
        .where((f) => !p.basename(f.path).startsWith('.'))
        .map((f) => AppFile.fromFile(f, location))
        .toList();
    files.sort((a, b) => b.modified.compareTo(a.modified));
    return files;
  }

  List<AppFile> allFiles() {
    final files = [
      ...list(AppLocation.downloads),
      ...list(AppLocation.processed),
    ];
    files.sort((a, b) => b.modified.compareTo(a.modified));
    return files;
  }

  int count(AppLocation location) => list(location).length;

  Future<Map<String, String>> _readBinIndex() async {
    final indexFile = File(p.join(binDir.path, '.trash_index.json'));
    if (!indexFile.existsSync()) return {};
    try {
      final raw = jsonDecode(await indexFile.readAsString());
      return (raw as Map).map((k, v) => MapEntry(k.toString(), v.toString()));
    } catch (_) {
      return {};
    }
  }

  Future<void> _writeBinIndex(Map<String, String> index) async {
    final indexFile = File(p.join(binDir.path, '.trash_index.json'));
    await indexFile.writeAsString(jsonEncode(index));
  }

  Future<void> moveToBin(AppFile file) async {
    final src = File(file.path);
    if (!src.existsSync()) return;
    final destPath = _uniquePath(binDir, file.name);
    await src.rename(destPath);
    final index = await _readBinIndex();
    index[p.basename(destPath)] = file.location.name;
    await _writeBinIndex(index);
    await removeThumb(file.path);
  }

  Future<AppFile?> restoreFromBin(AppFile file) async {
    var src = File(file.path);
    if (!src.existsSync()) {
      final inBin = File(p.join(binDir.path, p.basename(file.path)));
      if (inBin.existsSync()) src = inBin;
    }
    if (!src.existsSync()) return null;
    final index = await _readBinIndex();
    final fromName = index.remove(p.basename(src.path));
    final target = fromName == AppLocation.downloads.name
        ? AppLocation.downloads
        : AppLocation.processed;
    final destPath = _uniquePath(dirFor(target), p.basename(src.path));
    await src.rename(destPath);
    await _writeBinIndex(index);
    return AppFile.fromFile(File(destPath), target);
  }

  Future<void> deletePermanently(AppFile file) async {
    final f = File(file.path);
    if (f.existsSync()) await f.delete();
    await removeThumb(file.path);
  }

  Future<void> emptyBin() async {
    for (final f in list(AppLocation.bin)) {
      await deletePermanently(f);
    }
  }

  Future<AppFile> rename(AppFile file, String newName) async {
    var cleaned = sanitizeFileName(newName);
    final newExt = fileExtension(cleaned);
    if (newExt.isEmpty) {
      final ext = file.extension.isNotEmpty ? file.extension : 'pdf';
      cleaned = '$cleaned.$ext';
    } else if (newExt != file.extension && file.extension.isNotEmpty) {
      final base = cleaned.contains('.')
          ? cleaned.substring(0, cleaned.lastIndexOf('.'))
          : cleaned;
      cleaned = '$base.${file.extension}';
    }
    final destPath = _uniquePath(dirFor(file.location), cleaned);
    await File(file.path).rename(destPath);
    return AppFile.fromFile(File(destPath), file.location);
  }

  Future<AppFile?> find(String path) async {
    final f = File(path);
    if (!f.existsSync()) return null;
    return AppFile.fromFile(f, _locationForPath(path));
  }

  List<AppFile> search(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    return allFiles().where((f) => f.name.toLowerCase().contains(q)).toList();
  }

  Future<List<AppFile>> openedFiles() async {
    final prefs = _prefs;
    final paths = prefs == null
        ? _openedFallback
        : (prefs.getStringList('opened_paths') ?? const []);
    final result = <AppFile>[];
    for (final path in paths) {
      final f = File(path);
      if (f.existsSync()) {
        result.add(AppFile.fromFile(f, _locationForPath(path)));
      }
    }
    return result;
  }

  Future<void> markOpened(String path) async {
    final prefs = _prefs;
    if (prefs == null) {
      _openedFallback.remove(path);
      _openedFallback.insert(0, path);
      if (_openedFallback.length > 30) {
        _openedFallback.removeRange(30, _openedFallback.length);
      }
      return;
    }
    final paths = prefs.getStringList('opened_paths') ?? [];
    paths.remove(path);
    paths.insert(0, path);
    if (paths.length > 30) paths.removeRange(30, paths.length);
    await prefs.setStringList('opened_paths', paths);
  }

  int nextFreeTasks() {
    final prefs = _prefs;
    if (prefs == null) return 3;
    final day = DateTime.now().toIso8601String().substring(0, 10);
    if (prefs.getString('task_day') != day) {
      prefs.setString('task_day', day);
      prefs.setInt('task_remaining', 3);
      return 3;
    }
    return prefs.getInt('task_remaining') ?? 3;
  }

  Future<int> consumeTask() async {
    final prefs = _prefs;
    if (prefs == null) return 3;
    final remaining = nextFreeTasks();
    final next = remaining > 0 ? remaining - 1 : 0;
    await prefs.setInt('task_remaining', next);
    return next;
  }

  Future<File> thumbnailFile(String sourcePath) async {
    final key = sourcePath.hashCode.toRadixString(16);
    return File(p.join(thumbsDir.path, '$key.png'));
  }

  Future<void> removeThumb(String sourcePath) async {
    final f = await thumbnailFile(sourcePath);
    if (f.existsSync()) await f.delete();
  }

  File tempFile(String name) {
    return File(
      p.join(
        tempDir.path,
        '${DateTime.now().microsecondsSinceEpoch}_${sanitizeFileName(name)}',
      ),
    );
  }
}
