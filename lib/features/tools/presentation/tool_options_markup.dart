import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/state/providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/models/app_file.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/branding.dart';
import '../../../shared/widgets/feedback.dart';
import 'tool_models.dart';

// ---------------------------------------------------------------------------
// Shared helpers
// ---------------------------------------------------------------------------

Alignment _alignmentFor(String vPosition, String hPosition) {
  final x = switch (hPosition) {
    'left' => -1.0,
    'right' => 1.0,
    _ => 0.0,
  };
  final y = switch (vPosition) {
    'top' => -1.0,
    'bottom' => 1.0,
    _ => 0.0,
  };
  return Alignment(x, y);
}

class _PagePositionPreview extends StatelessWidget {
  const _PagePositionPreview({
    required this.vPosition,
    required this.hPosition,
    required this.label,
    required this.color,
    this.rotationDegrees = 0,
    this.fontSize = 12,
  });

  final String vPosition;
  final String hPosition;
  final String label;
  final Color color;
  final double rotationDegrees;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: 96,
      height: 128,
      decoration: BoxDecoration(
        color: c.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.border),
      ),
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(6),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 5,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        padding: const EdgeInsets.all(7),
        child: Align(
          alignment: _alignmentFor(vPosition, hPosition),
          child: Transform.rotate(
            angle: rotationDegrees * 3.1415926 / 180,
            child: Text(
              label.isEmpty ? 'Text' : label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: fontSize,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StyleToggles extends StatelessWidget {
  const _StyleToggles({
    required this.bold,
    required this.italic,
    required this.onBold,
    required this.onItalic,
  });

  final bool bold;
  final bool italic;
  final ValueChanged<bool> onBold;
  final ValueChanged<bool> onItalic;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget tile(
      String label,
      bool value,
      ValueChanged<bool> onChanged,
      TextStyle style,
    ) {
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Material(
            color: value ? c.primarySoft : c.surfaceAlt,
            borderRadius: BorderRadius.circular(12),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => onChanged(!value),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: value ? c.primary.withValues(alpha: 0.5) : c.border,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  label,
                  style: style.copyWith(
                    color: value
                        ? (context.isDark
                              ? const Color(0xFF3B1B17)
                              : const Color(0xFF8A231C))
                        : c.textSecondary,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        tile(
          'Bold',
          bold,
          onBold,
          const TextStyle(
            fontFamily: 'Inter',
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
        tile(
          'Italic',
          italic,
          onItalic,
          const TextStyle(
            fontFamily: 'Inter',
            fontSize: 13,
            fontStyle: FontStyle.italic,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _PositionPicker extends StatelessWidget {
  const _PositionPicker({
    required this.vPosition,
    required this.hPosition,
    required this.onV,
    required this.onH,
  });

  final String vPosition;
  final String hPosition;
  final ValueChanged<String> onV;
  final ValueChanged<String> onH;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Vertical', style: context.texts.labelMedium),
        const SizedBox(height: 6),
        OptionSegmented<String>(
          value: vPosition,
          onChanged: onV,
          options: const [
            (value: 'top', label: 'Top'),
            (value: 'middle', label: 'Middle'),
            (value: 'bottom', label: 'Bottom'),
          ],
        ),
        const SizedBox(height: 10),
        Text('Horizontal', style: context.texts.labelMedium),
        const SizedBox(height: 6),
        OptionSegmented<String>(
          value: hPosition,
          onChanged: onH,
          options: const [
            (value: 'left', label: 'Left'),
            (value: 'center', label: 'Center'),
            (value: 'right', label: 'Right'),
          ],
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Page Numbers
// ---------------------------------------------------------------------------

class PageNumbersPanel extends ConsumerStatefulWidget {
  const PageNumbersPanel({
    super.key,
    required this.files,
    required this.execute,
  });

  final List<AppFile> files;
  final ToolExecute execute;

  @override
  ConsumerState<PageNumbersPanel> createState() => _PageNumbersPanelState();
}

class _PageNumbersPanelState extends ConsumerState<PageNumbersPanel> {
  String _format = 'Page {n}';
  double _fontSize = 14;
  bool _bold = false;
  bool _italic = false;
  String _color = '#1B1D22';
  String _vPosition = 'bottom';
  String _hPosition = 'center';
  final _start = TextEditingController(text: '1');

  @override
  void dispose() {
    _start.dispose();
    super.dispose();
  }

  String get _previewLabel {
    final start = int.tryParse(_start.text.trim()) ?? 1;
    return _format.replaceAll('{n}', '$start').replaceAll('{total}', '12');
  }

  @override
  Widget build(BuildContext context) {
    final file = widget.files.first;
    return ToolPanelScaffold(
      actionLabel: 'Add page numbers',
      actionIcon: Icons.format_list_numbered_rounded,
      onAction: () => widget.execute(() async {
        final engine = ref.read(pdfEngineProvider);
        final storage = ref.read(storageServiceProvider);
        final start = int.tryParse(_start.text.trim());
        if (start == null || start < 0) {
          throw ToolInputException(
            'Start number must be 0 or a positive whole number.',
          );
        }
        if (!_format.contains('{n}') && !_format.contains('{total}')) {
          throw ToolInputException('The format must include {n} or {total}.');
        }
        final out = storage.tempPath('${file.baseName}_numbered.pdf');
        await engine.addPageNumbers(
          file.path,
          out,
          format: _format,
          fontSize: _fontSize,
          bold: _bold,
          italic: _italic,
          colorHex: _color,
          vPosition: _vPosition,
          hPosition: _hPosition,
          vOffset: 0,
          hOffset: 0,
          startNumber: start,
        );
        final saved = await storage.saveOutputFromPath(
          out,
          outputName(file.path, 'numbered'),
        );
        final info = await engine.info(saved.path);
        return ToolOutcome(
          files: [saved],
          message:
              'Added page numbers to ${info.pages} page${info.pages == 1 ? '' : 's'} of ${saved.name}.',
        );
      }),
      children: [
        OptionSection(
          title: 'Format',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              OptionChips<String>(
                value: _format,
                onChanged: (v) => setState(() => _format = v),
                options: const [
                  (value: '{n}', label: '1'),
                  (value: 'Page {n}', label: 'Page 1'),
                  (value: 'Page {n} of {total}', label: 'Page 1 of 12'),
                  (value: '{n} / {total}', label: '1 / 12'),
                  (value: '- {n} -', label: '- 1 -'),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _start,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Start numbering at',
                  hintText: '1',
                ),
                onChanged: (_) => setState(() {}),
              ),
            ],
          ),
        ),
        OptionSection(
          title: 'Style',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text('Font size', style: context.texts.labelMedium),
                  const Spacer(),
                  Text(
                    '${_fontSize.round()} pt',
                    style: context.texts.titleSmall,
                  ),
                ],
              ),
              Slider(
                value: _fontSize,
                min: 8,
                max: 48,
                divisions: 40,
                label: '${_fontSize.round()} pt',
                onChanged: (v) => setState(() => _fontSize = v.roundToDouble()),
              ),
              const SizedBox(height: 4),
              _StyleToggles(
                bold: _bold,
                italic: _italic,
                onBold: (v) => setState(() => _bold = v),
                onItalic: (v) => setState(() => _italic = v),
              ),
              const SizedBox(height: 12),
              Text('Color', style: context.texts.labelMedium),
              const SizedBox(height: 8),
              ColorSwatchPicker(
                value: _color,
                onChanged: (v) => setState(() => _color = v),
              ),
            ],
          ),
        ),
        OptionSection(
          title: 'Position',
          child: Column(
            children: [
              _PositionPicker(
                vPosition: _vPosition,
                hPosition: _hPosition,
                onV: (v) => setState(() => _vPosition = v),
                onH: (v) => setState(() => _hPosition = v),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _PagePositionPreview(
                    vPosition: _vPosition,
                    hPosition: _hPosition,
                    label: _previewLabel,
                    color: parseHexColor(_color),
                    fontSize: _fontSize.clamp(8, 18) * 0.72,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      'Page numbers are placed 28 pt from the page edge and are centered or aligned according to your selection.',
                      style: context.texts.bodySmall?.copyWith(
                        fontSize: 12,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Watermark
// ---------------------------------------------------------------------------

class WatermarkPanel extends ConsumerStatefulWidget {
  const WatermarkPanel({super.key, required this.files, required this.execute});

  final List<AppFile> files;
  final ToolExecute execute;

  @override
  ConsumerState<WatermarkPanel> createState() => _WatermarkPanelState();
}

class _WatermarkPanelState extends ConsumerState<WatermarkPanel> {
  String _mode = 'text';
  final _text = TextEditingController(text: 'CONFIDENTIAL');
  double _fontSize = 48;
  bool _bold = true;
  bool _italic = false;
  String _color = '#6B7280';
  double _opacity = 0.25;
  double _rotation = -35;
  String _vPosition = 'middle';
  String _hPosition = 'center';
  String? _imagePath;
  double _imageScale = 0.45;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => _WatermarkImageSheet(
        selectedPath: _imagePath,
        onSelected: (path) {
          Navigator.pop(sheetContext);
          setState(() => _imagePath = path);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final file = widget.files.first;
    final previewColor = parseHexColor(
      _color,
    ).withValues(alpha: _opacity.clamp(0.25, 1.0));
    return ToolPanelScaffold(
      actionLabel: 'Add watermark',
      actionIcon: Icons.branding_watermark_rounded,
      onAction: () => widget.execute(() async {
        final engine = ref.read(pdfEngineProvider);
        final storage = ref.read(storageServiceProvider);
        if (_mode == 'text' && _text.text.trim().isEmpty) {
          throw ToolInputException('Enter the watermark text.');
        }
        if (_mode == 'image') {
          if (_imagePath == null || _imagePath!.isEmpty) {
            throw ToolInputException('Choose a watermark image.');
          }
        }
        final out = storage.tempPath('${file.baseName}_watermarked.pdf');
        await engine.addWatermark(
          file.path,
          out,
          text: _mode == 'text' ? _text.text.trim() : '',
          imagePath: _mode == 'image' ? (_imagePath ?? '') : '',
          fontSize: _fontSize,
          bold: _bold,
          italic: _italic,
          colorHex: _color,
          opacity: _opacity,
          rotation: _rotation,
          vPosition: _vPosition,
          hPosition: _hPosition,
          vOffset: 0,
          hOffset: 0,
          imageScale: _imageScale,
        );
        final saved = await storage.saveOutputFromPath(
          out,
          outputName(file.path, 'watermarked'),
        );
        return ToolOutcome(
          files: [saved],
          message:
              'Added a${_mode == 'image' ? 'n image' : ' text'} watermark to every page of ${saved.name}.',
        );
      }),
      children: [
        OptionSection(
          title: 'Watermark type',
          child: OptionSegmented<String>(
            value: _mode,
            onChanged: (v) => setState(() => _mode = v),
            options: const [
              (value: 'text', label: 'Text'),
              (value: 'image', label: 'Image'),
            ],
          ),
        ),
        if (_mode == 'text')
          OptionSection(
            title: 'Text',
            child: TextField(
              controller: _text,
              maxLength: 80,
              decoration: const InputDecoration(
                labelText: 'Watermark text',
                hintText: 'e.g. CONFIDENTIAL, DRAFT',
              ),
              onChanged: (_) => setState(() {}),
            ),
          )
        else
          OptionSection(
            title: 'Watermark image',
            child: Row(
              children: [
                if (_imagePath != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.file(
                      File(_imagePath!),
                      width: 56,
                      height: 56,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        width: 56,
                        height: 56,
                        color: c.surfaceAlt,
                        child: Icon(
                          Icons.broken_image_rounded,
                          color: c.textTertiary,
                        ),
                      ),
                    ),
                  )
                else
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: c.surfaceAlt,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: c.border),
                    ),
                    child: Icon(Icons.image_outlined, color: c.textTertiary),
                  ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickImage,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 42),
                    ),
                    icon: const Icon(Icons.photo_library_rounded, size: 18),
                    label: Text(
                      _imagePath == null ? 'Choose image' : 'Change image',
                    ),
                  ),
                ),
              ],
            ),
          ),
        OptionSection(
          title: 'Style',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_mode == 'text') ...[
                Row(
                  children: [
                    Text('Font size', style: context.texts.labelMedium),
                    const Spacer(),
                    Text(
                      '${_fontSize.round()} pt',
                      style: context.texts.titleSmall,
                    ),
                  ],
                ),
                Slider(
                  value: _fontSize,
                  min: 16,
                  max: 96,
                  divisions: 40,
                  label: '${_fontSize.round()} pt',
                  onChanged: (v) =>
                      setState(() => _fontSize = v.roundToDouble()),
                ),
                const SizedBox(height: 2),
                _StyleToggles(
                  bold: _bold,
                  italic: _italic,
                  onBold: (v) => setState(() => _bold = v),
                  onItalic: (v) => setState(() => _italic = v),
                ),
                const SizedBox(height: 12),
                Text('Color', style: context.texts.labelMedium),
                const SizedBox(height: 8),
                ColorSwatchPicker(
                  value: _color,
                  onChanged: (v) => setState(() => _color = v),
                ),
              ] else ...[
                Row(
                  children: [
                    Text('Image size', style: context.texts.labelMedium),
                    const Spacer(),
                    Text(
                      '${(_imageScale * 100).round()}% of page width',
                      style: context.texts.titleSmall,
                    ),
                  ],
                ),
                Slider(
                  value: _imageScale,
                  min: 0.15,
                  max: 0.9,
                  divisions: 15,
                  label: '${(_imageScale * 100).round()}%',
                  onChanged: (v) => setState(() => _imageScale = v),
                ),
              ],
              const SizedBox(height: 4),
              Row(
                children: [
                  Text('Opacity', style: context.texts.labelMedium),
                  const Spacer(),
                  Text(
                    '${(_opacity * 100).round()}%',
                    style: context.texts.titleSmall,
                  ),
                ],
              ),
              Slider(
                value: _opacity,
                min: 0.05,
                max: 1.0,
                divisions: 19,
                label: '${(_opacity * 100).round()}%',
                onChanged: (v) => setState(() => _opacity = v),
              ),
              Row(
                children: [
                  Text('Rotation', style: context.texts.labelMedium),
                  const Spacer(),
                  Text(
                    '${_rotation.round()}°',
                    style: context.texts.titleSmall,
                  ),
                ],
              ),
              Slider(
                value: _rotation,
                min: -90,
                max: 90,
                divisions: 36,
                label: '${_rotation.round()}°',
                onChanged: (v) => setState(() => _rotation = v.roundToDouble()),
              ),
              Wrap(
                spacing: 8,
                children: [-45, -35, 0, 35, 45].map((angle) {
                  return ActionChip(
                    label: Text('$angle°'),
                    onPressed: () =>
                        setState(() => _rotation = angle.toDouble()),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        OptionSection(
          title: 'Position',
          child: Column(
            children: [
              _PositionPicker(
                vPosition: _vPosition,
                hPosition: _hPosition,
                onV: (v) => setState(() => _vPosition = v),
                onH: (v) => setState(() => _hPosition = v),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _PagePositionPreview(
                    vPosition: _vPosition,
                    hPosition: _hPosition,
                    label: _mode == 'text' ? _text.text.trim() : 'LOGO',
                    color: previewColor,
                    rotationDegrees: _rotation,
                    fontSize: _mode == 'text'
                        ? (_fontSize / 4).clamp(8.0, 16.0)
                        : 11,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      _mode == 'text'
                          ? 'The preview shows placement and rotation. The watermark is applied to every page of the PDF.'
                          : 'The image is drawn on every page at the chosen opacity and rotation.',
                      style: context.texts.bodySmall?.copyWith(
                        fontSize: 12,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _WatermarkImageSheet extends ConsumerStatefulWidget {
  const _WatermarkImageSheet({
    required this.selectedPath,
    required this.onSelected,
  });

  final String? selectedPath;
  final ValueChanged<String> onSelected;

  @override
  ConsumerState<_WatermarkImageSheet> createState() =>
      _WatermarkImageSheetState();
}

class _WatermarkImageSheetState extends ConsumerState<_WatermarkImageSheet> {
  bool _importing = false;

  Future<void> _import() async {
    setState(() => _importing = true);
    try {
      final imported = await ref
          .read(libraryProvider.notifier)
          .pickAndImport(
            allowedExtensions: const ['jpg', 'jpeg', 'png'],
            allowMultiple: false,
          );
      if (!mounted) return;
      if (imported.isNotEmpty) {
        widget.onSelected(imported.first.path);
      }
    } catch (e) {
      if (mounted) showAppSnack(context, 'Import failed: $e', error: true);
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final images = ref
        .watch(libraryProvider)
        .all
        .where((f) => const ['jpg', 'jpeg', 'png'].contains(f.extension))
        .toList();
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Choose watermark image',
                    style: context.texts.titleLarge,
                  ),
                ),
                TextButton.icon(
                  onPressed: _importing ? null : _import,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Import'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Transparent PNG images work best. The image is stamped on every page.',
              style: context.texts.bodySmall,
            ),
            const SizedBox(height: 12),
            if (images.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 26),
                decoration: BoxDecoration(
                  color: c.surfaceAlt,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: c.border),
                ),
                child: Column(
                  children: [
                    Icon(Icons.image_outlined, size: 34, color: c.textTertiary),
                    const SizedBox(height: 8),
                    Text(
                      'No images in your library yet',
                      style: context.texts.bodySmall,
                    ),
                  ],
                ),
              )
            else
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.42,
                ),
                child: GridView.builder(
                  shrinkWrap: true,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 1,
                  ),
                  itemCount: images.length,
                  itemBuilder: (context, index) {
                    final f = images[index];
                    final selected = widget.selectedPath == f.path;
                    return GestureDetector(
                      onTap: () => widget.onSelected(f.path),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: selected ? c.primary : c.border,
                            width: selected ? 2.2 : 1,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.file(
                              File(f.path),
                              fit: BoxFit.cover,
                              cacheWidth: 240,
                              errorBuilder: (_, __, ___) => Container(
                                color: c.surfaceAlt,
                                child: Icon(
                                  Icons.broken_image_rounded,
                                  color: c.textTertiary,
                                ),
                              ),
                            ),
                            if (selected)
                              Positioned(
                                top: 5,
                                right: 5,
                                child: Container(
                                  padding: const EdgeInsets.all(3),
                                  decoration: BoxDecoration(
                                    color: c.primary,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.check_rounded,
                                    size: 13,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Protect PDF
// ---------------------------------------------------------------------------

class ProtectPdfPanel extends ConsumerStatefulWidget {
  const ProtectPdfPanel({
    super.key,
    required this.files,
    required this.execute,
  });

  final List<AppFile> files;
  final ToolExecute execute;

  @override
  ConsumerState<ProtectPdfPanel> createState() => _ProtectPdfPanelState();
}

class _ProtectPdfPanelState extends ConsumerState<ProtectPdfPanel> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _submit() {
    final pw = _password.text;
    if (pw.isEmpty) {
      setState(() => _error = 'Enter a password.');
      return;
    }
    if (pw.length < 4) {
      setState(() => _error = 'Use at least 4 characters.');
      return;
    }
    if (pw != _confirm.text) {
      setState(() => _error = 'Passwords do not match.');
      return;
    }
    setState(() => _error = null);
    widget.execute(() async {
      final engine = ref.read(pdfEngineProvider);
      final storage = ref.read(storageServiceProvider);
      final file = widget.files.first;
      final out = storage.tempPath('${file.baseName}_protected.pdf');
      await engine.protect(file.path, out, pw);
      final saved = await storage.saveOutputFromPath(
        out,
        outputName(file.path, 'protected'),
      );
      return ToolOutcome(
        files: [saved],
        message:
            'Encrypted ${saved.name} with a password. Anyone opening the file will need the password you entered.',
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final file = widget.files.first;
    return ToolPanelScaffold(
      actionLabel: 'Protect PDF',
      actionIcon: Icons.lock_rounded,
      onAction: _submit,
      children: [
        OptionSection(
          title: 'File to protect',
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              FileTypeBadge(extension: file.extension, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      file.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.texts.titleMedium,
                    ),
                    Text(
                      '${file.typeLabel} - ${file.sizeLabel}',
                      style: context.texts.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        OptionSection(
          title: 'Set a password',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _password,
                obscureText: _obscure,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(
                  labelText: 'Password',
                  hintText: 'At least 4 characters',
                  errorText: _error,
                  suffixIcon: IconButton(
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_rounded
                          : Icons.visibility_off_rounded,
                      size: 20,
                    ),
                    tooltip: _obscure ? 'Show password' : 'Hide password',
                  ),
                ),
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _confirm,
                obscureText: _obscure,
                autocorrect: false,
                enableSuggestions: false,
                decoration: const InputDecoration(
                  labelText: 'Confirm password',
                ),
                onSubmitted: (_) => _submit(),
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
              ),
            ],
          ),
        ),
        ToolInfoBox(
          message:
              'The password is applied on this device using PDFKit encryption. PDFly does not store your password and it cannot be recovered if you forget it - keep a safe copy.',
          icon: Icons.warning_amber_rounded,
          accent: const Color(0xFFD98A00),
        ),
        if (file.extension != 'pdf')
          ToolInfoBox(
            message: 'Protect PDF only works on PDF files.',
            icon: Icons.error_outline_rounded,
            accent: c.danger,
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Unlock PDF
// ---------------------------------------------------------------------------

class UnlockPdfPanel extends ConsumerStatefulWidget {
  const UnlockPdfPanel({super.key, required this.files, required this.execute});

  final List<AppFile> files;
  final ToolExecute execute;

  @override
  ConsumerState<UnlockPdfPanel> createState() => _UnlockPdfPanelState();
}

class _UnlockPdfPanelState extends ConsumerState<UnlockPdfPanel> {
  final _password = TextEditingController();
  bool _obscure = true;
  String? _error;
  bool? _encrypted;
  bool? _locked;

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
      setState(() {
        _encrypted = info.encrypted;
        _locked = info.locked;
      });
    } catch (_) {
      // Not fatal: the unlock call will surface a clear error.
    }
  }

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    setState(() => _error = null);
    widget.execute(() async {
      final engine = ref.read(pdfEngineProvider);
      final storage = ref.read(storageServiceProvider);
      final file = widget.files.first;
      final out = storage.tempPath('${file.baseName}_unlocked.pdf');
      await engine.unlock(file.path, _password.text, out);
      final saved = await storage.saveOutputFromPath(
        out,
        outputName(file.path, 'unlocked'),
      );
      return ToolOutcome(
        files: [saved],
        message:
            'Saved ${saved.name} without password protection. Keep this unlocked copy somewhere private.',
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final file = widget.files.first;
    final needsPassword = _locked == true;
    return ToolPanelScaffold(
      actionLabel: 'Unlock PDF',
      actionIcon: Icons.lock_open_rounded,
      onAction: _submit,
      children: [
        OptionSection(
          title: 'File to unlock',
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              FileTypeBadge(extension: file.extension, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      file.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.texts.titleMedium,
                    ),
                    Text(
                      '${file.typeLabel} - ${file.sizeLabel}',
                      style: context.texts.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (_encrypted == false)
          const ToolInfoBox(
            message:
                'This PDF is not encrypted. Unlocking will save a fresh copy that removes any editing restrictions.',
            icon: Icons.lock_open_rounded,
            accent: Color(0xFF2FA36B),
          )
        else if (_encrypted == true && _locked == false)
          const ToolInfoBox(
            message:
                'This PDF is encrypted but opens without a password. Unlocking saves a copy without restrictions.',
            icon: Icons.info_outline_rounded,
          ),
        OptionSection(
          title: 'PDF password',
          subtitle: needsPassword
              ? 'Required to open this PDF'
              : 'Leave empty if no password is needed',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _password,
                obscureText: _obscure,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(
                  labelText: 'Password',
                  hintText: 'Enter the document password',
                  errorText: _error,
                  suffixIcon: IconButton(
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_rounded
                          : Icons.visibility_off_rounded,
                      size: 20,
                    ),
                    tooltip: _obscure ? 'Show password' : 'Hide password',
                  ),
                ),
                onSubmitted: (_) => _submit(),
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
              ),
            ],
          ),
        ),
        ToolInfoBox(
          message:
              'The password is verified on your device. PDFly cannot crack or recover forgotten passwords - if you do not know it, the PDF cannot be unlocked.',
          icon: Icons.shield_outlined,
          accent: c.success,
        ),
      ],
    );
  }
}
