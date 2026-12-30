import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/state/providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/models/app_file.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/file_widgets.dart';
import 'tool_models.dart';

// ---------------------------------------------------------------------------
// Shared small pieces
// ---------------------------------------------------------------------------

Widget _fileSummaryList(BuildContext context, List<AppFile> files) {
  final c = context.colors;
  return Column(
    children: [
      for (var i = 0; i < files.length; i++)
        Padding(
          padding: EdgeInsets.only(bottom: i == files.length - 1 ? 0 : 8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: c.surfaceAlt,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: c.border),
            ),
            child: Row(
              children: [
                FileThumb(file: files[i], width: 34, height: 44, radius: 6),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        files[i].name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.texts.titleSmall,
                      ),
                      Text(
                        '${files[i].typeLabel} - ${files[i].sizeLabel}',
                        style: context.texts.bodySmall?.copyWith(
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
    ],
  );
}

// ---------------------------------------------------------------------------
// Merge PDF
// ---------------------------------------------------------------------------

class MergeToolPanel extends ConsumerStatefulWidget {
  const MergeToolPanel({super.key, required this.files, required this.execute});

  final List<AppFile> files;
  final ToolExecute execute;

  @override
  ConsumerState<MergeToolPanel> createState() => _MergeToolPanelState();
}

class _MergeToolPanelState extends ConsumerState<MergeToolPanel> {
  late List<AppFile> _order;

  @override
  void initState() {
    super.initState();
    _order = [...widget.files];
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ToolPanelScaffold(
      actionLabel: 'Merge PDF',
      actionIcon: Icons.call_merge_rounded,
      footerNote:
          '${_order.length} files selected. Drag the handle to change the merge order.',
      onAction: () => widget.execute(() async {
        final engine = ref.read(pdfEngineProvider);
        final storage = ref.read(storageServiceProvider);
        final out = storage.tempPath('merged.pdf');
        await engine.merge(_order.map((f) => f.path).toList(), out);
        final saved = await storage.saveOutputFromPath(
          out,
          outputName(_order.first.path, 'merged'),
        );
        final info = await engine.info(saved.path);
        return ToolOutcome(
          files: [saved],
          message:
              'Merged ${_order.length} PDFs into 1 document - ${info.pages} page${info.pages == 1 ? '' : 's'}, ${saved.sizeLabel}.',
        );
      }),
      children: [
        const ToolInfoBox(
          message:
              'Combine several PDFs into one file. The order below is the order of pages in the merged document.',
          icon: Icons.call_merge_rounded,
        ),
        OptionSection(
          title: 'Files to merge',
          subtitle: 'Drag to reorder',
          padding: const EdgeInsets.fromLTRB(10, 12, 10, 8),
          child: ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            padding: EdgeInsets.zero,
            onReorder: (oldIndex, newIndex) {
              setState(() {
                if (newIndex > oldIndex) newIndex -= 1;
                final item = _order.removeAt(oldIndex);
                _order.insert(newIndex, item);
              });
            },
            children: [
              for (var i = 0; i < _order.length; i++)
                Padding(
                  key: ValueKey(_order[i].path),
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
                    decoration: BoxDecoration(
                      color: c.surfaceAlt,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: c.border),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: c.primarySoft.withValues(
                              alpha: context.isDark ? 0.25 : 1,
                            ),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '${i + 1}',
                            style: context.texts.labelSmall?.copyWith(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: c.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        FileThumb(
                          file: _order[i],
                          width: 34,
                          height: 44,
                          radius: 6,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _order[i].name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.texts.titleSmall,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${_order[i].typeLabel} - ${_order[i].sizeLabel}',
                                style: context.texts.bodySmall?.copyWith(
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        ReorderableDragStartListener(
                          index: i,
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Icon(
                              Icons.drag_handle_rounded,
                              color: c.textTertiary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Split PDF
// ---------------------------------------------------------------------------

class SplitToolPanel extends ConsumerStatefulWidget {
  const SplitToolPanel({super.key, required this.files, required this.execute});

  final List<AppFile> files;
  final ToolExecute execute;

  @override
  ConsumerState<SplitToolPanel> createState() => _SplitToolPanelState();
}

class _SplitToolPanelState extends ConsumerState<SplitToolPanel> {
  String _mode = 'ranges';
  int? _pageCount;
  String? _infoError;
  final _ranges = TextEditingController();
  final _every = TextEditingController(text: '2');
  final _delete = TextEditingController();
  final _extract = TextEditingController();

  AppFile get _file => widget.files.first;

  @override
  void initState() {
    super.initState();
    _loadInfo();
  }

  Future<void> _loadInfo() async {
    try {
      final info = await ref.read(pdfEngineProvider).info(_file.path);
      if (!mounted) return;
      setState(() {
        _pageCount = info.pages;
        _infoError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _infoError = e.toString());
    }
  }

  @override
  void dispose() {
    _ranges.dispose();
    _every.dispose();
    _delete.dispose();
    _extract.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final pages = _pageCount;
    return ToolPanelScaffold(
      actionLabel: switch (_mode) {
        'ranges' => 'Split PDF',
        'fixed' => 'Split PDF',
        'delete' => 'Delete pages',
        'extract' => 'Extract pages',
        _ => 'Extract all pages',
      },
      actionIcon: Icons.call_split_rounded,
      onAction: pages == null ? null : () => widget.execute(_run),
      footerNote: pages == null
          ? null
          : 'Working on ${_file.name} - $pages page${pages == 1 ? '' : 's'}',
      children: [
        if (pages != null)
          ToolInfoBox(
            message:
                'This PDF has $pages page${pages == 1 ? '' : 's'}. Page numbers start at 1.',
            icon: Icons.menu_book_rounded,
            accent: c.success,
          )
        else if (_infoError != null)
          ToolInfoBox(
            message:
                'Could not read the page count. The PDF may be password protected - unlock it first.\n$_infoError',
            icon: Icons.lock_outline_rounded,
            accent: c.danger,
          )
        else
          const ToolInfoBox(message: 'Reading document...'),
        OptionSection(
          title: 'Split mode',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              OptionChips<String>(
                value: _mode,
                onChanged: (v) => setState(() => _mode = v),
                options: const [
                  (value: 'ranges', label: 'Split by ranges'),
                  (value: 'fixed', label: 'Fixed ranges'),
                  (value: 'delete', label: 'Delete pages'),
                  (value: 'extract', label: 'Extract pages'),
                  (value: 'all', label: 'Extract all pages'),
                ],
              ),
              const SizedBox(height: 14),
              if (_mode == 'ranges') ...[
                TextField(
                  controller: _ranges,
                  decoration: const InputDecoration(
                    labelText: 'Page ranges',
                    hintText: 'e.g. 1-3, 4-6, 7',
                    helperText: 'Each range becomes its own PDF file.',
                  ),
                ),
                const SizedBox(height: 10),
                _QuickFillRow(
                  pageCount: pages,
                  onFill: (text) {
                    _ranges.text = text;
                    _ranges.selection = TextSelection.collapsed(
                      offset: text.length,
                    );
                  },
                ),
              ] else if (_mode == 'fixed') ...[
                TextField(
                  controller: _every,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Split every N pages',
                    hintText: '2',
                    helperText: 'Splits the document into chunks of N pages.',
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [1, 2, 5, 10].map((n) {
                    return ActionChip(
                      label: Text('Every $n'),
                      onPressed: () {
                        _every.text = '$n';
                        setState(() {});
                      },
                    );
                  }).toList(),
                ),
              ] else if (_mode == 'delete') ...[
                TextField(
                  controller: _delete,
                  decoration: const InputDecoration(
                    labelText: 'Pages to delete',
                    hintText: 'e.g. 2, 5-7',
                    helperText: 'The remaining pages are saved as one PDF.',
                  ),
                ),
              ] else if (_mode == 'extract') ...[
                TextField(
                  controller: _extract,
                  decoration: const InputDecoration(
                    labelText: 'Pages to extract',
                    hintText: 'e.g. 1-3, 6',
                    helperText: 'Selected pages are combined into one new PDF.',
                  ),
                ),
              ] else ...[
                Text(
                  pages == null
                      ? 'Each page will be saved as a separate PDF.'
                      : 'Each of the $pages pages will be saved as a separate single-page PDF.',
                  style: context.texts.bodySmall,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Future<ToolOutcome> _run() async {
    final engine = ref.read(pdfEngineProvider);
    final storage = ref.read(storageServiceProvider);
    final file = _file;
    final count = _pageCount;
    if (count == null) {
      throw ToolInputException(
        'Unable to read the number of pages in this PDF.',
      );
    }

    if (_mode == 'ranges' || _mode == 'all') {
      final groups = _mode == 'all'
          ? [
              for (final p in allPages(count)) [p],
            ]
          : parseRangeGroups(_ranges.text, count);
      final dir = storage.newTempDir('split');
      final outputs = await engine.splitMany(
        file.path,
        groups,
        dir.path,
        '${file.baseName}_part',
      );
      if (outputs.isEmpty) {
        throw ToolInputException(
          'No pages were produced. Check the page ranges.',
        );
      }
      final saved = <AppFile>[];
      for (var i = 0; i < outputs.length; i++) {
        final g = groups[i];
        final label = _mode == 'all'
            ? 'page_${g.first}'
            : '${g.first}-${g.last}';
        saved.add(
          await storage.saveOutputFromPath(
            outputs[i],
            '${file.baseName}_$label.pdf',
          ),
        );
      }
      return ToolOutcome(
        files: saved,
        message: _mode == 'all'
            ? 'Extracted $count page${count == 1 ? '' : 's'} as ${saved.length} separate PDF${saved.length == 1 ? '' : 's'}.'
            : 'Created ${saved.length} PDF${saved.length == 1 ? '' : 's'} from ${file.name}.',
      );
    }

    if (_mode == 'fixed') {
      final every = int.tryParse(_every.text.trim());
      if (every == null || every < 1) {
        throw ToolInputException('Enter a whole number of pages (1 or more).');
      }
      final groups = <List<int>>[];
      for (var start = 1; start <= count; start += every) {
        final end = (start + every - 1).clamp(1, count);
        groups.add([for (var p = start; p <= end; p++) p]);
      }
      if (groups.length == 1) {
        throw ToolInputException(
          'Every $every pages covers the whole document ($count pages). Choose a smaller number to split it.',
        );
      }
      final dir = storage.newTempDir('split');
      final outputs = await engine.splitMany(
        file.path,
        groups,
        dir.path,
        '${file.baseName}_part',
      );
      final saved = <AppFile>[];
      for (var i = 0; i < outputs.length; i++) {
        final g = groups[i];
        final label = g.length == 1
            ? 'page_${g.first}'
            : '${g.first}-${g.last}';
        saved.add(
          await storage.saveOutputFromPath(
            outputs[i],
            '${file.baseName}_$label.pdf',
          ),
        );
      }
      return ToolOutcome(
        files: saved,
        message:
            'Split into ${saved.length} PDF${saved.length == 1 ? '' : 's'} of up to $every pages each.',
      );
    }

    if (_mode == 'delete') {
      final toDelete = parsePageList(_delete.text, count);
      if (toDelete.length >= count) {
        throw ToolInputException(
          'You cannot delete every page in the document.',
        );
      }
      final keep = allPages(count).where((p) => !toDelete.contains(p)).toList();
      final out = storage.tempPath('${file.baseName}_pages_removed.pdf');
      await engine.extractPages(file.path, keep, out);
      final saved = await storage.saveOutputFromPath(
        out,
        outputName(file.path, 'pages_removed'),
      );
      return ToolOutcome(
        files: [saved],
        message:
            'Removed ${toDelete.length} page${toDelete.length == 1 ? '' : 's'}. ${keep.length} page${keep.length == 1 ? '' : 's'} remain in the new PDF.',
      );
    }

    // extract
    final extract = parsePageList(_extract.text, count);
    final out = storage.tempPath('${file.baseName}_extracted.pdf');
    await engine.extractPages(file.path, extract, out);
    final saved = await storage.saveOutputFromPath(
      out,
      outputName(file.path, 'extracted'),
    );
    return ToolOutcome(
      files: [saved],
      message:
          'Extracted ${extract.length} page${extract.length == 1 ? '' : 's'} into ${saved.name}.',
    );
  }
}

class _QuickFillRow extends StatelessWidget {
  const _QuickFillRow({required this.pageCount, required this.onFill});
  final int? pageCount;
  final ValueChanged<String> onFill;

  @override
  Widget build(BuildContext context) {
    final count = pageCount;
    if (count == null || count < 2) return const SizedBox.shrink();
    final half = count ~/ 2;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ActionChip(
          label: const Text('First half'),
          onPressed: () => onFill('1-$half, ${half + 1}-$count'),
        ),
        ActionChip(
          label: const Text('One per page'),
          onPressed: () =>
              onFill([for (var i = 1; i <= count; i++) '$i'].join(', ')),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Compress PDF
// ---------------------------------------------------------------------------

class CompressToolPanel extends ConsumerStatefulWidget {
  const CompressToolPanel({
    super.key,
    required this.files,
    required this.execute,
  });

  final List<AppFile> files;
  final ToolExecute execute;

  @override
  ConsumerState<CompressToolPanel> createState() => _CompressToolPanelState();
}

class _CompressToolPanelState extends ConsumerState<CompressToolPanel> {
  String _level = 'recommended';

  @override
  Widget build(BuildContext context) {
    final file = widget.files.first;
    return ToolPanelScaffold(
      actionLabel: 'Compress PDF',
      actionIcon: Icons.compress_rounded,
      onAction: () => widget.execute(() async {
        final engine = ref.read(pdfEngineProvider);
        final storage = ref.read(storageServiceProvider);
        final out = storage.tempPath('${file.baseName}_compressed.pdf');
        final result = await engine.compress(file.path, out, _level);
        final saved = await storage.saveOutputFromPath(
          out,
          outputName(file.path, 'compressed'),
        );
        final orig = result.originalBytes;
        final output = result.outputBytes;
        String message;
        if (orig > 0 && output < orig) {
          final pct = ((1 - output / orig) * 100).round();
          message =
              'Reduced from ${formatBytes(orig)} to ${formatBytes(output)} ($pct% smaller).';
        } else {
          message =
              'Saved compressed copy (${saved.sizeLabel}). The original was ${formatBytes(orig)} - this file was already well optimized.';
        }
        return ToolOutcome(files: [saved], message: message);
      }),
      children: [
        ToolInfoBox(
          message:
              'Selected file: ${file.name} (${file.sizeLabel}). Compression re-encodes every page as a JPEG image, so selectable text is flattened in the output.',
          icon: Icons.compress_rounded,
        ),
        OptionSection(
          title: 'Compression level',
          child: Column(
            children: [
              OptionRadioTile(
                title: 'Extreme',
                subtitle:
                    'Smallest file (72 DPI, lower JPEG quality). Best for scans and image-heavy PDFs.',
                selected: _level == 'extreme',
                onTap: () => setState(() => _level = 'extreme'),
              ),
              OptionRadioTile(
                title: 'Recommended',
                subtitle: 'Balanced quality and size (110 DPI JPEG).',
                badge: 'Best balance',
                selected: _level == 'recommended',
                onTap: () => setState(() => _level = 'recommended'),
              ),
              OptionRadioTile(
                title: 'Low',
                subtitle:
                    'Higher quality (150 DPI JPEG). Smaller savings, good for printing.',
                selected: _level == 'low',
                onTap: () => setState(() => _level = 'low'),
              ),
            ],
          ),
        ),
        const ToolInfoBox(
          message:
              'Because pages are rasterized, vector text and links are not kept in the compressed file. Keep the original if you need searchable or editable text.',
          icon: Icons.warning_amber_rounded,
          accent: Color(0xFFD98A00),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// PDF to JPG
// ---------------------------------------------------------------------------

class PdfToJpgPanel extends ConsumerStatefulWidget {
  const PdfToJpgPanel({super.key, required this.files, required this.execute});

  final List<AppFile> files;
  final ToolExecute execute;

  @override
  ConsumerState<PdfToJpgPanel> createState() => _PdfToJpgPanelState();
}

class _PdfToJpgPanelState extends ConsumerState<PdfToJpgPanel> {
  String _quality = 'medium';
  int? _pageCount;
  String? _infoError;
  final _pages = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadInfo();
  }

  Future<void> _loadInfo() async {
    try {
      final info = await ref
          .read(pdfEngineProvider)
          .info(widget.files.first.path);
      if (!mounted) return;
      setState(() => _pageCount = info.pages);
    } catch (e) {
      if (!mounted) return;
      setState(() => _infoError = e.toString());
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final file = widget.files.first;
    return ToolPanelScaffold(
      actionLabel: 'Convert to JPG',
      actionIcon: Icons.image_rounded,
      onAction: _pageCount == null ? null : () => widget.execute(_run),
      footerNote: _pageCount == null
          ? null
          : 'Each page is saved as a separate JPG in Processed files.',
      children: [
        if (_pageCount != null)
          ToolInfoBox(
            message:
                '${file.name} has $_pageCount page${_pageCount == 1 ? '' : 's'}.',
            icon: Icons.menu_book_rounded,
            accent: c.success,
          )
        else if (_infoError != null)
          ToolInfoBox(
            message: 'Could not read this PDF: $_infoError',
            icon: Icons.error_outline_rounded,
            accent: c.danger,
          )
        else
          const ToolInfoBox(message: 'Reading document...'),
        OptionSection(
          title: 'Image quality',
          child: OptionSegmented<String>(
            value: _quality,
            onChanged: (v) => setState(() => _quality = v),
            options: const [
              (value: 'medium', label: 'Medium - 150 DPI'),
              (value: 'high', label: 'High - 300 DPI'),
            ],
          ),
        ),
        const OptionSection(
          title: 'Extract images',
          child: ToolInfoBox(
            message:
                'Original embedded-image extraction is not available in this build. Pages are rendered to JPG images instead.',
            icon: Icons.info_outline_rounded,
          ),
        ),
        OptionSection(
          title: 'Pages',
          subtitle: 'Leave empty to convert every page',
          child: TextField(
            controller: _pages,
            enabled: _pageCount != null,
            decoration: InputDecoration(
              hintText: _pageCount == null
                  ? 'Reading pages...'
                  : 'All pages (e.g. 1-3, 5)',
            ),
          ),
        ),
      ],
    );
  }

  Future<ToolOutcome> _run() async {
    final engine = ref.read(pdfEngineProvider);
    final storage = ref.read(storageServiceProvider);
    final file = widget.files.first;
    final count = _pageCount;
    if (count == null) {
      throw ToolInputException(
        'Unable to read the number of pages in this PDF.',
      );
    }
    final selectedPages = _pages.text.trim().isEmpty
        ? null
        : parsePageList(_pages.text, count);
    final dpi = _quality == 'high' ? 300 : 150;
    final quality = _quality == 'high' ? 0.94 : 0.88;
    final dir = storage.newTempDir('pdf_to_jpg');
    final outputs = await engine.renderPages(
      file.path,
      dir.path,
      dpi: dpi,
      format: 'jpg',
      quality: quality,
      pages: selectedPages,
      baseName: file.baseName,
    );
    if (outputs.isEmpty) {
      throw ToolInputException('No pages could be rendered from this PDF.');
    }
    final saved = <AppFile>[];
    final chosen = selectedPages ?? allPages(count);
    for (var i = 0; i < outputs.length; i++) {
      final pageNumber = i < chosen.length ? chosen[i] : i + 1;
      saved.add(
        await storage.saveOutputFromPath(
          outputs[i],
          '${file.baseName}_page_${pageNumber.toString().padLeft(2, '0')}.jpg',
        ),
      );
    }
    return ToolOutcome(
      files: saved,
      message:
          'Converted ${saved.length} page${saved.length == 1 ? '' : 's'} to JPG at $dpi DPI.',
    );
  }
}

// ---------------------------------------------------------------------------
// Image to PDF
// ---------------------------------------------------------------------------

class ImageToPdfPanel extends ConsumerStatefulWidget {
  const ImageToPdfPanel({
    super.key,
    required this.files,
    required this.execute,
  });

  final List<AppFile> files;
  final ToolExecute execute;

  @override
  ConsumerState<ImageToPdfPanel> createState() => _ImageToPdfPanelState();
}

class _ImageToPdfPanelState extends ConsumerState<ImageToPdfPanel> {
  late List<AppFile> _order;
  String _pageSize = 'A4';
  bool _landscape = false;
  String _margin = 'Small';

  @override
  void initState() {
    super.initState();
    _order = [...widget.files];
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fit = _pageSize == 'Fit to image';
    return ToolPanelScaffold(
      actionLabel:
          'Convert to PDF (${_order.length} image${_order.length == 1 ? '' : 's'})',
      actionIcon: Icons.picture_as_pdf_rounded,
      onAction: () => widget.execute(() async {
        final docs = ref.read(documentServiceProvider);
        final storage = ref.read(storageServiceProvider);
        final bytes = await docs.imagesToPdf(
          _order.map((f) => f.path).toList(),
          pageSize: _pageSize,
          landscape: _landscape,
          margin: _margin,
        );
        final saved = await storage.saveOutputBytes(
          bytes,
          '${_order.first.baseName}_images.pdf',
        );
        return ToolOutcome(
          files: [saved],
          message:
              '${_order.length} image${_order.length == 1 ? '' : 's'} converted to PDF (${saved.sizeLabel}).',
        );
      }),
      children: [
        OptionSection(
          title: 'Images to include',
          subtitle: _order.length > 1 ? 'Drag to reorder pages' : null,
          padding: const EdgeInsets.fromLTRB(10, 12, 10, 8),
          child: ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            padding: EdgeInsets.zero,
            onReorder: (oldIndex, newIndex) {
              setState(() {
                if (newIndex > oldIndex) newIndex -= 1;
                final item = _order.removeAt(oldIndex);
                _order.insert(newIndex, item);
              });
            },
            children: [
              for (var i = 0; i < _order.length; i++)
                Padding(
                  key: ValueKey(_order[i].path),
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
                    decoration: BoxDecoration(
                      color: c.surfaceAlt,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: c.border),
                    ),
                    child: Row(
                      children: [
                        Text(
                          '${i + 1}.',
                          style: context.texts.labelSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: c.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        FileThumb(
                          file: _order[i],
                          width: 36,
                          height: 36,
                          radius: 6,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _order[i].name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.texts.titleSmall,
                          ),
                        ),
                        ReorderableDragStartListener(
                          index: i,
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Icon(
                              Icons.drag_handle_rounded,
                              color: c.textTertiary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        OptionSection(
          title: 'Page size',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: ['A4', 'Letter', 'Legal', 'Fit to image'].map((size) {
                  final selected = _pageSize == size;
                  return ChoiceChip(
                    label: Text(size),
                    selected: selected,
                    onSelected: (_) => setState(() => _pageSize = size),
                  );
                }).toList(),
              ),
              if (!fit) ...[
                const SizedBox(height: 12),
                OptionSegmented<bool>(
                  value: _landscape,
                  onChanged: (v) => setState(() => _landscape = v),
                  options: const [
                    (value: false, label: 'Portrait'),
                    (value: true, label: 'Landscape'),
                  ],
                ),
              ],
            ],
          ),
        ),
        OptionSection(
          title: 'Margin',
          child: OptionSegmented<String>(
            value: _margin,
            onChanged: (v) => setState(() => _margin = v),
            options: const [
              (value: 'None', label: 'None'),
              (value: 'Small', label: 'Small'),
              (value: 'Big', label: 'Big'),
            ],
          ),
        ),
        const ToolInfoBox(
          message:
              'Each image is placed on its own page and scaled to fit while keeping its aspect ratio. JPG, PNG, GIF, BMP, WEBP and TIFF are supported; HEIC photos should be converted to JPG first.',
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Rotate PDF
// ---------------------------------------------------------------------------

class RotatePdfPanel extends ConsumerStatefulWidget {
  const RotatePdfPanel({super.key, required this.files, required this.execute});

  final List<AppFile> files;
  final ToolExecute execute;

  @override
  ConsumerState<RotatePdfPanel> createState() => _RotatePdfPanelState();
}

class _RotatePdfPanelState extends ConsumerState<RotatePdfPanel> {
  int _angle = 90;

  @override
  Widget build(BuildContext context) {
    return ToolPanelScaffold(
      actionLabel:
          'Rotate ${widget.files.length == 1 ? 'PDF' : '${widget.files.length} PDFs'}',
      actionIcon: Icons.rotate_right_rounded,
      onAction: () => widget.execute(() async {
        final engine = ref.read(pdfEngineProvider);
        final storage = ref.read(storageServiceProvider);
        final saved = <AppFile>[];
        for (final file in widget.files) {
          final out = storage.tempPath('${file.baseName}_rotated.pdf');
          await engine.rotate(file.path, out, allRotation: _angle);
          saved.add(
            await storage.saveOutputFromPath(
              out,
              outputName(file.path, 'rotated'),
            ),
          );
        }
        return ToolOutcome(
          files: saved,
          message:
              'Rotated ${saved.length} PDF${saved.length == 1 ? '' : 's'} by $_angle° clockwise.',
        );
      }),
      children: [
        OptionSection(
          title: 'Rotation',
          subtitle: 'Applied to every page of every selected PDF',
          child: Column(
            children: [
              OptionRadioTile(
                title: '90° clockwise',
                subtitle: 'Turn pages to the right',
                icon: Icons.rotate_90_degrees_cw_rounded,
                selected: _angle == 90,
                onTap: () => setState(() => _angle = 90),
              ),
              OptionRadioTile(
                title: '180°',
                subtitle: 'Turn pages upside down',
                icon: Icons.flip_rounded,
                selected: _angle == 180,
                onTap: () => setState(() => _angle = 180),
              ),
              OptionRadioTile(
                title: '90° counter-clockwise',
                subtitle: 'Turn pages to the left',
                icon: Icons.rotate_90_degrees_ccw_rounded,
                selected: _angle == 270,
                onTap: () => setState(() => _angle = 270),
              ),
            ],
          ),
        ),
        OptionSection(
          title: 'Selected files',
          padding: const EdgeInsets.all(12),
          child: _fileSummaryList(context, widget.files),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Repair PDF
// ---------------------------------------------------------------------------

class RepairPdfPanel extends ConsumerStatefulWidget {
  const RepairPdfPanel({super.key, required this.files, required this.execute});

  final List<AppFile> files;
  final ToolExecute execute;

  @override
  ConsumerState<RepairPdfPanel> createState() => _RepairPdfPanelState();
}

class _RepairPdfPanelState extends ConsumerState<RepairPdfPanel> {
  @override
  Widget build(BuildContext context) {
    final file = widget.files.first;
    return ToolPanelScaffold(
      actionLabel: 'Repair PDF',
      actionIcon: Icons.build_circle_rounded,
      onAction: () => widget.execute(() async {
        final engine = ref.read(pdfEngineProvider);
        final storage = ref.read(storageServiceProvider);
        final out = storage.tempPath('${file.baseName}_repaired.pdf');
        final pages = await engine.repair(file.path, out);
        final saved = await storage.saveOutputFromPath(
          out,
          outputName(file.path, 'repaired'),
        );
        return ToolOutcome(
          files: [saved],
          message:
              'Rebuilt the document structure and recovered $pages page${pages == 1 ? '' : 's'} (${saved.sizeLabel}).',
        );
      }),
      children: [
        OptionSection(
          title: 'File to repair',
          padding: const EdgeInsets.all(12),
          child: _fileSummaryList(context, [file]),
        ),
        const ToolInfoBox(
          message:
              'PDFly re-saves the document through PDFKit and CoreGraphics to rebuild broken cross-reference tables and page trees. Files that cannot be opened at all, or are password protected, cannot be repaired here.',
          icon: Icons.healing_rounded,
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Extract TXT
// ---------------------------------------------------------------------------

class ExtractTxtPanel extends ConsumerStatefulWidget {
  const ExtractTxtPanel({
    super.key,
    required this.files,
    required this.execute,
  });

  final List<AppFile> files;
  final ToolExecute execute;

  @override
  ConsumerState<ExtractTxtPanel> createState() => _ExtractTxtPanelState();
}

class _ExtractTxtPanelState extends ConsumerState<ExtractTxtPanel> {
  bool _pageMarkers = true;

  @override
  Widget build(BuildContext context) {
    final file = widget.files.first;
    return ToolPanelScaffold(
      actionLabel: 'Extract text',
      actionIcon: Icons.text_snippet_rounded,
      onAction: () => widget.execute(() async {
        final engine = ref.read(pdfEngineProvider);
        final storage = ref.read(storageServiceProvider);
        String text;
        int pages = 0;
        if (_pageMarkers) {
          final pageTexts = await engine.extractPageTexts(file.path);
          pages = pageTexts.length;
          text = [
            for (var i = 0; i < pageTexts.length; i++)
              '----- Page ${i + 1} -----\n${pageTexts[i]}',
          ].join('\n\n');
        } else {
          text = await engine.extractText(file.path);
        }
        if (text.trim().isEmpty) {
          throw ToolInputException(
            'No embedded text was found in this PDF. Scanned documents need OCR first - run OCR PDF, then extract the text.',
          );
        }
        final saved = await storage.saveOutputBytes(
          Uint8List.fromList(utf8.encode(text)),
          outputName(file.path, 'extracted', ext: 'txt'),
        );
        return ToolOutcome(
          files: [saved],
          message:
              'Extracted ${text.length} characters${pages > 0 ? ' from $pages pages' : ''} into ${saved.name}.',
        );
      }),
      children: [
        OptionSection(
          title: 'Source PDF',
          padding: const EdgeInsets.all(12),
          child: _fileSummaryList(context, [file]),
        ),
        OptionSection(
          title: 'Options',
          child: OptionSwitchTile(
            title: 'Include page markers',
            subtitle: 'Adds "----- Page N -----" headers between pages',
            value: _pageMarkers,
            onChanged: (v) => setState(() => _pageMarkers = v),
            icon: Icons.segment_rounded,
          ),
        ),
        const ToolInfoBox(
          message:
              'Extract TXT reads the text layer already stored in the PDF. It does not perform OCR, so scanned pages without a text layer come out empty.',
          icon: Icons.info_outline_rounded,
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// OCR PDF
// ---------------------------------------------------------------------------

class OcrToolPanel extends ConsumerStatefulWidget {
  const OcrToolPanel({super.key, required this.files, required this.execute});

  final List<AppFile> files;
  final ToolExecute execute;

  @override
  ConsumerState<OcrToolPanel> createState() => _OcrToolPanelState();
}

class _OcrToolPanelState extends ConsumerState<OcrToolPanel> {
  bool _searchable = true;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final settings = ref.watch(settingsProvider);
    final file = widget.files.first;
    final languages = settings.ocrLanguages;
    return ToolPanelScaffold(
      actionLabel: _searchable ? 'OCR PDF' : 'Extract text with OCR',
      actionIcon: Icons.document_scanner_rounded,
      footerNote:
          'Recognition runs on-device with Apple Vision. Large or image-heavy PDFs take longer.',
      onAction: () => widget.execute(() async {
        final engine = ref.read(pdfEngineProvider);
        final storage = ref.read(storageServiceProvider);
        final out = _searchable
            ? storage.tempPath('${file.baseName}_ocr.pdf')
            : '';
        final result = await engine.ocrPdf(
          file.path,
          languages: languages,
          outputPath: out,
          createSearchable: _searchable,
        );
        final text = result.text.trim();
        final saved = <AppFile>[];
        if (_searchable) {
          final outPath = result.path;
          if (outPath == null || outPath.isEmpty) {
            throw ToolInputException(
              'The searchable PDF could not be created.',
            );
          }
          saved.add(
            await storage.saveOutputFromPath(
              outPath,
              outputName(file.path, 'ocr'),
            ),
          );
        }
        if (text.isNotEmpty) {
          saved.add(
            await storage.saveOutputBytes(
              Uint8List.fromList(utf8.encode(result.text)),
              outputName(file.path, 'ocr', ext: 'txt'),
            ),
          );
        }
        if (!_searchable && saved.isEmpty) {
          throw ToolInputException(
            'No text was recognized. Try better lighting or a clearer scan, or add more OCR languages.',
          );
        }
        final pages = result.pageTexts.length;
        if (text.isEmpty) {
          return ToolOutcome(
            files: saved,
            message:
                'Processed $pages page${pages == 1 ? '' : 's'} but no text was recognized. The searchable PDF copy was still saved.',
          );
        }
        return ToolOutcome(
          files: saved,
          message: _searchable
              ? 'Recognized text on $pages page${pages == 1 ? '' : 's'}. A searchable PDF and a TXT file were saved.'
              : 'Recognized text on $pages page${pages == 1 ? '' : 's'} and saved it as ${saved.first.name}.',
        );
      }),
      children: [
        OptionSection(
          title: 'Source PDF',
          padding: const EdgeInsets.all(12),
          child: _fileSummaryList(context, [file]),
        ),
        OptionSection(
          title: 'OCR languages',
          subtitle: 'Used in the order selected',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: languages
                    .map((code) => Chip(label: Text(ocrLanguageName(code))))
                    .toList(),
              ),
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: () => context.push('/settings/ocr'),
                icon: const Icon(Icons.translate_rounded, size: 18),
                label: const Text('Change languages'),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
              ),
            ],
          ),
        ),
        OptionSection(
          title: 'Output',
          child: OptionSwitchTile(
            title: 'Create searchable PDF',
            subtitle:
                'Adds an invisible text layer over every page. Turn off to only export recognized text as a TXT file.',
            value: _searchable,
            onChanged: (v) => setState(() => _searchable = v),
            icon: Icons.find_in_page_rounded,
          ),
        ),
        ToolInfoBox(
          message:
              '${languages.length > 1 ? 'Using ${languages.length} languages improves coverage but takes longer. ' : ''}OCR renders each page at 150 DPI and stores recognized text. Review important numbers and names manually.',
          icon: Icons.fact_check_outlined,
          accent: c.success,
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// PDF to PDF/A notice
// ---------------------------------------------------------------------------

class PdfaNoticePanel extends StatelessWidget {
  const PdfaNoticePanel({super.key});

  @override
  Widget build(BuildContext context) {
    return ToolPanelScaffold(
      actionLabel: 'Open Compress PDF instead',
      actionIcon: Icons.compress_rounded,
      onAction: () => context.pushReplacement('/tool/compress'),
      children: const [
        ToolInfoBox(
          message:
              'PDF/A conversion is not available in this build. PDF/A requires strict ISO conformance (embedded fonts, output intent, colour profiles and metadata) that cannot be validated honestly with the on-device PDF engine used here.',
          icon: Icons.verified_outlined,
          accent: Color(0xFFD98A00),
        ),
        OptionSection(
          title: 'What you can do instead',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _PdfaBullet(
                icon: Icons.compress_rounded,
                text:
                    'Use Compress PDF to create a smaller, simplified copy for long-term sharing. It is not PDF/A certified.',
              ),
              SizedBox(height: 12),
              _PdfaBullet(
                icon: Icons.lock_outline_rounded,
                text:
                    'Use Protect PDF to archive a read-only copy with a password.',
              ),
              SizedBox(height: 12),
              _PdfaBullet(
                icon: Icons.info_outline_rounded,
                text:
                    'If a records office requires PDF/A, validate the exported file with a dedicated PDF/A validator before submitting it.',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PdfaBullet extends StatelessWidget {
  const _PdfaBullet({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 19, color: c.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: context.texts.bodySmall?.copyWith(
              fontSize: 12.5,
              height: 1.5,
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Office -> PDF
// ---------------------------------------------------------------------------

class OfficeToPdfPanel extends ConsumerStatefulWidget {
  const OfficeToPdfPanel({
    super.key,
    required this.files,
    required this.execute,
    required this.kind,
  });

  final List<AppFile> files;
  final ToolExecute execute;
  final String kind; // word, powerpoint, excel

  @override
  ConsumerState<OfficeToPdfPanel> createState() => _OfficeToPdfPanelState();
}

class _OfficeToPdfPanelState extends ConsumerState<OfficeToPdfPanel> {
  @override
  Widget build(BuildContext context) {
    final file = widget.files.first;
    final ext = file.extension;
    final label = switch (widget.kind) {
      'word' => 'Word',
      'powerpoint' => 'PowerPoint',
      _ => 'Excel',
    };
    final modernExt = switch (widget.kind) {
      'word' => 'docx',
      'powerpoint' => 'pptx',
      _ => 'xlsx',
    };
    final legacy = ext != modernExt;
    return ToolPanelScaffold(
      actionLabel: 'Convert to PDF',
      actionIcon: Icons.picture_as_pdf_rounded,
      onAction: legacy
          ? null
          : () => widget.execute(() async {
              final docs = ref.read(documentServiceProvider);
              final storage = ref.read(storageServiceProvider);
              late final List<int> bytes;
              switch (widget.kind) {
                case 'word':
                  bytes = await docs.docxToPdf(file.path);
                  break;
                case 'powerpoint':
                  bytes = await docs.pptxToPdf(file.path);
                  break;
                default:
                  bytes = await docs.xlsxToPdf(file.path);
              }
              final saved = await storage.saveOutputBytes(
                Uint8List.fromList(bytes),
                '${file.baseName}.pdf',
              );
              return ToolOutcome(
                files: [saved],
                message: 'Converted ${file.name} to PDF - ${saved.sizeLabel}.',
              );
            }),
      children: [
        OptionSection(
          title: 'Source file',
          padding: const EdgeInsets.all(12),
          child: _fileSummaryList(context, [file]),
        ),
        if (legacy)
          ToolInfoBox(
            message:
                'Legacy .$ext files cannot be read locally. Open the file in its editor and save it as .$modernExt, then try again.',
            icon: Icons.warning_amber_rounded,
            accent: context.colors.danger,
          )
        else
          ToolInfoBox(
            message: switch (widget.kind) {
              'word' =>
                'Reads paragraphs from the DOCX and lays them out as a clean A4 PDF. Images, columns, headers/footers and exact fonts are not reproduced.',
              'powerpoint' =>
                'Creates one landscape PDF page per slide containing the slide text. Slide artwork, images and animations are not reproduced.',
              _ =>
                'Creates a landscape PDF from each worksheet with cells in reading order. Charts, formulas (values are used) and formatting are not reproduced.',
            },
            icon: Icons.auto_awesome_motion_rounded,
          ),
        ToolInfoBox(
          message:
              '$label files are converted entirely on this device. Review the PDF before sharing - complex layouts are simplified.',
          icon: Icons.lock_outline_rounded,
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// PDF -> Office
// ---------------------------------------------------------------------------

class PdfToOfficePanel extends ConsumerStatefulWidget {
  const PdfToOfficePanel({
    super.key,
    required this.files,
    required this.execute,
    required this.target, // word, excel, powerpoint
  });

  final List<AppFile> files;
  final ToolExecute execute;
  final String target;

  @override
  ConsumerState<PdfToOfficePanel> createState() => _PdfToOfficePanelState();
}

class _PdfToOfficePanelState extends ConsumerState<PdfToOfficePanel> {
  @override
  Widget build(BuildContext context) {
    final file = widget.files.first;
    final ext = switch (widget.target) {
      'word' => 'docx',
      'excel' => 'xlsx',
      _ => 'pptx',
    };
    final description = switch (widget.target) {
      'word' =>
        'Each line of PDF text becomes a paragraph in an editable DOCX file. Images, columns, tables and exact fonts are not preserved.',
      'excel' =>
        'The PDF text is placed into an XLSX workbook with one sheet per page. Lines are split into cells where columns are separated by multiple spaces or tabs.',
      _ =>
        'The PDF text is placed into a PPTX presentation: each page is split into slides of up to 12 lines. Images and original layout are not preserved.',
    };
    return ToolPanelScaffold(
      actionLabel: 'Convert to ${ext.toUpperCase()}',
      actionIcon: Icons.auto_awesome_motion_rounded,
      onAction: () => widget.execute(() async {
        final engine = ref.read(pdfEngineProvider);
        final docs = ref.read(documentServiceProvider);
        final storage = ref.read(storageServiceProvider);
        final pageTexts = await engine.extractPageTexts(file.path);
        if (!pageTexts.any((t) => t.trim().isNotEmpty)) {
          throw ToolInputException(
            'No embedded text was found in this PDF. Run OCR PDF first to add a searchable text layer, then convert again.',
          );
        }
        final Uint8List bytes;
        switch (widget.target) {
          case 'word':
            bytes = docs.textToDocx(pageTexts);
            break;
          case 'excel':
            bytes = docs.textToXlsx(pageTexts);
            break;
          default:
            bytes = docs.textToPptx(pageTexts);
        }
        final saved = await storage.saveOutputBytes(
          bytes,
          '${file.baseName}.$ext',
        );
        return ToolOutcome(
          files: [saved],
          message:
              'Converted ${pageTexts.length} page${pageTexts.length == 1 ? '' : 's'} of text into ${saved.name} (${saved.sizeLabel}).',
        );
      }),
      children: [
        OptionSection(
          title: 'Source PDF',
          padding: const EdgeInsets.all(12),
          child: _fileSummaryList(context, [file]),
        ),
        ToolInfoBox(
          message: description,
          icon: Icons.auto_awesome_motion_rounded,
        ),
        const ToolInfoBox(
          message:
              'This is a text extraction conversion generated locally, not a pixel-perfect layout clone. Review the Office file before editing or sharing.',
          icon: Icons.fact_check_outlined,
          accent: Color(0xFFD98A00),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Image tools
// ---------------------------------------------------------------------------

class ImageCompressPanel extends ConsumerStatefulWidget {
  const ImageCompressPanel({
    super.key,
    required this.files,
    required this.execute,
  });

  final List<AppFile> files;
  final ToolExecute execute;

  @override
  ConsumerState<ImageCompressPanel> createState() => _ImageCompressPanelState();
}

class _ImageCompressPanelState extends ConsumerState<ImageCompressPanel> {
  double _quality = 75;
  int? _maxDimension;

  @override
  Widget build(BuildContext context) {
    final total = widget.files.fold<int>(0, (sum, f) => sum + f.sizeBytes);
    return ToolPanelScaffold(
      actionLabel:
          'Compress ${widget.files.length} image${widget.files.length == 1 ? '' : 's'}',
      actionIcon: Icons.compress_rounded,
      onAction: () => widget.execute(() async {
        final service = ref.read(imageServiceProvider);
        final storage = ref.read(storageServiceProvider);
        final saved = <AppFile>[];
        var original = 0;
        var output = 0;
        for (final file in widget.files) {
          final ext = file.extension == 'png' ? 'png' : 'jpg';
          final temp = storage.tempPath('${file.baseName}_compressed.$ext');
          final result = await service.compressImage(
            file.path,
            temp,
            quality: _quality.round(),
            maxDimension: _maxDimension,
          );
          saved.add(
            await storage.saveOutputFromPath(
              temp,
              '${file.baseName}_compressed.$ext',
            ),
          );
          original += result.originalBytes;
          output += result.outputBytes;
        }
        final String message;
        if (original > 0 && output < original) {
          final pct = ((1 - output / original) * 100).round();
          message =
              'Compressed ${saved.length} image${saved.length == 1 ? '' : 's'}: ${formatBytes(original)} to ${formatBytes(output)} ($pct% smaller).';
        } else {
          message =
              'Saved ${saved.length} compressed cop${saved.length == 1 ? 'y' : 'ies'} (${formatBytes(output)}). These images were already well optimized or resizing was disabled.';
        }
        return ToolOutcome(files: saved, message: message);
      }),
      children: [
        ToolInfoBox(
          message:
              '${widget.files.length} image${widget.files.length == 1 ? '' : 's'} selected (${formatBytes(total)}). PNG files keep their format and are recompressed losslessly; other formats are saved as JPG.',
          icon: Icons.photo_library_rounded,
        ),
        OptionSection(
          title: 'JPG quality',
          subtitle: '${_quality.round()}% - lower quality gives smaller files',
          child: Column(
            children: [
              Slider(
                value: _quality,
                min: 20,
                max: 100,
                divisions: 16,
                label: '${_quality.round()}%',
                onChanged: (v) => setState(() => _quality = v.roundToDouble()),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Smaller file', style: context.texts.bodySmall),
                  Text('Better quality', style: context.texts.bodySmall),
                ],
              ),
            ],
          ),
        ),
        OptionSection(
          title: 'Resize long edge',
          child: OptionChips<int?>(
            value: _maxDimension,
            onChanged: (v) => setState(() => _maxDimension = v),
            options: const [
              (value: null, label: 'Original size'),
              (value: 1920, label: '1920 px'),
              (value: 1280, label: '1280 px'),
              (value: 800, label: '800 px'),
            ],
          ),
        ),
        const ToolInfoBox(
          message:
              'Animated GIFs are saved as a static first frame when compressed. PNG files are not affected by the JPG quality slider.',
          icon: Icons.info_outline_rounded,
          accent: Color(0xFFD98A00),
        ),
      ],
    );
  }
}

class ImageConvertToJpgPanel extends ConsumerStatefulWidget {
  const ImageConvertToJpgPanel({
    super.key,
    required this.files,
    required this.execute,
  });

  final List<AppFile> files;
  final ToolExecute execute;

  @override
  ConsumerState<ImageConvertToJpgPanel> createState() =>
      _ImageConvertToJpgPanelState();
}

class _ImageConvertToJpgPanelState
    extends ConsumerState<ImageConvertToJpgPanel> {
  @override
  Widget build(BuildContext context) {
    return ToolPanelScaffold(
      actionLabel:
          'Convert to JPG (${widget.files.length} image${widget.files.length == 1 ? '' : 's'})',
      actionIcon: Icons.image_rounded,
      onAction: () => widget.execute(() async {
        final service = ref.read(imageServiceProvider);
        final storage = ref.read(storageServiceProvider);
        final saved = <AppFile>[];
        var original = 0;
        var output = 0;
        for (final file in widget.files) {
          final temp = storage.tempPath('${file.baseName}.jpg');
          final result = await service.toJpg(file.path, temp);
          saved.add(
            await storage.saveOutputFromPath(temp, '${file.baseName}.jpg'),
          );
          original += result.originalBytes;
          output += result.outputBytes;
        }
        return ToolOutcome(
          files: saved,
          message:
              'Converted ${saved.length} image${saved.length == 1 ? '' : 's'} to JPG (${formatBytes(original)} to ${formatBytes(output)}).',
        );
      }),
      children: [
        OptionSection(
          title: 'Images to convert',
          padding: const EdgeInsets.all(12),
          child: _fileSummaryList(context, widget.files),
        ),
        const ToolInfoBox(
          message:
              'Transparent areas are filled with white and images are encoded as JPEG at 92% quality. Animated images become a static frame.',
          icon: Icons.image_rounded,
        ),
      ],
    );
  }
}

class ImageConvertFromJpgPanel extends ConsumerStatefulWidget {
  const ImageConvertFromJpgPanel({
    super.key,
    required this.files,
    required this.execute,
  });

  final List<AppFile> files;
  final ToolExecute execute;

  @override
  ConsumerState<ImageConvertFromJpgPanel> createState() =>
      _ImageConvertFromJpgPanelState();
}

class _ImageConvertFromJpgPanelState
    extends ConsumerState<ImageConvertFromJpgPanel> {
  @override
  Widget build(BuildContext context) {
    return ToolPanelScaffold(
      actionLabel:
          'Convert to PNG (${widget.files.length} image${widget.files.length == 1 ? '' : 's'})',
      actionIcon: Icons.photo_rounded,
      onAction: () => widget.execute(() async {
        final service = ref.read(imageServiceProvider);
        final storage = ref.read(storageServiceProvider);
        final saved = <AppFile>[];
        for (final file in widget.files) {
          final temp = storage.tempPath('${file.baseName}.png');
          await service.fromJpg(file.path, temp);
          saved.add(
            await storage.saveOutputFromPath(temp, '${file.baseName}.png'),
          );
        }
        return ToolOutcome(
          files: saved,
          message:
              'Converted ${saved.length} JPG image${saved.length == 1 ? '' : 's'} to PNG. PNG files are lossless but usually larger than the original JPG.',
        );
      }),
      children: [
        OptionSection(
          title: 'JPG images to convert',
          padding: const EdgeInsets.all(12),
          child: _fileSummaryList(context, widget.files),
        ),
        const ToolInfoBox(
          message:
              'Each JPG is decoded and saved as a lossless PNG. Converting a photo does not restore details lost during JPEG compression.',
          icon: Icons.photo_rounded,
        ),
      ],
    );
  }
}

class ImageResizePanel extends ConsumerStatefulWidget {
  const ImageResizePanel({
    super.key,
    required this.files,
    required this.execute,
  });

  final List<AppFile> files;
  final ToolExecute execute;

  @override
  ConsumerState<ImageResizePanel> createState() => _ImageResizePanelState();
}

class _ImageResizePanelState extends ConsumerState<ImageResizePanel> {
  String _mode = 'percent';
  double _percent = 50;
  bool _lockAspect = true;
  final _width = TextEditingController();
  final _height = TextEditingController();

  @override
  void dispose() {
    _width.dispose();
    _height.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ToolPanelScaffold(
      actionLabel:
          'Resize ${widget.files.length} image${widget.files.length == 1 ? '' : 's'}',
      actionIcon: Icons.aspect_ratio_rounded,
      onAction: () => widget.execute(_run),
      children: [
        OptionSection(
          title: 'Resize mode',
          child: OptionSegmented<String>(
            value: _mode,
            onChanged: (v) => setState(() => _mode = v),
            options: const [
              (value: 'percent', label: 'By percentage'),
              (value: 'pixels', label: 'Exact pixels'),
            ],
          ),
        ),
        if (_mode == 'percent')
          OptionSection(
            title: 'Scale',
            subtitle: '${_percent.round()}% of the original dimensions',
            child: Column(
              children: [
                Slider(
                  value: _percent,
                  min: 10,
                  max: 200,
                  divisions: 38,
                  label: '${_percent.round()}%',
                  onChanged: (v) =>
                      setState(() => _percent = v.roundToDouble()),
                ),
                Wrap(
                  spacing: 8,
                  children: [25, 50, 75, 100, 150, 200].map((p) {
                    return ActionChip(
                      label: Text('$p%'),
                      onPressed: () => setState(() => _percent = p.toDouble()),
                    );
                  }).toList(),
                ),
              ],
            ),
          )
        else ...[
          OptionSection(
            title: 'Target size in pixels',
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _width,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Width'),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Icon(
                    Icons.link_rounded,
                    color: _lockAspect
                        ? context.colors.primary
                        : context.colors.textTertiary,
                  ),
                ),
                Expanded(
                  child: TextField(
                    controller: _height,
                    keyboardType: TextInputType.number,
                    enabled: !_lockAspect,
                    decoration: InputDecoration(
                      labelText: 'Height',
                      hintText: _lockAspect ? 'Auto' : null,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
          ),
          OptionSection(
            child: OptionSwitchTile(
              title: 'Keep aspect ratio',
              subtitle: 'Height is calculated from the width automatically',
              value: _lockAspect,
              onChanged: (v) => setState(() => _lockAspect = v),
              icon: Icons.aspect_ratio_rounded,
            ),
          ),
        ],
        OptionSection(
          title: 'Images',
          padding: const EdgeInsets.all(12),
          child: _fileSummaryList(context, widget.files),
        ),
        ToolInfoBox(
          message:
              'Images are resized with average resampling and saved in their original format (PNG stays PNG, everything else becomes JPG). Upscaling beyond 100% does not add real detail.',
          icon: Icons.info_outline_rounded,
        ),
      ],
    );
  }

  Future<ToolOutcome> _run() async {
    int? width;
    int? height;
    double? percent;
    if (_mode == 'percent') {
      percent = _percent;
    } else {
      width = int.tryParse(_width.text.trim());
      height = _lockAspect ? null : int.tryParse(_height.text.trim());
      if (_lockAspect) {
        if (width == null || width < 1) {
          throw ToolInputException('Enter a target width in pixels.');
        }
      } else if ((width == null || width < 1) ||
          (height == null || height < 1)) {
        throw ToolInputException('Enter both width and height in pixels.');
      }
    }
    final service = ref.read(imageServiceProvider);
    final storage = ref.read(storageServiceProvider);
    final saved = <AppFile>[];
    var dims = '';
    for (final file in widget.files) {
      final ext = file.extension == 'png' ? 'png' : 'jpg';
      final temp = storage.tempPath('${file.baseName}_resized.$ext');
      final result = await service.resize(
        file.path,
        temp,
        width: width,
        height: height,
        percent: percent,
      );
      saved.add(
        await storage.saveOutputFromPath(temp, '${file.baseName}_resized.$ext'),
      );
      dims = '${result.width} x ${result.height} px';
    }
    return ToolOutcome(
      files: saved,
      message:
          'Resized ${saved.length} image${saved.length == 1 ? '' : 's'} to $dims${widget.files.length > 1 ? ' (per image)' : ''}.',
    );
  }
}
