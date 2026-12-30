import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;

import '../../../app/state/pro_provider.dart';
import '../../../app/state/providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/feedback.dart';
import '../../../shared/widgets/file_widgets.dart';
import '../../files/presentation/file_actions.dart';
import '../../premium/presentation/pro_unlock.dart';

class _ScanPage {
  _ScanPage({
    required this.processedPath,
    required this.originalPath,
    required this.enhanced,
  });

  final String processedPath;
  final String originalPath;
  final bool enhanced;
}

enum _ScanStage { landing, processing, review }

class ScannerScreen extends ConsumerStatefulWidget {
  const ScannerScreen({super.key});

  @override
  ConsumerState<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends ConsumerState<ScannerScreen> {
  _ScanStage _stage = _ScanStage.landing;
  bool _autoEnhance = true;
  final List<_ScanPage> _pages = [];
  String _processingLabel = '';
  bool _working = false;
  bool _enhanceNoticeShown = false;
  final ImagePicker _picker = ImagePicker();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: switch (_stage) {
          _ScanStage.landing => _buildLanding(context),
          _ScanStage.processing => ProgressOverlay(
            title: 'Preparing scan',
            subtitle: _processingLabel,
          ),
          _ScanStage.review => _buildReview(context, c),
        },
      ),
    );
  }

  Widget _buildLanding(BuildContext context) {
    final c = context.colors;
    final library = ref.watch(libraryProvider);
    final scans = library.processed
        .where((f) => f.name.toLowerCase().startsWith('scan_'))
        .take(5)
        .toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
      children: [
        Text('Scanner', style: context.texts.headlineMedium),
        const SizedBox(height: 4),
        Text(
          'Turn paper documents into clean, searchable PDFs on your device.',
          style: context.texts.bodyMedium?.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.fromLTRB(20, 26, 20, 20),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: c.border),
          ),
          child: Column(
            children: [
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: c.primarySoft.withValues(
                    alpha: context.isDark ? 0.2 : 1,
                  ),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.document_scanner_rounded,
                  size: 44,
                  color: c.primary,
                ),
              ),
              const SizedBox(height: 18),
              Text('Scan a document', style: context.texts.titleLarge),
              const SizedBox(height: 6),
              Text(
                'Take a photo or import pages from your gallery. Edges are detected, perspective is corrected and lighting is balanced automatically.',
                textAlign: TextAlign.center,
                style: context.texts.bodySmall?.copyWith(
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => _pick(ImageSource.camera),
                  icon: const Icon(Icons.photo_camera_rounded, size: 20),
                  label: const Text('Scan with camera'),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _pick(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_rounded, size: 19),
                  label: const Text('Import pages from gallery'),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Auto-crop & enhance',
                      style: context.texts.titleSmall,
                    ),
                  ),
                  Switch(
                    value: _autoEnhance,
                    onChanged: (v) => setState(() => _autoEnhance = v),
                  ),
                ],
              ),
              Text(
                _autoEnhance
                    ? 'Vision detects the page outline, corrects perspective and improves contrast. Pages where no document is found are kept as-is.'
                    : 'Pages are saved without edge detection or enhancement.',
                style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const _ScannerFeatureRow(
          icon: Icons.crop_free_rounded,
          title: 'Automatic edge detection',
          subtitle: 'Perspective correction powered by Apple Vision',
        ),
        const _ScannerFeatureRow(
          icon: Icons.auto_fix_high_rounded,
          title: 'Document enhancement',
          subtitle: 'Brighter background and sharper text',
        ),
        const _ScannerFeatureRow(
          icon: Icons.lock_outline_rounded,
          title: 'Private by design',
          subtitle: 'Pages are processed locally and saved as PDF',
        ),
        const SizedBox(height: 18),
        if (scans.isNotEmpty) ...[
          SectionTitle(
            title: 'Recent scans',
            actionLabel: 'See all',
            onAction: () => context.push('/files/browser?location=processed'),
          ),
          const SizedBox(height: 8),
          ...scans.map(
            (file) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: FileRowCard(
                file: file,
                onTap: () => openAppFile(context, ref, file),
                onMore: () => showFileActionsSheet(context, ref, file),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildReview(BuildContext context, PdflyColors c) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 4, 8, 4),
          child: Row(
            children: [
              IconButton(
                onPressed: _working ? null : _discard,
                icon: const Icon(Icons.close_rounded),
                tooltip: 'Discard scan',
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Review scan',
                      style: context.texts.titleLarge?.copyWith(fontSize: 18),
                    ),
                    Text(
                      '${_pages.length} page${_pages.length == 1 ? '' : 's'}',
                      style: context.texts.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.72,
            ),
            itemCount: _pages.length + 1,
            itemBuilder: (context, index) {
              if (index == _pages.length) {
                return Material(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(AppRadii.card),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: _working ? null : _addMore,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadii.card),
                        border: Border.all(color: c.border),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: c.primarySoft.withValues(
                                alpha: context.isDark ? 0.22 : 1,
                              ),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.add_rounded,
                              color: c.primary,
                              size: 26,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text('Add pages', style: context.texts.titleSmall),
                        ],
                      ),
                    ),
                  ),
                );
              }
              final page = _pages[index];
              return ClipRRect(
                borderRadius: BorderRadius.circular(AppRadii.card),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Container(
                      color: Colors.white,
                      child: Image.file(
                        File(page.processedPath),
                        fit: BoxFit.cover,
                        cacheWidth: 600,
                        errorBuilder: (_, __, ___) => Center(
                          child: Icon(
                            Icons.broken_image_rounded,
                            color: c.textTertiary,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 8,
                      top: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.62),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${index + 1}',
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 6,
                      top: 6,
                      child: Material(
                        color: Colors.black.withValues(alpha: 0.55),
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: _working ? null : () => _removePage(index),
                          child: const Padding(
                            padding: EdgeInsets.all(5),
                            child: Icon(
                              Icons.delete_outline_rounded,
                              size: 17,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (!page.enhanced)
                      Positioned(
                        left: 8,
                        bottom: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.62),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'Original',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 9.5,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
          decoration: BoxDecoration(
            color: c.background,
            border: Border(top: BorderSide(color: c.border)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Pages are combined into a single PDF in the Processed folder.',
                  style: context.texts.bodySmall,
                ),
                const SizedBox(height: 10),
                PrimaryButton(
                  label: _working
                      ? 'Saving...'
                      : 'Save as PDF (${_pages.length} page${_pages.length == 1 ? '' : 's'})',
                  icon: Icons.picture_as_pdf_rounded,
                  loading: _working,
                  onPressed: _pages.isEmpty ? null : _save,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _pick(ImageSource source) async {
    try {
      final List<XFile> picked;
      if (source == ImageSource.camera) {
        final shot = await _picker.pickImage(
          source: ImageSource.camera,
          preferredCameraDevice: CameraDevice.rear,
          imageQuality: 95,
        );
        picked = shot == null ? const [] : [shot];
      } else {
        final images = await _picker.pickMultiImage(imageQuality: 95);
        picked = images;
      }
      if (picked.isEmpty) return;
      await _processPicked(picked.map((x) => x.path).toList());
    } catch (e) {
      if (mounted) {
        final isCamera = source == ImageSource.camera;
        showAppSnack(
          context,
          isCamera
              ? 'Camera is not available. Use "Import pages from gallery" instead.'
              : 'Could not pick images: $e',
          error: true,
        );
      }
    }
  }

  Future<void> _addMore() async {
    try {
      final images = await _picker.pickMultiImage(imageQuality: 95);
      if (images.isEmpty) return;
      await _processPicked(images.map((x) => x.path).toList(), keepStage: true);
    } catch (e) {
      if (mounted)
        showAppSnack(context, 'Could not pick images: $e', error: true);
    }
  }

  Future<void> _processPicked(
    List<String> paths, {
    bool keepStage = false,
  }) async {
    if (paths.isEmpty) return;
    final storage = ref.read(storageServiceProvider);
    final engine = ref.read(pdfEngineProvider);

    if (!keepStage) {
      setState(() {
        _stage = _ScanStage.processing;
        _processingLabel = _autoEnhance
            ? 'Detecting page edges and enhancing...'
            : 'Copying pages...';
      });
    } else {
      setState(() => _working = true);
    }

    // Let the progress UI paint before starting heavy synchronous fallback work.
    await Future<void>.delayed(const Duration(milliseconds: 60));

    final tempDir = storage.newTempDir('scan');
    final added = <_ScanPage>[];
    for (var i = 0; i < paths.length; i++) {
      final src = paths[i];
      if (!File(src).existsSync()) continue;
      final originalCopy = p.join(tempDir.path, 'original_${i + 1}.jpg');
      final output = p.join(tempDir.path, 'scan_${i + 1}.jpg');
      try {
        if (_autoEnhance) {
          final result = await engine.enhanceScan(
            src,
            output,
            detect: true,
            enhance: true,
          );
          if (File(result.path).existsSync()) {
            added.add(
              _ScanPage(
                processedPath: result.path,
                originalPath: originalCopy,
                enhanced: result.detected,
              ),
            );
            continue;
          }
        }
      } catch (_) {
        // Fall back to the raw image below.
        if (!_enhanceNoticeShown && mounted) {
          _enhanceNoticeShown = true;
          showAppSnack(
            context,
            'Enhancement was unavailable for a page. Keeping the original image.',
          );
        }
      }
      // Fallback: keep the original image. imagesToPdf normalizes formats that
      // the PDF library cannot embed directly (such as HEIC or WebP).
      added.add(
        _ScanPage(
          processedPath: src,
          originalPath: originalCopy,
          enhanced: false,
        ),
      );
    }

    if (!mounted) return;
    setState(() {
      _pages.addAll(added);
      _working = false;
      _stage = _pages.isEmpty ? _ScanStage.landing : _ScanStage.review;
    });
    if (added.isEmpty) {
      showAppSnack(context, 'No readable images were selected.', error: true);
    }
  }

  void _removePage(int index) {
    setState(() => _pages.removeAt(index));
    if (_pages.isEmpty) setState(() => _stage = _ScanStage.landing);
  }

  void _discard() {
    if (_pages.isEmpty) {
      setState(() => _stage = _ScanStage.landing);
      return;
    }
    showConfirmDialog(
      context,
      title: 'Discard this scan?',
      message:
          '${_pages.length} scanned page${_pages.length == 1 ? '' : 's'} will be removed. Nothing is saved yet.',
      confirmLabel: 'Discard',
      destructive: true,
    ).then((ok) {
      if (!ok || !mounted) return;
      setState(() {
        _pages.clear();
        _stage = _ScanStage.landing;
      });
    });
  }

  Future<void> _save() async {
    if (_working || _pages.isEmpty) return;
    final canSave = await ensureTaskAccess(
      context,
      ref,
      featureLabel: 'saving this scan',
    );
    if (!mounted || !canSave || _working || _pages.isEmpty) return;
    setState(() => _working = true);
    try {
      final docService = ref.read(documentServiceProvider);
      final storage = ref.read(storageServiceProvider);
      final bytes = await docService.imagesToPdf(
        _pages.map((p) => p.processedPath).toList(),
        pageSize: 'A4',
        margin: 'Small',
      );
      final now = DateTime.now();
      String two(int v) => v.toString().padLeft(2, '0');
      final name =
          'Scan_${now.year}${two(now.month)}${two(now.day)}_${two(now.hour)}${two(now.minute)}${two(now.second)}.pdf';
      final saved = await storage.saveOutputBytes(bytes, name);
      if (!ref.read(proProvider).isPro) {
        await ref.read(libraryProvider.notifier).consumeTask();
      }
      await ref.read(libraryProvider.notifier).refresh();
      if (!mounted) return;
      setState(() {
        _pages.clear();
        _stage = _ScanStage.landing;
        _working = false;
      });
      showAppSnack(context, 'Saved $name to Processed files', success: true);
      await ref.read(libraryProvider.notifier).markOpened(saved.path);
      if (!mounted) return;
      context.push(
        '/viewer?path=${Uri.encodeQueryComponent(saved.path)}&name=${Uri.encodeQueryComponent(saved.name)}',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _working = false);
      showAppSnack(context, 'Could not save the scan: $e', error: true);
    }
  }
}

class _ScannerFeatureRow extends StatelessWidget {
  const _ScannerFeatureRow({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: c.border),
            ),
            child: Icon(icon, size: 21, color: c.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.texts.titleSmall),
                const SizedBox(height: 2),
                Text(subtitle, style: context.texts.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
