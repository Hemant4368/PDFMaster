import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/state/providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../shared/widgets/branding.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/feedback.dart';
import '../../../shared/widgets/file_widgets.dart';
import 'file_actions.dart';

class FilesScreen extends ConsumerStatefulWidget {
  const FilesScreen({super.key});

  @override
  ConsumerState<FilesScreen> createState() => _FilesScreenState();
}

class _FilesScreenState extends ConsumerState<FilesScreen> {
  int _tab = 0;
  bool _importing = false;

  Future<void> _import({List<String>? extensions}) async {
    if (_importing) return;
    setState(() => _importing = true);
    try {
      final files = await ref
          .read(libraryProvider.notifier)
          .pickAndImport(allowedExtensions: extensions);
      if (!mounted) return;
      if (files.isNotEmpty) {
        showAppSnack(
          context,
          'Imported ${files.length} file${files.length == 1 ? '' : 's'} to Downloads',
          success: true,
        );
      }
    } catch (e) {
      if (mounted) showAppSnack(context, 'Import failed: $e', error: true);
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  GotoFolderRow _internalRow() {
    final library = ref.watch(libraryProvider);
    return GotoFolderRow(
      key: ValueKey('internal-${library.all.length}'),
      icon: Icons.sd_storage_rounded,
      title: 'Internal Storage',
      subtitle: library.all.isEmpty
          ? 'No files yet'
          : '${library.all.length} file${library.all.length == 1 ? '' : 's'} stored in PDFly',
      count: library.all.length,
      onTap: () => context.push('/files/browser?location=internal'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(libraryProvider);
    final c = context.colors;
    const tabLabels = ['All files', 'Folders', 'PDFs', 'Images'];
    final pdfs = library.all.where((f) => f.isPdf).toList();
    final images = library.all.where((f) => f.isImage).toList();
    final tabFiles = _tab == 2
        ? pdfs
        : _tab == 3
        ? images
        : library.all;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () => ref.read(libraryProvider.notifier).refresh(),
          color: c.primary,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
            children: [
              Row(
                children: [
                  const PdflyLogo(),
                  const Spacer(),
                  CircleIconButton(
                    icon: Icons.search_rounded,
                    tooltip: 'Search files',
                    onTap: () => context.push('/search'),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              SelectableChipRow(
                labels: tabLabels,
                selectedIndex: _tab,
                onSelected: (i) => setState(() => _tab = i),
                scrollable: true,
              ),
              const SizedBox(height: 18),
              if (_tab == 0 || _tab == 1) ...[
                Text('My storage', style: context.texts.headlineSmall),
                const SizedBox(height: 8),
                _internalRow(),
                FolderRow(
                  icon: Icons.download_rounded,
                  title: 'Downloads',
                  subtitle: library.downloads.isEmpty
                      ? 'No imported files'
                      : '${library.downloads.length} file${library.downloads.length == 1 ? '' : 's'}',
                  onTap: () =>
                      context.push('/files/browser?location=downloads'),
                ),
                FolderRow(
                  icon: Icons.auto_awesome_motion_rounded,
                  title: 'Processed files',
                  subtitle: library.processed.isEmpty
                      ? 'Tool outputs appear here'
                      : '${library.processed.length} file${library.processed.length == 1 ? '' : 's'}',
                  onTap: () =>
                      context.push('/files/browser?location=processed'),
                ),
                const SizedBox(height: 12),
                const Divider(),
                const SizedBox(height: 14),
                Text('Others', style: context.texts.headlineSmall),
                const SizedBox(height: 8),
                FolderRow(
                  icon: Icons.delete_outline_rounded,
                  title: 'Bin',
                  subtitle: library.bin.isEmpty
                      ? 'Bin is empty'
                      : '${library.bin.length} item${library.bin.length == 1 ? '' : 's'}',
                  onTap: () => context.push('/files/bin'),
                ),
                const SizedBox(height: 22),
                PremiumBanner(
                  freeTasks: library.freeTasks,
                  onTap: () => context.push('/premium'),
                ),
              ],
              if (_tab == 2 || _tab == 3) ...[
                if (tabFiles.isEmpty)
                  EmptyState(
                    icon: _tab == 2
                        ? Icons.picture_as_pdf_outlined
                        : Icons.image_outlined,
                    title: _tab == 2 ? 'No PDFs yet' : 'No images yet',
                    subtitle: 'Import files or run a tool to see them here.',
                    actionLabel: _importing ? null : 'Import files',
                    onAction: () => _import(
                      extensions: _tab == 2
                          ? ['pdf']
                          : [
                              'jpg',
                              'jpeg',
                              'png',
                              'webp',
                              'gif',
                              'bmp',
                              'heic',
                            ],
                    ),
                  )
                else ...[
                  Text(
                    '${tabFiles.length} ${_tab == 2 ? 'PDF' : 'image'} file${tabFiles.length == 1 ? '' : 's'}',
                    style: context.texts.titleMedium?.copyWith(
                      color: c.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...tabFiles.map(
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
            ],
          ),
        ),
      ),
    );
  }
}

class GotoFolderRow extends StatelessWidget {
  const GotoFolderRow({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.count,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final int? count;

  @override
  Widget build(BuildContext context) {
    return FolderRow(
      icon: icon,
      title: title,
      subtitle: subtitle,
      onTap: onTap,
    );
  }
}
