import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/state/providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/models/app_file.dart';
import '../../../shared/widgets/branding.dart';
import '../../../shared/widgets/feedback.dart';

Future<void> openAppFile(
  BuildContext context,
  WidgetRef ref,
  AppFile file,
) async {
  await ref.read(libraryProvider.notifier).markOpened(file.path);
  if (!context.mounted) return;
  if (file.isPdf || file.isImage) {
    context.push(
      '/viewer?path=${Uri.encodeQueryComponent(file.path)}&name=${Uri.encodeQueryComponent(file.name)}',
    );
  } else {
    final c = context.colors;
    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 2, 22, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FileTypeBadge(extension: file.extension, size: 56),
              const SizedBox(height: 12),
              Text(
                file.name,
                textAlign: TextAlign.center,
                style: sheetContext.texts.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                'This ${file.typeLabel} file was created in your Processed folder. In-app preview is available for PDF and image files. Use Share to open it in another app.',
                textAlign: TextAlign.center,
                style: sheetContext.texts.bodyMedium?.copyWith(
                  color: c.textSecondary,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () async {
                    Navigator.pop(sheetContext);
                    await shareAppFile(context, file);
                  },
                  icon: const Icon(Icons.ios_share_rounded, size: 19),
                  label: const Text('Share file'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Rect? shareOriginFor(BuildContext context) {
  final box = context.findRenderObject();
  if (box is RenderBox && box.hasSize) {
    return box.localToGlobal(Offset.zero) & box.size;
  }
  return null;
}

Future<void> shareAppFile(
  BuildContext context,
  AppFile file, {
  String? text,
}) async {
  try {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        subject: file.name,
        text: text ?? 'Shared from PDFly',
        sharePositionOrigin: shareOriginFor(context),
      ),
    );
  } catch (e) {
    if (context.mounted) {
      showAppSnack(context, 'Could not open the share sheet: $e', error: true);
    }
  }
}

Future<void> showFileActionsSheet(
  BuildContext context,
  WidgetRef ref,
  AppFile file, {
  VoidCallback? onChanged,
}) async {
  final c = context.colors;
  final inBin = file.location == AppLocation.bin;
  final action = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
              child: Row(
                children: [
                  FileTypeBadge(extension: file.extension, size: 42),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          file.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: sheetContext.texts.titleMedium,
                        ),
                        Text(
                          '${file.typeLabel} - ${file.sizeLabel}',
                          style: sheetContext.texts.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(),
            if (!inBin) ...[
              _SheetAction(
                icon: Icons.open_in_new_rounded,
                label: 'Open',
                onTap: () => Navigator.pop(sheetContext, 'open'),
              ),
              _SheetAction(
                icon: Icons.ios_share_rounded,
                label: 'Share',
                onTap: () => Navigator.pop(sheetContext, 'share'),
              ),
              _SheetAction(
                icon: Icons.drive_file_rename_outline_rounded,
                label: 'Rename',
                onTap: () => Navigator.pop(sheetContext, 'rename'),
              ),
              _SheetAction(
                icon: Icons.info_outline_rounded,
                label: 'File info',
                onTap: () => Navigator.pop(sheetContext, 'info'),
              ),
              _SheetAction(
                icon: Icons.delete_outline_rounded,
                label: 'Move to Bin',
                color: c.danger,
                onTap: () => Navigator.pop(sheetContext, 'bin'),
              ),
            ] else ...[
              _SheetAction(
                icon: Icons.restore_rounded,
                label: 'Restore',
                onTap: () => Navigator.pop(sheetContext, 'restore'),
              ),
              _SheetAction(
                icon: Icons.delete_forever_rounded,
                label: 'Delete permanently',
                color: c.danger,
                onTap: () => Navigator.pop(sheetContext, 'delete'),
              ),
            ],
          ],
        ),
      ),
    ),
  );
  if (!context.mounted || action == null) return;
  final notifier = ref.read(libraryProvider.notifier);
  switch (action) {
    case 'open':
      await openAppFile(context, ref, file);
      break;
    case 'share':
      await shareAppFile(context, file);
      break;
    case 'rename':
      final controller = TextEditingController(text: file.baseName);
      final newName = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Rename file'),
          content: TextField(
            controller: controller,
            autofocus: true,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              hintText: 'File name',
              suffixText: file.extension.isEmpty ? null : '.${file.extension}',
            ),
            onSubmitted: (v) => Navigator.pop(dialogContext, v),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('CANCEL'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, controller.text),
              child: const Text('RENAME'),
            ),
          ],
        ),
      );
      if (newName != null && newName.trim().isNotEmpty && context.mounted) {
        await notifier.rename(file, newName.trim());
        if (context.mounted)
          showAppSnack(context, 'Renamed to $newName', success: true);
      }
      break;
    case 'info':
      if (!context.mounted) return;
      await showInfoSheet(
        context,
        title: file.name,
        icon: Icons.description_rounded,
        message:
            'Type: ${file.typeLabel}\nSize: ${file.sizeLabel} (${file.sizeBytes} bytes)\nModified: ${file.dateLabel}\nLocation: ${file.location.label}\nPath: ${file.path}',
        actionLabel: 'Close',
      );
      break;
    case 'bin':
      await notifier.moveToBin(file);
      if (context.mounted) showAppSnack(context, 'Moved ${file.name} to Bin');
      break;
    case 'restore':
      await notifier.restore(file);
      if (context.mounted)
        showAppSnack(context, 'Restored ${file.name}', success: true);
      break;
    case 'delete':
      final ok = await showConfirmDialog(
        context,
        title: 'Delete permanently?',
        message:
            '${file.name} will be permanently deleted. This cannot be undone.',
        confirmLabel: 'Delete',
        destructive: true,
      );
      if (ok) {
        await notifier.deletePermanently(file);
        if (context.mounted) showAppSnack(context, 'Deleted ${file.name}');
      }
      break;
  }
  onChanged?.call();
}

class _SheetAction extends StatelessWidget {
  const _SheetAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      leading: Icon(icon, color: color ?? c.textPrimary, size: 22),
      title: Text(
        label,
        style: context.texts.bodyLarge?.copyWith(
          color: color ?? c.textPrimary,
          fontWeight: FontWeight.w500,
        ),
      ),
      onTap: onTap,
    );
  }
}

/// Simple helper for files created outside the library (e.g. temp signature
/// images) to check existence.
bool fileExists(String path) => File(path).existsSync();
