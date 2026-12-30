import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/state/providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/models/app_file.dart';
import '../../../core/services/native_pdf_service.dart';
import '../../../core/services/pdf_thumbnail_service.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/feedback.dart';
import 'tool_models.dart';

// ---------------------------------------------------------------------------
// Shared page geometry helpers
// ---------------------------------------------------------------------------

/// Rendered width / height ratio for a page (accounting for rotation).
double _renderedAspect(PageSize s) {
  final w = s.width > 0 ? s.width : 595.0;
  final h = s.height > 0 ? s.height : 842.0;
  final rot = ((s.rotation % 360) + 360) % 360;
  final swapped = rot == 90 || rot == 270;
  return swapped ? h / w : w / h;
}

double _renderedWidthPts(PageSize s) {
  final w = s.width > 0 ? s.width : 595.0;
  final h = s.height > 0 ? s.height : 842.0;
  final rot = ((s.rotation % 360) + 360) % 360;
  final swapped = rot == 90 || rot == 270;
  return swapped ? h : w;
}

// ---------------------------------------------------------------------------
// Organize PDF
// ---------------------------------------------------------------------------

class _OrgItem {
  _OrgItem({required this.sourcePage});

  final int sourcePage;
  int quarterTurns = 0;
  Uint8List? thumb;
}

class OrganizePanel extends ConsumerStatefulWidget {
  const OrganizePanel({super.key, required this.files, required this.execute});

  final List<AppFile> files;
  final ToolExecute execute;

  @override
  ConsumerState<OrganizePanel> createState() => _OrganizePanelState();
}

