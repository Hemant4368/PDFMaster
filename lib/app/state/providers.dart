import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/models/app_file.dart';
import '../../core/services/document_service.dart';
import '../../core/services/image_service.dart';
import '../../core/services/native_pdf_service.dart';
import '../../core/services/storage_service.dart';

final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError(),
);

final storageServiceProvider = Provider<StorageService>(
  (ref) => throw UnimplementedError(),
);

final pdfEngineProvider = Provider<PdfEngine>((ref) => NativePdfEngine());

final documentServiceProvider = Provider<DocumentService>(
  (ref) => DocumentService(),
);

final imageServiceProvider = Provider<ImageService>((ref) => ImageService());

enum ThemePreference { system, light, dark }

class OcrLanguage {
  const OcrLanguage(this.code, this.name);
  final String code;
  final String name;
}

const List<OcrLanguage> kOcrLanguages = [
  OcrLanguage('en-US', 'English'),
  OcrLanguage('es-ES', 'Spanish'),
  OcrLanguage('fr-FR', 'French'),
  OcrLanguage('de-DE', 'German'),
  OcrLanguage('it-IT', 'Italian'),
  OcrLanguage('pt-BR', 'Portuguese'),
  OcrLanguage('nl-NL', 'Dutch'),
  OcrLanguage('pl-PL', 'Polish'),
  OcrLanguage('ru-RU', 'Russian'),
  OcrLanguage('uk-UA', 'Ukrainian'),
  OcrLanguage('tr-TR', 'Turkish'),
  OcrLanguage('ar-SA', 'Arabic'),
  OcrLanguage('he-IL', 'Hebrew'),
  OcrLanguage('hi-IN', 'Hindi'),
  OcrLanguage('ja-JP', 'Japanese'),
  OcrLanguage('ko-KR', 'Korean'),
  OcrLanguage('zh-Hans', 'Chinese (Simplified)'),
  OcrLanguage('zh-Hant', 'Chinese (Traditional)'),
  OcrLanguage('sv-SE', 'Swedish'),
  OcrLanguage('da-DK', 'Danish'),
  OcrLanguage('fi-FI', 'Finnish'),
  OcrLanguage('nb-NO', 'Norwegian'),
  OcrLanguage('cs-CZ', 'Czech'),
  OcrLanguage('ro-RO', 'Romanian'),
  OcrLanguage('el-GR', 'Greek'),
  OcrLanguage('hu-HU', 'Hungarian'),
  OcrLanguage('vi-VN', 'Vietnamese'),
  OcrLanguage('th-TH', 'Thai'),
];

String ocrLanguageName(String code) {
  for (final l in kOcrLanguages) {
    if (l.code == code) return l.name;
  }
  return code;
}

class SettingsState {
  const SettingsState({
    this.themePreference = ThemePreference.system,
    this.askBeforeMobileData = false,
    this.ocrLanguages = const ['en-US'],
  });

  final ThemePreference themePreference;
  final bool askBeforeMobileData;
  final List<String> ocrLanguages;

  ThemeMode get themeMode => switch (themePreference) {
    ThemePreference.system => ThemeMode.system,
    ThemePreference.light => ThemeMode.light,
    ThemePreference.dark => ThemeMode.dark,
  };

  SettingsState copyWith({
    ThemePreference? themePreference,
    bool? askBeforeMobileData,
    List<String>? ocrLanguages,
  }) {
    return SettingsState(
      themePreference: themePreference ?? this.themePreference,
      askBeforeMobileData: askBeforeMobileData ?? this.askBeforeMobileData,
      ocrLanguages: ocrLanguages ?? this.ocrLanguages,
    );
  }
}

class SettingsNotifier extends StateNotifier<SettingsState> {
  SettingsNotifier(this._prefs) : super(const SettingsState()) {
    final theme = _prefs.getString('theme_preference');
    final langs = _prefs.getStringList('ocr_languages');
    state = SettingsState(
      themePreference: ThemePreference.values.firstWhere(
        (e) => e.name == theme,
        orElse: () => ThemePreference.system,
      ),
      askBeforeMobileData: _prefs.getBool('ask_mobile_data') ?? false,
      ocrLanguages: (langs == null || langs.isEmpty) ? const ['en-US'] : langs,
    );
  }

  final SharedPreferences _prefs;

  void setTheme(ThemePreference pref) {
    _prefs.setString('theme_preference', pref.name);
    state = state.copyWith(themePreference: pref);
  }

  void setAskBeforeMobileData(bool value) {
    _prefs.setBool('ask_mobile_data', value);
    state = state.copyWith(askBeforeMobileData: value);
  }

