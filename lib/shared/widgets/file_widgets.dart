import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdfx/pdfx.dart';

import '../../app/state/providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/models/app_file.dart';
import '../../core/services/storage_service.dart';
import 'branding.dart';

/// Renders a lazily cached first-page thumbnail for PDFs and the raw bitmap for
/// images, with a file-type badge fallback.
class FileThumb extends ConsumerStatefulWidget {
  const FileThumb({
    super.key,
    required this.file,
    this.width = 52,
    this.height = 66,
    this.radius = 10,
  });

  final AppFile file;
  final double width;
  final double height;
  final double radius;

  @override
  ConsumerState<FileThumb> createState() => _FileThumbState();
}

class _FileThumbState extends ConsumerState<FileThumb> {
  Future<Uint8List?>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant FileThumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.file.path != widget.file.path) _load();
  }

  void _load() {
    if (widget.file.isPdf) {
      _future = _pdfThumb(ref.read(storageServiceProvider), widget.file.path);
    } else {
      _future = null;
    }
  }

  Future<Uint8List?> _pdfThumb(StorageService storage, String path) async {
    try {
      final cache = await storage.thumbnailFile(path);
      if (cache.existsSync()) return cache.readAsBytes();
      final doc = await PdfDocument.openFile(path);
      try {
        final page = await doc.getPage(1);
        final scale = 260 / (page.width > 0 ? page.width : 1);
        final rendered = await page.render(
          width: 260,
          height: (page.height * scale).clamp(40, 2000),
          format: PdfPageImageFormat.png,
          quality: 85,
          backgroundColor: '#FFFFFF',
        );
        if (rendered == null) return null;
        await cache.writeAsBytes(rendered.bytes, flush: true);
        return rendered.bytes;
      } finally {
        await doc.close();
      }
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final file = widget.file;
    if (file.isImage) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(widget.radius),
        child: Image.file(
          File(file.path),
          width: widget.width,
          height: widget.height,
          fit: BoxFit.cover,
          cacheWidth: 240,
          errorBuilder: (_, __, ___) => _fallback(c),
        ),
      );
    }
    if (!file.isPdf) return _fallback(c);
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.radius),
      child: Container(
        width: widget.width,
        height: widget.height,
        color: Colors.white,
        child: FutureBuilder<Uint8List?>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.hasData && snapshot.data != null) {
              return Image.memory(
                snapshot.data!,
                width: widget.width,
                height: widget.height,
                fit: BoxFit.cover,
              );
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return Center(
                child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: c.primary,
                  ),
                ),
              );
            }
            return _fallback(c);
          },
        ),
      ),
    );
  }

  Widget _fallback(PdflyColors c) {
    return Container(
      width: widget.width,
      height: widget.height,
      color: c.surfaceAlt,
      alignment: Alignment.center,
      child: FileTypeBadge(
        extension: widget.file.extension,
        size: widget.width * 0.7,
      ),
    );
  }
}

class FileRowCard extends StatelessWidget {
  const FileRowCard({
    super.key,
    required this.file,
    required this.onTap,
    this.onMore,
    this.trailing,
    this.selected = false,
    this.subtitle,
  });

  final AppFile file;
  final VoidCallback onTap;
  final VoidCallback? onMore;
  final Widget? trailing;
  final bool selected;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: selected
          ? c.primarySoft.withValues(alpha: context.isDark ? 0.28 : 0.7)
          : c.surface,
      borderRadius: BorderRadius.circular(AppRadii.card),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.card),
            border: Border.all(
              color: selected ? c.primary.withValues(alpha: 0.55) : c.border,
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Row(
            children: [
              FileThumb(file: file, width: 52, height: 64),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      file.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.texts.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle ?? '${file.typeLabel} - ${file.sizeLabel}',
                      style: context.texts.bodySmall?.copyWith(fontSize: 12.5),
                    ),
                    Text(
                      file.dateLabel,
                      style: context.texts.bodySmall?.copyWith(
                        fontSize: 11.5,
                        color: c.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              if (trailing != null)
                trailing!
              else if (onMore != null)
                IconButton(
                  onPressed: onMore,
                  icon: const Icon(Icons.more_horiz_rounded),
                  tooltip: 'More',
                  color: c.textSecondary,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class FileGridTile extends StatelessWidget {
  const FileGridTile({
    super.key,
    required this.file,
    required this.onTap,
    this.onMore,
    this.selected = false,
  });

  final AppFile file;
  final VoidCallback onTap;
  final VoidCallback? onMore;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: selected
          ? c.primarySoft.withValues(alpha: context.isDark ? 0.3 : 0.8)
          : c.surface,
      borderRadius: BorderRadius.circular(AppRadii.card),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.card),
            border: Border.all(
              color: selected ? c.primary : c.border,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Center(
                  child: FileThumb(
                    file: file,
                    width: 96,
                    height: 124,
                    radius: 10,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      file.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.texts.titleSmall,
                    ),
                  ),
                  if (onMore != null)
                    GestureDetector(
                      onTap: onMore,
                      behavior: HitTestBehavior.opaque,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: Icon(
                          Icons.more_horiz_rounded,
                          size: 18,
                          color: c.textSecondary,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                '${file.typeLabel} - ${file.sizeLabel}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.texts.bodySmall?.copyWith(fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class FolderRow extends StatelessWidget {
  const FolderRow({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
    this.iconColor,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget? trailing;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 2),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: c.border),
                ),
                child: Icon(icon, color: iconColor ?? c.primary, size: 24),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: context.texts.titleMedium),
                    const SizedBox(height: 2),
                    Text(subtitle, style: context.texts.bodySmall),
                  ],
                ),
              ),
              trailing ??
                  Icon(Icons.chevron_right_rounded, color: c.textTertiary),
            ],
          ),
        ),
      ),
    );
  }
}