class _OrganizePanelState extends ConsumerState<OrganizePanel> {
  List<_OrgItem> _items = [];
  int _originalCount = 0;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final file = widget.files.first;
    try {
      final info = await ref.read(pdfEngineProvider).info(file.path);
      if (!mounted) return;
      if (info.locked) {
        setState(() {
          _loading = false;
          _error =
              'This PDF is password protected. Unlock it first, then come back to organize its pages.';
        });
        return;
      }
      final items = [
        for (var i = 1; i <= info.pages; i++) _OrgItem(sourcePage: i),
      ];
      setState(() {
        _items = items;
        _originalCount = info.pages;
      });
      // Thumbnails are best-effort; reordering works even if rendering fails.
      try {
        await const PdfThumbnailService().renderAllPages(
          file.path,
          targetWidth: 200,
          maxPages: 150,
          onPage: (thumb) {
            if (!mounted) return;
            setState(() {
              final idx = _items.indexWhere(
                (it) => it.sourcePage == thumb.page,
              );
              if (idx >= 0) _items[idx].thumb = thumb.bytes;
            });
          },
        );
      } catch (_) {
        // Keep placeholders.
      }
      if (mounted) setState(() => _loading = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not read this PDF: $e';
      });
    }
  }

  void _rotate(int index) {
    setState(() {
      _items[index].quarterTurns = (_items[index].quarterTurns + 1) % 4;
    });
  }

  void _delete(int index) {
    if (_items.length <= 1) {
      showAppSnack(context, 'At least one page is required.', error: true);
      return;
    }
    setState(() => _items.removeAt(index));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final removed = _originalCount - _items.length;
    final rotated = _items.where((it) => it.quarterTurns != 0).length;
    final notes = <String>[];
    if (removed > 0)
      notes.add('$removed page${removed == 1 ? '' : 's'} removed');
    if (rotated > 0)
      notes.add('$rotated page${rotated == 1 ? '' : 's'} rotated');

    return ToolPanelScaffold(
      actionLabel: 'Save organized PDF',
      actionIcon: Icons.check_rounded,
      scrollable: false,
      footerNote: _error == null && _items.isNotEmpty
          ? '${_items.length} page${_items.length == 1 ? '' : 's'} in output${notes.isEmpty ? '' : ' - ${notes.join(', ')}'}'
          : null,
      onAction: (_loading || _error != null || _items.isEmpty)
          ? null
          : () => widget.execute(() async {
              final engine = ref.read(pdfEngineProvider);
              final storage = ref.read(storageServiceProvider);
              final file = widget.files.first;
              final order = _items.map((it) => it.sourcePage).toList();
              final rotations = _items
                  .map((it) => it.quarterTurns * 90)
                  .toList();
              final out = storage.tempPath('${file.baseName}_organized.pdf');
              await engine.organize(file.path, order, rotations, out);
              final saved = await storage.saveOutputFromPath(
                out,
                outputName(file.path, 'organized'),
              );
              final extra = <String>[];
              if (removed > 0) {
                extra.add('removed $removed page${removed == 1 ? '' : 's'}');
              }
              if (rotated > 0) {
                extra.add('rotated $rotated page${rotated == 1 ? '' : 's'}');
              }
              return ToolOutcome(
                files: [saved],
                message:
                    'Saved ${saved.name} with ${_items.length} page${_items.length == 1 ? '' : 's'}${extra.isEmpty ? '' : ' (${extra.join(', ')})'}.',
              );
            }),
      children: [
        if (_error != null)
          Expanded(
            child: ErrorView(
              title: 'Cannot organize this PDF',
              message: _error!,
            ),
          )
        else if (_loading && _items.isEmpty)
          const Expanded(
            child: ProgressOverlay(
              title: 'Loading pages',
              subtitle: 'Rendering page previews...',
            ),
          )
        else ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 10, left: 2),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Drag the handle to reorder pages. Use the rotate button to turn a page and the trash button to delete it.',
                    style: context.texts.bodySmall?.copyWith(
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.only(left: 10),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: ReorderableListView.builder(
              padding: const EdgeInsets.only(bottom: 8),
              buildDefaultDragHandles: false,
              itemCount: _items.length,
              onReorder: (oldIndex, newIndex) {
                setState(() {
                  if (newIndex > oldIndex) newIndex -= 1;
                  final item = _items.removeAt(oldIndex);
                  _items.insert(newIndex, item);
                });
              },
              itemBuilder: (context, index) {
                final item = _items[index];
                return Container(
                  key: ValueKey<int>(item.sourcePage),
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: c.border),
                  ),
                  child: Row(
                    children: [
                      ReorderableDragStartListener(
                        index: index,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 12,
                          ),
                          child: Icon(
                            Icons.drag_indicator_rounded,
                            color: c.textTertiary,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 52,
                        height: 66,
                        child: RotatedBox(
                          quarterTurns: item.quarterTurns,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(5),
                            child: item.thumb != null
                                ? Image.memory(
                                    item.thumb!,
                                    fit: BoxFit.cover,
                                    gaplessPlayback: true,
                                  )
                                : Container(
                                    color: c.surfaceAlt,
                                    alignment: Alignment.center,
                                    child: _loading
                                        ? SizedBox(
                                            width: 14,
                                            height: 14,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 1.8,
                                              color: c.textTertiary,
                                            ),
                                          )
                                        : Icon(
                                            Icons.description_outlined,
                                            size: 20,
                                            color: c.textTertiary,
                                          ),
                                  ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Page ${item.sourcePage}',
                              style: context.texts.titleSmall,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              item.quarterTurns == 0
                                  ? 'Original orientation'
                                  : 'Rotated ${item.quarterTurns * 90}° clockwise',
                              style: context.texts.bodySmall?.copyWith(
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Rotate page 90°',
                        onPressed: () => _rotate(index),
                        icon: const Icon(Icons.rotate_right_rounded),
                        color: c.textSecondary,
                      ),
                      IconButton(
                        tooltip: 'Delete page',
                        onPressed: () => _delete(index),
                        icon: const Icon(Icons.delete_outline_rounded),
                        color: c.danger,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Crop PDF
// ---------------------------------------------------------------------------

class _CropOverlayPainter extends CustomPainter {
  _CropOverlayPainter({
    required this.left,
    required this.right,
    required this.top,
    required this.bottom,
    required this.accent,
  });

  final double left;
  final double right;
  final double top;
  final double bottom;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final crop = Rect.fromLTRB(
      size.width * left,
      size.height * top,
      size.width * (1 - right),
      size.height * (1 - bottom),
    );
    final dim = Paint()..color = Colors.black.withValues(alpha: 0.5);
    final full = Path()..addRect(Offset.zero & size);
    final hole = Path()..addRect(crop);
    canvas.drawPath(Path.combine(PathOperation.difference, full, hole), dim);
    final border = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;
    canvas.drawRect(crop, border);
    // Rule-of-thirds guides inside the crop area.
    final guide = Paint()
      ..color = Colors.white.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    for (var i = 1; i <= 2; i++) {
      final x = crop.left + crop.width * i / 3;
      final y = crop.top + crop.height * i / 3;
      canvas.drawLine(Offset(x, crop.top), Offset(x, crop.bottom), guide);
      canvas.drawLine(Offset(crop.left, y), Offset(crop.right, y), guide);
    }
    final handleFill = Paint()..color = accent;
    for (final corner in [
      crop.topLeft,
      crop.topRight,
      crop.bottomLeft,
      crop.bottomRight,
    ]) {
      canvas.drawCircle(corner, 5.5, handleFill);
      canvas.drawCircle(corner, 2.2, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(covariant _CropOverlayPainter oldDelegate) =>
      oldDelegate.left != left ||
      oldDelegate.right != right ||
      oldDelegate.top != top ||
      oldDelegate.bottom != bottom ||
      oldDelegate.accent != accent;
}

class CropPanel extends ConsumerStatefulWidget {
  const CropPanel({super.key, required this.files, required this.execute});

  final List<AppFile> files;
  final ToolExecute execute;

  @override
  ConsumerState<CropPanel> createState() => _CropPanelState();
}

class _CropPanelState extends ConsumerState<CropPanel> {
  bool _loadingInfo = true;
  String? _infoError;
  int? _pageCount;
  double _aspect = 0.707;
  Uint8List? _preview;
  bool _previewLoading = false;

  double _left = 0.05;
  double _right = 0.05;
  double _top = 0.05;
  double _bottom = 0.05;
  String _mode = 'all';
  final _pagesCtrl = TextEditingController();

  AppFile get _file => widget.files.first;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final info = await ref.read(pdfEngineProvider).info(_file.path);
      if (!mounted) return;
      if (info.locked) {
        setState(() {
          _loadingInfo = false;
          _infoError =
              'This PDF is password protected. Unlock it first, then crop its pages.';
        });
        return;
      }
      setState(() {
        _pageCount = info.pages;
        _aspect = info.pageSizes.isNotEmpty
            ? _renderedAspect(info.pageSizes.first)
            : 0.707;
        _loadingInfo = false;
      });
      _loadPreview();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingInfo = false;
        _infoError = 'Could not read this PDF: $e';
      });
    }
  }

  Future<void> _loadPreview() async {
    if (_previewLoading) return;
    setState(() => _previewLoading = true);
    try {
      final bytes = await const PdfThumbnailService().renderSinglePage(
        _file.path,
        1,
        targetWidth: 620,
      );
      if (!mounted) return;
      setState(() {
        _preview = bytes;
        _previewLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _previewLoading = false);
    }
  }

  void _setPreset(double value) {
    setState(() {
      _left = value;
      _right = value;
      _top = value;
      _bottom = value;
    });
  }

  @override
  void dispose() {
    _pagesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final canRun = !_loadingInfo && _infoError == null && _pageCount != null;
    return ToolPanelScaffold(
      actionLabel: 'Crop PDF',
      actionIcon: Icons.crop_rounded,
      onAction: canRun ? () => widget.execute(_run) : null,
      footerNote: _pageCount == null
          ? null
          : 'Crop area: ${((1 - _left - _right) * 100).round()}% width x ${((1 - _top - _bottom) * 100).round()}% height',
      children: [
        if (_infoError != null)
          ToolInfoBox(
            message: _infoError!,
            icon: Icons.lock_outline_rounded,
            accent: c.danger,
          )
        else if (_loadingInfo)
          const ToolInfoBox(message: 'Reading document...')
        else
          ToolInfoBox(
            message:
                '${_file.name} has $_pageCount page${_pageCount == 1 ? '' : 's'}. Adjust the margins below and preview the crop area on page 1.',
            icon: Icons.crop_free_rounded,
            accent: c.success,
          ),
        if (_infoError == null)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: SizedBox(
              height: 280,
              child: Center(
                child: AspectRatio(
                  aspectRatio: _aspect,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: c.border),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (_preview != null)
                          Image.memory(
                            _preview!,
                            fit: BoxFit.fill,
                            gaplessPlayback: true,
                          )
                        else
                          Container(
                            color: Colors.white,
                            alignment: Alignment.center,
                            child: _previewLoading
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.4,
                                    ),
                                  )
                                : const Icon(
                                    Icons.description_outlined,
                                    color: Colors.black26,
                                    size: 42,
                                  ),
                          ),
                        CustomPaint(
                          painter: _CropOverlayPainter(
                            left: _left,
                            right: _right,
                            top: _top,
                            bottom: _bottom,
                            accent: c.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (_infoError == null) ...[
          OptionSection(
            title: 'Margins',
            subtitle: 'Trim the same amount from each page',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children:
                      [
                        ('None', 0.0),
                        ('Small', 0.05),
                        ('Medium', 0.10),
                        ('Large', 0.15),
                      ].map((preset) {
                        return ActionChip(
                          label: Text(preset.$1),
                          onPressed: () => _setPreset(preset.$2),
                        );
                      }).toList(),
                ),
                const SizedBox(height: 12),
                _MarginSlider(
                  label: 'Top',
                  value: _top,
                  onChanged: (v) => setState(() => _top = v),
                ),
                _MarginSlider(
                  label: 'Bottom',
                  value: _bottom,
                  onChanged: (v) => setState(() => _bottom = v),
                ),
                _MarginSlider(
                  label: 'Left',
                  value: _left,
                  onChanged: (v) => setState(() => _left = v),
                ),
                _MarginSlider(
                  label: 'Right',
                  value: _right,
                  onChanged: (v) => setState(() => _right = v),
                ),
              ],
            ),
          ),
          OptionSection(
            title: 'Apply to',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                OptionSegmented<String>(
                  value: _mode,
                  onChanged: (v) => setState(() => _mode = v),
                  options: const [
                    (value: 'all', label: 'All pages'),
                    (value: 'selected', label: 'Selected pages'),
                  ],
                ),
                if (_mode == 'selected') ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: _pagesCtrl,
                    decoration: InputDecoration(
                      labelText: 'Pages to crop',
                      hintText: _pageCount == null
                          ? 'e.g. 1-3, 5'
                          : 'e.g. 1-${_pageCount!}',
                      helperText: 'Other pages keep their original size.',
                    ),
                  ),
                ],
              ],
            ),
          ),
          const ToolInfoBox(
            message:
                'Cropping changes the visible page area (CropBox and MediaBox). Content outside the crop area is hidden, not deleted from the file, and can be revealed by some PDF editors.',
            icon: Icons.info_outline_rounded,
            accent: Color(0xFFD98A00),
          ),
        ],
      ],
    );
  }

  Future<ToolOutcome> _run() async {
    final count = _pageCount;
    if (count == null) {
      throw ToolInputException('Unable to read this PDF.');
    }
    if (_left + _right >= 0.9 || _top + _bottom >= 0.9) {
      throw ToolInputException(
        'The crop area is too small. Reduce the margins and try again.',
      );
    }
    List<int>? pages;
    if (_mode == 'selected') {
      pages = parsePageList(_pagesCtrl.text, count);
    }
    final engine = ref.read(pdfEngineProvider);
    final storage = ref.read(storageServiceProvider);
    final file = _file;
    final out = storage.tempPath('${file.baseName}_cropped.pdf');
    await engine.crop(
      file.path,
      out,
      left: _left,
      right: _right,
      top: _top,
      bottom: _bottom,
      pages: pages,
    );
    final saved = await storage.saveOutputFromPath(
      out,
      outputName(file.path, 'cropped'),
    );
    final changed = pages?.length ?? count;
    return ToolOutcome(
      files: [saved],
      message:
          'Cropped $changed page${changed == 1 ? '' : 's'} of ${file.name}. The result is ${saved.sizeLabel}.',
    );
  }
}

class _MarginSlider extends StatelessWidget {
  const _MarginSlider({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 50,
          child: Text(
            label,
            style: context.texts.bodySmall?.copyWith(fontSize: 12.5),
          ),
        ),
        Expanded(
          child: Slider(
            value: value.clamp(0.0, 0.4),
            min: 0.0,
            max: 0.4,
            divisions: 40,
            label: '${(value * 100).round()}%',
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 42,
          child: Text(
            '${(value * 100).round()}%',
            textAlign: TextAlign.right,
            style: context.texts.titleSmall?.copyWith(fontSize: 12.5),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Sign PDF
// ---------------------------------------------------------------------------

class _SigImage {
  const _SigImage({
    required this.bytes,
    required this.width,
    required this.height,
  });

  final Uint8List bytes;
  final int width;
  final int height;
}

class _SignaturePadPainter extends CustomPainter {
  _SignaturePadPainter({required this.strokes, required this.color});

  final List<List<Offset>> strokes;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    for (final stroke in strokes) {
      if (stroke.isEmpty) continue;
      final first = stroke.first;
      final path = Path()
        ..moveTo(first.dx * size.width, first.dy * size.height);
      if (stroke.length == 1) {
        path.lineTo(first.dx * size.width + 0.6, first.dy * size.height + 0.6);
      } else {
        for (final p in stroke.skip(1)) {
          path.lineTo(p.dx * size.width, p.dy * size.height);
        }
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SignaturePadPainter oldDelegate) => true;
}

class SignPdfPanel extends ConsumerStatefulWidget {
  const SignPdfPanel({super.key, required this.files, required this.execute});

  final List<AppFile> files;
  final ToolExecute execute;

  @override
  ConsumerState<SignPdfPanel> createState() => _SignPdfPanelState();
}

class _SignPdfPanelState extends ConsumerState<SignPdfPanel> {
  bool _loading = true;
  String? _error;
  int _pageCount = 0;
  List<PageSize> _pageSizes = const [];
  int _page = 1;

  final Map<int, Uint8List?> _pagePreviews = {};
  bool _previewLoading = false;

  String _sourceMode = 'draw';
  final List<List<Offset>> _strokes = [];
  final _typedCtrl = TextEditingController();
  String _inkColor = '#1B1D22';
  _SigImage? _sig;

  double _wFrac = 0.30;
  double _xFrac = 0.60;
  double _yFrac = 0.75;

  AppFile get _file => widget.files.first;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _typedCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final info = await ref.read(pdfEngineProvider).info(_file.path);
      if (!mounted) return;
      if (info.locked) {
        setState(() {
          _loading = false;
          _error =
              'This PDF is password protected. Unlock it first, then add your signature.';
        });
        return;
      }
      setState(() {
        _pageCount = info.pages;
        _pageSizes = info.pageSizes;
        _page = 1;
        _loading = false;
      });
      await _loadPreview(1);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not read this PDF: $e';
      });
    }
  }

  Future<void> _loadPreview(int page) async {
    if (_pagePreviews.containsKey(page)) return;
    setState(() => _previewLoading = true);
    try {
      final bytes = await const PdfThumbnailService().renderSinglePage(
        _file.path,
        page,
        targetWidth: 620,
      );
      if (!mounted) return;
      setState(() {
        _pagePreviews[page] = bytes;
        _previewLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _pagePreviews[page] = null;
        _previewLoading = false;
      });
    }
  }

  double get _pageAspect {
    if (_pageSizes.isEmpty) return 0.707;
    final idx = (_page - 1).clamp(0, _pageSizes.length - 1);
    return _renderedAspect(_pageSizes[idx]);
  }

  double _hFracFor(_SigImage sig) {
    if (sig.width <= 0 || sig.height <= 0) return _wFrac * 0.4;
    final aspect = _pageAspect; // width / height
    return (_wFrac / aspect * (sig.height / sig.width)).clamp(0.015, 0.9);
  }

  void _applyNewSignature(_SigImage sig) {
    setState(() {
      _sig = sig;
      _wFrac = 0.30;
      final h = _hFracFor(sig);
      _xFrac = 0.62.clamp(0.0, 1.0 - _wFrac);
      _yFrac = (0.84 - h).clamp(0.02, 1.0 - h);
    });
  }

  void _clampPlacement() {
    final sig = _sig;
    final h = sig == null ? 0.1 : _hFracFor(sig);
    _xFrac = _xFrac.clamp(0.0, 1.0 - _wFrac);
    _yFrac = _yFrac.clamp(0.0, 1.0 - h);
  }

  Future<void> _useDrawnSignature() async {
    if (_strokes.isEmpty) {
      showAppSnack(
        context,
        'Draw your signature in the box first.',
        error: true,
      );
      return;
    }
    const w = 720;
    const h = 260;
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final paint = Paint()
      ..color = parseHexColor(_inkColor)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    for (final stroke in _strokes) {
      if (stroke.isEmpty) continue;
      final first = stroke.first;
      final path = Path()..moveTo(first.dx * w, first.dy * h);
      if (stroke.length == 1) {
        path.lineTo(first.dx * w + 1, first.dy * h + 1);
      } else {
        for (final p in stroke.skip(1)) {
          path.lineTo(p.dx * w, p.dy * h);
        }
      }
      canvas.drawPath(path, paint);
    }
    final picture = recorder.endRecording();
    final image = await picture.toImage(w, h);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture.dispose();
    if (!mounted) return;
    final bytes = data?.buffer.asUint8List();
    if (bytes == null || bytes.isEmpty) {
      showAppSnack(
        context,
        'Could not create the signature image.',
        error: true,
      );
      return;
    }
    _applyNewSignature(_SigImage(bytes: bytes, width: w, height: h));
    showAppSnack(
      context,
      'Signature created. Drag it on the page preview to position it.',
      success: true,
    );
  }

  Future<void> _generateTypedSignature() async {
    final text = _typedCtrl.text.trim();
    if (text.isEmpty) {
      showAppSnack(context, 'Type your name or initials first.', error: true);
      return;
    }
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 92,
          fontWeight: FontWeight.w600,
          fontStyle: FontStyle.italic,
          letterSpacing: 0.5,
          color: parseHexColor(_inkColor),
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    const pad = 26.0;
    final w = (tp.width + pad * 2).ceil().clamp(120, 2000);
    final h = (tp.height + pad * 2).ceil().clamp(80, 600);
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    tp.paint(canvas, const Offset(pad, pad));
    final picture = recorder.endRecording();
    final image = await picture.toImage(w, h);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture.dispose();
    if (!mounted) return;
    final bytes = data?.buffer.asUint8List();
    if (bytes == null || bytes.isEmpty) {
      showAppSnack(
        context,
        'Could not create the typed signature.',
        error: true,
      );
      return;
    }
    _applyNewSignature(_SigImage(bytes: bytes, width: w, height: h));
    showAppSnack(
      context,
      'Typed signature ready. Drag it on the page preview.',
      success: true,
    );
  }

  void _selectPage(int page) {
    final next = page.clamp(1, _pageCount);
    if (next == _page) return;
    setState(() {
      _page = next;
      _clampPlacement();
    });
    _loadPreview(next);
  }

  Widget _buildPlacementPreview(BuildContext context) {
    final c = context.colors;
    final aspect = _pageAspect;
    final preview = _pagePreviews[_page];
    final sig = _sig;
    final hFrac = sig == null ? 0.1 : _hFracFor(sig);
    return SizedBox(
      height: 310,
      child: Center(
        child: AspectRatio(
          aspectRatio: aspect,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: c.border),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final w = constraints.maxWidth;
                final h = constraints.maxHeight;
                return Stack(
                  children: [
                    Positioned.fill(
                      child: preview != null
                          ? Image.memory(
                              preview,
                              fit: BoxFit.fill,
                              gaplessPlayback: true,
                            )
                          : Container(
                              color: Colors.white,
                              alignment: Alignment.center,
                              child: _previewLoading
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.4,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.description_outlined,
                                      color: Colors.black26,
                                      size: 42,
                                    ),
                            ),
                    ),
                    if (sig != null)
                      Positioned(
                        left: _xFrac * w,
                        top: _yFrac * h,
                        width: _wFrac * w,
                        height: hFrac * h,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onPanUpdate: (details) {
                            setState(() {
                              _xFrac = (_xFrac + details.delta.dx / w).clamp(
                                0.0,
                                1.0 - _wFrac,
                              );
                              _yFrac = (_yFrac + details.delta.dy / h).clamp(
                                0.0,
                                1.0 - hFrac,
                              );
                            });
                          },
                          child: Container(
                            decoration: BoxDecoration(
                              color: c.primary.withValues(alpha: 0.05),
                              border: Border.all(color: c.primary, width: 1.5),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Image.memory(
                              sig.bytes,
                              fit: BoxFit.fill,
                              gaplessPlayback: true,
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (_loading) {
      return const ToolPanelScaffold(
        actionLabel: 'Sign PDF',
        onAction: null,
        children: [
          SizedBox(
            height: 320,
            child: ProgressOverlay(
              title: 'Opening document',
              subtitle: 'Preparing the signature workspace...',
            ),
          ),
        ],
      );
    }
    if (_error != null) {
      return ToolPanelScaffold(
        actionLabel: 'Sign PDF',
        onAction: null,
        children: [
          ToolInfoBox(
            message: _error!,
            icon: Icons.lock_outline_rounded,
            accent: c.danger,
          ),
        ],
      );
    }

    final sig = _sig;
    final hFrac = sig == null ? 0.1 : _hFracFor(sig);
    final ink = parseHexColor(_inkColor);

    return ToolPanelScaffold(
      actionLabel: 'Sign page $_page',
      actionIcon: Icons.draw_rounded,
      footerNote: sig == null
          ? 'Create a signature first, then place it on the document.'
          : 'Drag the signature box on the preview to position it. Page $_page of $_pageCount.',
      onAction: sig == null ? null : () => widget.execute(_run),
      children: [
        ToolInfoBox(
          message:
              'Your signature is drawn or typed on this device and stamped onto the chosen page. The rest of the PDF is preserved.',
          icon: Icons.draw_rounded,
        ),
        OptionSection(
          title: 'Create signature',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              OptionSegmented<String>(
                value: _sourceMode,
                onChanged: (v) => setState(() => _sourceMode = v),
                options: const [
                  (value: 'draw', label: 'Draw'),
                  (value: 'type', label: 'Type'),
                ],
              ),
              const SizedBox(height: 12),
              if (_sourceMode == 'draw') ...[
                LayoutBuilder(
                  builder: (context, constraints) {
                    final padSize = Size(constraints.maxWidth, 160);
                    Offset norm(Offset p) => Offset(
                      (p.dx / padSize.width).clamp(0.0, 1.0),
                      (p.dy / padSize.height).clamp(0.0, 1.0),
                    );
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onPanStart: (details) {
                        setState(() {
                          _strokes.add([norm(details.localPosition)]);
                        });
                      },
                      onPanUpdate: (details) {
                        if (_strokes.isEmpty) return;
                        setState(() {
                          _strokes.last.add(norm(details.localPosition));
                        });
                      },
                      child: Container(
                        height: 160,
                        decoration: BoxDecoration(
                          color: c.surfaceAlt,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: c.border),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: CustomPaint(
                                painter: _SignaturePadPainter(
                                  strokes: _strokes,
                                  color: ink,
                                ),
                              ),
                            ),
                            if (_strokes.isEmpty)
                              Center(
                                child: Text(
                                  'Sign here with your finger',
                                  style: context.texts.bodySmall?.copyWith(
                                    color: c.textTertiary,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: _strokes.isEmpty
                          ? null
                          : () => setState(() {
                              _strokes.removeLast();
                            }),
                      icon: const Icon(Icons.undo_rounded, size: 18),
                      label: const Text('Undo'),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _strokes.isEmpty
                          ? null
                          : () => setState(() => _strokes.clear()),
                      icon: const Icon(Icons.clear_rounded, size: 18),
                      label: const Text('Clear'),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        foregroundColor: c.textSecondary,
                      ),
                    ),
                    const Spacer(),
                    FilledButton(
                      onPressed: _useDrawnSignature,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 38),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        textStyle: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      child: const Text('Use signature'),
                    ),
                  ],
                ),
              ] else ...[
                TextField(
                  controller: _typedCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Type your name',
                    hintText: 'e.g. Alex Morgan',
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Rendered in a slanted script-style font.',
                        style: context.texts.bodySmall?.copyWith(
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                    FilledButton(
                      onPressed: _typedCtrl.text.trim().isEmpty
                          ? null
                          : _generateTypedSignature,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 38),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        textStyle: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      child: const Text('Use signature'),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              Text('Ink color', style: context.texts.labelMedium),
              const SizedBox(height: 8),
              ColorSwatchPicker(
                value: _inkColor,
                onChanged: (v) => setState(() => _inkColor = v),
              ),
              if (sig != null) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(
                      Icons.check_circle_rounded,
                      color: c.success,
                      size: 18,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Signature ready (${sig.width} x ${sig.height} px)',
                        style: context.texts.bodySmall?.copyWith(
                          color: c.success,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        OptionSection(
          title: 'Placement',
          subtitle: 'Choose the page and adjust the signature size',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: _page > 1 ? () => _selectPage(_page - 1) : null,
                    icon: const Icon(Icons.chevron_left_rounded),
                    tooltip: 'Previous page',
                  ),
                  Expanded(
                    child: Center(
                      child: Text(
                        'Page $_page of $_pageCount',
                        style: context.texts.titleSmall,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _page < _pageCount
                        ? () => _selectPage(_page + 1)
                        : null,
                    icon: const Icon(Icons.chevron_right_rounded),
                    tooltip: 'Next page',
                  ),
                ],
              ),
              const SizedBox(height: 4),
              if (sig == null)
                SizedBox(
                  height: 220,
                  child: Center(
                    child: _pagePreviews[_page] != null
                        ? AspectRatio(
                            aspectRatio: _pageAspect,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.memory(
                                _pagePreviews[_page]!,
                                fit: BoxFit.fill,
                                opacity: const AlwaysStoppedAnimation(0.65),
                              ),
                            ),
                          )
                        : _previewLoading
                        ? const CircularProgressIndicator()
                        : Icon(
                            Icons.description_outlined,
                            size: 42,
                            color: c.textTertiary,
                          ),
                  ),
                )
              else
                _buildPlacementPreview(context),
              const SizedBox(height: 12),
              Row(
                children: [
                  Text('Signature size', style: context.texts.labelMedium),
                  const Spacer(),
                  Text(
                    '${(_wFrac * 100).round()}% of page width',
                    style: context.texts.titleSmall?.copyWith(fontSize: 12.5),
                  ),
                ],
              ),
              Slider(
                value: _wFrac.clamp(0.08, 0.75),
                min: 0.08,
                max: 0.75,
                divisions: 67,
                label: '${(_wFrac * 100).round()}%',
                onChanged: (v) {
                  setState(() {
                    _wFrac = v;
                    _clampPlacement();
                  });
                },
              ),
              Text(
                sig == null
                    ? 'Create a signature above to enable placement.'
                    : 'Drag the outlined signature box to move it. Position: ${(_xFrac * 100).round()}% from left, ${(_yFrac * 100).round()}% from top (height ${(hFrac * 100).round()}%).',
                style: context.texts.bodySmall?.copyWith(
                  fontSize: 11.5,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<ToolOutcome> _run() async {
    final sig = _sig;
    if (sig == null) {
      throw ToolInputException('Create a signature first.');
    }
    final engine = ref.read(pdfEngineProvider);
    final storage = ref.read(storageServiceProvider);
    final file = _file;
    final sigPath = storage.tempPath('signature.png');
    await File(sigPath).writeAsBytes(sig.bytes, flush: true);
    final out = storage.tempPath('${file.baseName}_signed.pdf');
    final hFrac = _hFracFor(sig);
    final page = _page;
    await engine.stampSignature(
      file.path,
      out,
      imagePath: sigPath,
      page: page,
      x: _xFrac,
      y: _yFrac,
      width: _wFrac,
      height: hFrac,
    );
    final saved = await storage.saveOutputFromPath(
      out,
      outputName(file.path, 'signed'),
    );
    return ToolOutcome(
      files: [saved],
      message:
          'Placed your signature on page $page of ${saved.name} (${saved.sizeLabel}).',
    );
  }
}

// ---------------------------------------------------------------------------
// Edit PDF (text overlays)
// ---------------------------------------------------------------------------

class _TextAnnotation {
  _TextAnnotation({
    required this.id,
    required this.page,
    required this.text,
    required this.x,
    required this.y,
    required this.width,
    required this.fontSize,
    required this.bold,
    required this.italic,
    required this.color,
  });

  final int id;
  final int page;
  String text;
  double x;
  double y;
  double width;
  double fontSize;
  bool bold;
  bool italic;
  String color;
}

class EditPdfPanel extends ConsumerStatefulWidget {
  const EditPdfPanel({super.key, required this.files, required this.execute});

  final List<AppFile> files;
  final ToolExecute execute;

  @override
  ConsumerState<EditPdfPanel> createState() => _EditPdfPanelState();
}

class _EditPdfPanelState extends ConsumerState<EditPdfPanel> {
  bool _loading = true;
  String? _error;
  int _pageCount = 0;
  List<PageSize> _pageSizes = const [];
  int _page = 1;
  final Map<int, Uint8List?> _pagePreviews = {};
  bool _previewLoading = false;

  final List<_TextAnnotation> _annotations = [];
  int _nextId = 1;
  int? _selectedId;
  final _textCtrl = TextEditingController();

  AppFile get _file => widget.files.first;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final info = await ref.read(pdfEngineProvider).info(_file.path);
      if (!mounted) return;
      if (info.locked) {
        setState(() {
          _loading = false;
          _error =
              'This PDF is password protected. Unlock it first, then add text to its pages.';
        });
        return;
      }
      setState(() {
        _pageCount = info.pages;
        _pageSizes = info.pageSizes;
        _page = 1;
        _loading = false;
      });
      await _loadPreview(1);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not read this PDF: $e';
      });
    }
  }

  Future<void> _loadPreview(int page) async {
    if (_pagePreviews.containsKey(page)) return;
    setState(() => _previewLoading = true);
    try {
      final bytes = await const PdfThumbnailService().renderSinglePage(
        _file.path,
        page,
        targetWidth: 620,
      );
      if (!mounted) return;
      setState(() {
        _pagePreviews[page] = bytes;
        _previewLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _pagePreviews[page] = null;
        _previewLoading = false;
      });
    }
  }

  double get _pageAspect {
    if (_pageSizes.isEmpty) return 0.707;
    final idx = (_page - 1).clamp(0, _pageSizes.length - 1);
    return _renderedAspect(_pageSizes[idx]);
  }

  double get _pageWidthPts {
    if (_pageSizes.isEmpty) return 595;
    final idx = (_page - 1).clamp(0, _pageSizes.length - 1);
    return _renderedWidthPts(_pageSizes[idx]);
  }

  _TextAnnotation? get _selected {
    final id = _selectedId;
    if (id == null) return null;
    for (final a in _annotations) {
      if (a.id == id) return a;
    }
    return null;
  }

  List<_TextAnnotation> get _pageAnnotations =>
      _annotations.where((a) => a.page == _page).toList();

  int get _pagesWithAnnotations =>
      _annotations.map((a) => a.page).toSet().length;

  void _selectAnnotation(_TextAnnotation a) {
    setState(() {
      _selectedId = a.id;
      _textCtrl.text = a.text;
      _textCtrl.selection = TextSelection.collapsed(
        offset: _textCtrl.text.length,
      );
    });
  }

  void _addAnnotation() {
    final a = _TextAnnotation(
      id: _nextId++,
      page: _page,
      text: 'New text',
      x: 0.15,
      y: (0.22 + (_pageAnnotations.length * 0.08)).clamp(0.05, 0.85),
      width: 0.55,
      fontSize: 18,
      bold: false,
      italic: false,
      color: '#1B1D22',
    );
    setState(() {
      _annotations.add(a);
      _selectedId = a.id;
      _textCtrl.text = a.text;
      _textCtrl.selection = TextSelection.collapsed(
        offset: _textCtrl.text.length,
      );
    });
  }

  void _deleteSelected() {
    final id = _selectedId;
    if (id == null) return;
    setState(() {
      _annotations.removeWhere((a) => a.id == id);
      _selectedId = null;
      _textCtrl.clear();
    });
  }

  void _selectPage(int page) {
    final next = page.clamp(1, _pageCount);
    if (next == _page) return;
    setState(() {
      _page = next;
      _selectedId = null;
      _textCtrl.clear();
    });
    _loadPreview(next);
  }

  Widget _buildPagePreview(BuildContext context) {
    final c = context.colors;
    final aspect = _pageAspect;
    final preview = _pagePreviews[_page];
    final annotations = _pageAnnotations;
    final scaleBase = _pageWidthPts;
    return SizedBox(
      height: 320,
      child: Center(
        child: AspectRatio(
          aspectRatio: aspect,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: c.border),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final w = constraints.maxWidth;
                final h = constraints.maxHeight;
                final scale = w / scaleBase;
                return Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    Positioned.fill(
                      child: preview != null
                          ? Image.memory(
                              preview,
                              fit: BoxFit.fill,
                              gaplessPlayback: true,
                            )
                          : Container(
                              color: Colors.white,
                              alignment: Alignment.center,
                              child: _previewLoading
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.4,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.description_outlined,
                                      color: Colors.black26,
                                      size: 42,
                                    ),
                            ),
                    ),
                    for (final a in annotations)
                      Positioned(
                        left: a.x * w,
                        top: a.y * h,
                        width: a.width * w,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _selectAnnotation(a),
                          onPanStart: (_) => _selectAnnotation(a),
                          onPanUpdate: (details) {
                            setState(() {
                              a.x = (a.x + details.delta.dx / w).clamp(
                                0.0,
                                1.0 - a.width,
                              );
                              a.y = (a.y + details.delta.dy / h).clamp(
                                0.0,
                                0.96,
                              );
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 3,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: _selectedId == a.id
                                  ? c.primary.withValues(alpha: 0.10)
                                  : Colors.transparent,
                              border: Border.all(
                                color: _selectedId == a.id
                                    ? c.primary
                                    : Colors.transparent,
                                width: 1.4,
                              ),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              a.text.isEmpty ? ' ' : a.text,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: (a.fontSize * scale).clamp(5.0, 40.0),
                                fontWeight: a.bold
                                    ? FontWeight.w700
                                    : FontWeight.w400,
                                fontStyle: a.italic
                                    ? FontStyle.italic
                                    : FontStyle.normal,
                                color: parseHexColor(a.color),
                                height: 1.2,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (_loading) {
      return const ToolPanelScaffold(
        actionLabel: 'Apply changes',
        onAction: null,
        children: [
          SizedBox(
            height: 320,
            child: ProgressOverlay(
              title: 'Opening document',
              subtitle: 'Preparing the editor...',
            ),
          ),
        ],
      );
    }
    if (_error != null) {
      return ToolPanelScaffold(
        actionLabel: 'Apply changes',
        onAction: null,
        children: [
          ToolInfoBox(
            message: _error!,
            icon: Icons.lock_outline_rounded,
            accent: c.danger,
          ),
        ],
      );
    }

    final selected = _selected;
    final pageAnnotations = _pageAnnotations;

    return ToolPanelScaffold(
      actionLabel: 'Apply changes',
      actionIcon: Icons.check_rounded,
      footerNote: _annotations.isEmpty
          ? 'Add text to a page, then apply the changes.'
          : '${_annotations.length} text box${_annotations.length == 1 ? '' : 'es'} on $_pagesWithAnnotations page${_pagesWithAnnotations == 1 ? '' : 's'}',
      onAction: () => widget.execute(_run),
      children: [
        const ToolInfoBox(
          message:
              'Tap "Add text", then drag each text box on the page preview. Text boxes are drawn on top of the original page; the existing PDF content is left untouched.',
          icon: Icons.edit_note_rounded,
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: [
              IconButton(
                onPressed: _page > 1 ? () => _selectPage(_page - 1) : null,
                icon: const Icon(Icons.chevron_left_rounded),
                tooltip: 'Previous page',
              ),
              Expanded(
                child: Center(
                  child: Text(
                    'Page $_page of $_pageCount',
                    style: context.texts.titleSmall,
                  ),
                ),
              ),
              IconButton(
                onPressed: _page < _pageCount
                    ? () => _selectPage(_page + 1)
                    : null,
                icon: const Icon(Icons.chevron_right_rounded),
                tooltip: 'Next page',
              ),
              const SizedBox(width: 4),
              TextButton.icon(
                onPressed: _addAnnotation,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add text'),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
              ),
            ],
          ),
        ),
        _buildPagePreview(context),
        const SizedBox(height: 12),
        if (pageAnnotations.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: pageAnnotations.map((a) {
                final isSelected = a.id == _selectedId;
                final label = a.text.trim().isEmpty
                    ? 'Empty text'
                    : a.text.trim();
                return ChoiceChip(
                  selected: isSelected,
                  label: Text(
                    label.length > 20 ? '${label.substring(0, 20)}...' : label,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onSelected: (_) => _selectAnnotation(a),
                );
              }).toList(),
            ),
          ),
        if (selected == null)
          ToolInfoBox(
            message: pageAnnotations.isEmpty
                ? 'This page has no text boxes yet. Tap "Add text" above to place one.'
                : 'Tap a text box on the preview or a chip above to edit its text, style and position.',
            icon: Icons.touch_app_rounded,
          )
        else
          OptionSection(
            title: 'Edit text box',
            subtitle:
                'Page ${selected.page} - drag it on the preview to move it',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _textCtrl,
                  minLines: 1,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Text',
                    hintText: 'Enter the text to add',
                  ),
                  onChanged: (v) {
                    setState(() => selected.text = v);
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text('Font size', style: context.texts.labelMedium),
                    const Spacer(),
                    Text(
                      '${selected.fontSize.round()} pt',
                      style: context.texts.titleSmall?.copyWith(fontSize: 12.5),
                    ),
                  ],
                ),
                Slider(
                  value: selected.fontSize.clamp(8.0, 72.0),
                  min: 8,
                  max: 72,
                  divisions: 32,
                  label: '${selected.fontSize.round()} pt',
                  onChanged: (v) =>
                      setState(() => selected.fontSize = v.roundToDouble()),
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    FilterChip(
                      label: const Text('Bold'),
                      selected: selected.bold,
                      onSelected: (v) => setState(() => selected.bold = v),
                    ),
                    FilterChip(
                      label: const Text('Italic'),
                      selected: selected.italic,
                      onSelected: (v) => setState(() => selected.italic = v),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text('Color', style: context.texts.labelMedium),
                const SizedBox(height: 8),
                ColorSwatchPicker(
                  value: selected.color,
                  onChanged: (v) => setState(() => selected.color = v),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text('Box width', style: context.texts.labelMedium),
                    Expanded(
                      child: Slider(
                        value: selected.width.clamp(0.15, 0.95),
                        min: 0.15,
                        max: 0.95,
                        divisions: 32,
                        label: '${(selected.width * 100).round()}%',
                        onChanged: (v) {
                          setState(() {
                            selected.width = v;
                            selected.x = selected.x.clamp(
                              0.0,
                              1.0 - selected.width,
                            );
                          });
                        },
                      ),
                    ),
                    SizedBox(
                      width: 40,
                      child: Text(
                        '${(selected.width * 100).round()}%',
                        textAlign: TextAlign.right,
                        style: context.texts.titleSmall?.copyWith(
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _deleteSelected,
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: const Text('Delete text box'),
                    style: TextButton.styleFrom(foregroundColor: c.danger),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Future<ToolOutcome> _run() async {
    if (_annotations.isEmpty) {
      throw ToolInputException(
        'Add at least one text box before applying changes.',
      );
    }
    if (_annotations.any((a) => a.text.trim().isEmpty)) {
      throw ToolInputException(
        'One of your text boxes is empty. Enter some text or delete it, then try again.',
      );
    }
    final engine = ref.read(pdfEngineProvider);
    final storage = ref.read(storageServiceProvider);
    final file = _file;
    final out = storage.tempPath('${file.baseName}_edited.pdf');
    final overlays = <Map<String, dynamic>>[
      for (final a in _annotations)
        {
          'page': a.page,
          'text': a.text,
          'fontSize': a.fontSize,
          'bold': a.bold,
          'italic': a.italic,
          'opacity': 1.0,
          'color': a.color,
          'x': a.x,
          'y': a.y,
          'width': a.width,
        },
    ];
    await engine.applyOverlays(file.path, out, overlays);
    final saved = await storage.saveOutputFromPath(
      out,
      outputName(file.path, 'edited'),
    );
    return ToolOutcome(
      files: [saved],
      message:
          'Added ${_annotations.length} text box${_annotations.length == 1 ? '' : 'es'} to ${_pagesWithAnnotations} page${_pagesWithAnnotations == 1 ? '' : 's'} of ${saved.name} (${saved.sizeLabel}).',
    );
  }
}

// ---------------------------------------------------------------------------
// Create PDF
// ---------------------------------------------------------------------------

class _PaperPreviewPainter extends CustomPainter {
  _PaperPreviewPainter({required this.pattern, required this.lineColor});

  final String pattern;
  final Color lineColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (pattern == 'Blank') return;
    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = 1;
    if (pattern == 'Lined') {
      const gap = 14.0;
      for (var y = gap; y < size.height; y += gap) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
      }
    } else if (pattern == 'Grid') {
      const gap = 14.0;
      for (var y = gap; y < size.height; y += gap) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
      }
      for (var x = gap; x < size.width; x += gap) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      }
    } else if (pattern == 'Dotted') {
      const gap = 14.0;
      final dot = Paint()..color = lineColor;
      for (var y = gap; y < size.height; y += gap) {
        for (var x = gap; x < size.width; x += gap) {
          canvas.drawCircle(Offset(x, y), 1.2, dot);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PaperPreviewPainter oldDelegate) =>
      oldDelegate.pattern != pattern || oldDelegate.lineColor != lineColor;
}

class _PaperColorPicker extends StatelessWidget {
  const _PaperColorPicker({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  static const options = [
    ('#FFFFFF', 'White'),
    ('#FFF8E7', 'Cream'),
    ('#F2F3F5', 'Light gray'),
    ('#FFE8E3', 'Peach'),
    ('#E3F0FF', 'Sky'),
    ('#E6F4E6', 'Mint'),
    ('#FFF6CC', 'Yellow'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: options.map((option) {
        final color = parseHexColor(option.$1);
        final selected = value.toUpperCase() == option.$1;
        return GestureDetector(
          onTap: () => onChanged(option.$1),
          child: Tooltip(
            message: option.$2,
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? c.primary : c.border,
                  width: selected ? 2.6 : 1.2,
                ),
              ),
              child: selected
                  ? Icon(
                      Icons.check_rounded,
                      size: 18,
                      color: color.computeLuminance() > 0.55
                          ? Colors.black87
                          : Colors.white,
                    )
                  : null,
            ),
          ),
        );
      }).toList(),
    );
  }
}

class CreatePdfPanel extends ConsumerStatefulWidget {
  const CreatePdfPanel({super.key, required this.execute});

  final ToolExecute execute;

  @override
  ConsumerState<CreatePdfPanel> createState() => _CreatePdfPanelState();
}

class _CreatePdfPanelState extends ConsumerState<CreatePdfPanel> {
  String _mode = 'text';
  final _titleCtrl = TextEditingController();
  final _contentCtrl = TextEditingController();
  bool _textLandscape = false;

  String _pageSize = 'A4';
  bool _landscape = false;
  int _pages = 1;
  String _pattern = 'Lined';
  String _paper = '#FFFFFF';

  @override
  void dispose() {
    _titleCtrl.dispose();
    _contentCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final paper = parseHexColor(_paper);
    final lineColor = paper.computeLuminance() > 0.6
        ? const Color(0xFFB8C0CC)
        : const Color(0xFF6B7280);
    final previewAspect = _landscape ? 1.414 : 0.707;

    return ToolPanelScaffold(
      actionLabel: 'Create PDF',
      actionIcon: Icons.picture_as_pdf_rounded,
      footerNote: _mode == 'text'
          ? 'Text is laid out on A4 pages with automatic page breaks.'
          : 'Creates a blank template PDF - no text is drawn on the pages.',
      onAction: () => widget.execute(_run),
      children: [
        OptionSection(
          title: 'Create from',
          child: OptionSegmented<String>(
            value: _mode,
            onChanged: (v) => setState(() => _mode = v),
            options: const [
              (value: 'text', label: 'Your text'),
              (value: 'template', label: 'Template pages'),
            ],
          ),
        ),
        if (_mode == 'text') ...[
          OptionSection(
            title: 'Document content',
            child: Column(
              children: [
                TextField(
                  controller: _titleCtrl,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Title (optional)',
                    hintText: 'Untitled document',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _contentCtrl,
                  minLines: 7,
                  maxLines: 16,
                  keyboardType: TextInputType.multiline,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Content',
                    hintText: 'Type or paste your text here...',
                    alignLabelWithHint: true,
                  ),
                ),
              ],
            ),
          ),
          OptionSection(
            title: 'Layout',
            padding: const EdgeInsets.all(10),
            child: OptionSwitchTile(
              title: 'Landscape orientation',
              subtitle: 'Uses A4 landscape pages instead of portrait',
              value: _textLandscape,
              onChanged: (v) => setState(() => _textLandscape = v),
              icon: Icons.crop_landscape_rounded,
            ),
          ),
          const ToolInfoBox(
            message:
                'The title is repeated as a page header and paragraphs are preserved with automatic page breaks. Bold, columns and images are not supported in text creation.',
            icon: Icons.notes_rounded,
          ),
        ] else ...[
          OptionSection(
            title: 'Template',
            child: OptionChips<String>(
              value: _pattern,
              onChanged: (v) => setState(() => _pattern = v),
              options: const [
                (value: 'Blank', label: 'Blank'),
                (value: 'Lined', label: 'Lined'),
                (value: 'Grid', label: 'Grid'),
                (value: 'Dotted', label: 'Dotted'),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: SizedBox(
              height: 190,
              child: Center(
                child: AspectRatio(
                  aspectRatio: previewAspect,
                  child: Container(
                    decoration: BoxDecoration(
                      color: paper,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: c.border),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.10),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: CustomPaint(
                      painter: _PaperPreviewPainter(
                        pattern: _pattern,
                        lineColor: lineColor,
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
            ),
          ),
          OptionSection(
            title: 'Page setup',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Page size', style: context.texts.labelMedium),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: ['A4', 'Letter', 'Legal'].map((size) {
                    return ChoiceChip(
                      label: Text(size),
                      selected: _pageSize == size,
                      onSelected: (_) => setState(() => _pageSize = size),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                Text('Orientation', style: context.texts.labelMedium),
                const SizedBox(height: 6),
                OptionSegmented<bool>(
                  value: _landscape,
                  onChanged: (v) => setState(() => _landscape = v),
                  options: const [
                    (value: false, label: 'Portrait'),
                    (value: true, label: 'Landscape'),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text('Number of pages', style: context.texts.labelMedium),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Remove page',
                      onPressed: _pages > 1
                          ? () => setState(() => _pages -= 1)
                          : null,
                      icon: const Icon(Icons.remove_circle_outline_rounded),
                    ),
                    SizedBox(
                      width: 34,
                      child: Text(
                        '$_pages',
                        textAlign: TextAlign.center,
                        style: context.texts.titleMedium,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Add page',
                      onPressed: _pages < 100
                          ? () => setState(() => _pages += 1)
                          : null,
                      icon: const Icon(Icons.add_circle_outline_rounded),
                    ),
                  ],
                ),
              ],
            ),
          ),
          OptionSection(
            title: 'Paper color',
            child: _PaperColorPicker(
              value: _paper,
              onChanged: (v) => setState(() => _paper = v),
            ),
          ),
          const ToolInfoBox(
            message:
                'Pages are created as vector PDF drawings, so lines and dots stay sharp at any zoom level. Up to 100 pages per document.',
            icon: Icons.grid_on_rounded,
          ),
        ],
      ],
    );
  }

  Future<ToolOutcome> _run() async {
    final docs = ref.read(documentServiceProvider);
    final storage = ref.read(storageServiceProvider);
    if (_mode == 'text') {
      if (_contentCtrl.text.trim().isEmpty) {
        throw ToolInputException('Enter some text for the document.');
      }
      final title = _titleCtrl.text.trim();
      final bytes = await docs.textToPdf(
        title: title,
        content: _contentCtrl.text,
        landscape: _textLandscape,
      );
      final saved = await storage.saveOutputBytes(
        Uint8List.fromList(bytes),
        title.isEmpty ? 'Created_document.pdf' : '$title.pdf',
      );
      final pages =
          '${_contentCtrl.text.split(RegExp(r'\n')).length} line${_contentCtrl.text.split(RegExp(r'\n')).length == 1 ? '' : 's'}';
      return ToolOutcome(
        files: [saved],
        message:
            'Created ${saved.name} from $pages of text (${saved.sizeLabel}).',
      );
    }
    final bytes = await docs.createTemplatePdf(
      pageSize: _pageSize,
      landscape: _landscape,
      pages: _pages,
      pattern: _pattern,
      pageColorHex: _paper,
    );
    final saved = await storage.saveOutputBytes(
      Uint8List.fromList(bytes),
      'Template_${_pattern}_${_pages}p.pdf',
    );
    return ToolOutcome(
      files: [saved],
      message:
          'Created ${saved.name} - $_pages $_pageSize ${_landscape ? 'landscape' : 'portrait'} page${_pages == 1 ? '' : 's'} (${saved.sizeLabel}).',
    );
  }
}