  void setOcrLanguages(List<String> codes) {
    final cleaned = codes.toSet().toList();
    if (cleaned.isEmpty) cleaned.add('en-US');
    _prefs.setStringList('ocr_languages', cleaned);
    state = state.copyWith(ocrLanguages: cleaned);
  }
}

final settingsProvider = StateNotifierProvider<SettingsNotifier, SettingsState>(
  (ref) {
    return SettingsNotifier(ref.watch(sharedPreferencesProvider));
  },
);

class LibraryState {
  const LibraryState({
    this.downloads = const [],
    this.processed = const [],
    this.bin = const [],
    this.opened = const [],
    this.freeTasks = 3,
    this.ready = false,
  });

  final List<AppFile> downloads;
  final List<AppFile> processed;
  final List<AppFile> bin;
  final List<AppFile> opened;
  final int freeTasks;
  final bool ready;

  List<AppFile> get all {
    final files = [...downloads, ...processed];
    files.sort((a, b) => b.modified.compareTo(a.modified));
    return files;
  }

  LibraryState copyWith({
    List<AppFile>? downloads,
    List<AppFile>? processed,
    List<AppFile>? bin,
    List<AppFile>? opened,
    int? freeTasks,
    bool? ready,
  }) {
    return LibraryState(
      downloads: downloads ?? this.downloads,
      processed: processed ?? this.processed,
      bin: bin ?? this.bin,
      opened: opened ?? this.opened,
      freeTasks: freeTasks ?? this.freeTasks,
      ready: ready ?? this.ready,
    );
  }
}

class LibraryNotifier extends StateNotifier<LibraryState> {
  LibraryNotifier(this.storage) : super(const LibraryState()) {
    refresh();
  }

  final StorageService storage;

  Future<void> refresh() async {
    final opened = await storage.openedFiles();
    state = LibraryState(
      downloads: storage.list(AppLocation.downloads),
      processed: storage.list(AppLocation.processed),
      bin: storage.list(AppLocation.bin),
      opened: opened,
      freeTasks: storage.nextFreeTasks(),
      ready: true,
    );
  }

  /// Opens the system document picker and imports the chosen files into the app
  /// Downloads folder. Returns the imported files (empty if cancelled).
  Future<List<AppFile>> pickAndImport({
    List<String>? allowedExtensions,
    bool allowMultiple = true,
  }) async {
    List<PlatformFile> pickedFiles = const [];
    try {
      final custom = allowedExtensions != null && allowedExtensions.isNotEmpty;
      if (allowMultiple) {
        pickedFiles = await FilePicker.pickFiles(
          type: custom ? FileType.custom : FileType.any,
          allowedExtensions: custom ? allowedExtensions : null,
        );
      } else {
        final one = await FilePicker.pickFile(
          type: custom ? FileType.custom : FileType.any,
          allowedExtensions: custom ? allowedExtensions : null,
        );
        if (one != null) pickedFiles = [one];
      }
    } catch (e) {
      throw Exception('Could not open the document picker: $e');
    }
    if (pickedFiles.isEmpty) return const [];
    final imported = <AppFile>[];
    for (final picked in pickedFiles) {
      try {
        final path = picked.path;
        if (path != null && File(path).existsSync()) {
          imported.add(
            await storage.importFile(sourcePath: path, name: picked.name),
          );
        } else {
          final bytes = await picked.readAsBytes();
          imported.add(
            await storage.importFile(bytes: bytes, name: picked.name),
          );
        }
      } catch (_) {
        // Skip files that cannot be copied and continue with the rest.
      }
    }
    await refresh();
    return imported;
  }

  Future<void> markOpened(String path) async {
    await storage.markOpened(path);
    final opened = await storage.openedFiles();
    state = state.copyWith(opened: opened);
  }

  Future<void> moveToBin(AppFile file) async {
    await storage.moveToBin(file);
    await refresh();
  }

  Future<void> restore(AppFile file) async {
    await storage.restoreFromBin(file);
    await refresh();
  }

  Future<void> deletePermanently(AppFile file) async {
    await storage.deletePermanently(file);
    await refresh();
  }

  Future<void> emptyBin() async {
    await storage.emptyBin();
    await refresh();
  }

  Future<AppFile> rename(AppFile file, String newName) async {
    final renamed = await storage.rename(file, newName);
    await refresh();
    return renamed;
  }

  Future<void> consumeTask() async {
    final remaining = await storage.consumeTask();
    state = state.copyWith(freeTasks: remaining);
  }
}

final libraryProvider = StateNotifierProvider<LibraryNotifier, LibraryState>((
  ref,
) {
  return LibraryNotifier(ref.watch(storageServiceProvider));
});
