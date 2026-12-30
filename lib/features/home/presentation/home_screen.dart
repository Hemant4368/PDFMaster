import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/constants/tool_catalog.dart';
import '../../../app/state/pro_provider.dart';
import '../../../app/state/providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/models/app_file.dart';
import '../../../shared/widgets/branding.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/feedback.dart';
import '../../../shared/widgets/file_widgets.dart';
import '../../../widgets/ad_banner.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _chipIndex = 0;
  bool _importing = false;

  Future<void> _import() async {
    if (_importing) return;
    setState(() => _importing = true);
    try {
      final files = await ref.read(libraryProvider.notifier).pickAndImport();
      if (!mounted) return;
      if (files.isNotEmpty) {
        setState(() => _chipIndex = 0);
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

  void _openFile(AppFile file) {
    ref.read(libraryProvider.notifier).markOpened(file.path);
    context.push(
      '/viewer?path=${Uri.encodeQueryComponent(file.path)}&name=${Uri.encodeQueryComponent(file.name)}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(libraryProvider);
    final isPro = ref.watch(proProvider).isPro;
    final c = context.colors;
    final recent = switch (_chipIndex) {
      0 => library.downloads,
      1 => library.opened,
      _ => library.processed,
    };
    return Scaffold(
      backgroundColor: c.background,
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
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Recent files',
                      style: context.texts.headlineSmall,
                    ),
                  ),
                  TextButton(
                    onPressed: () => context.go('/files'),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      minimumSize: const Size(0, 32),
                    ),
                    child: const Text('See all'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _HomeChipRow(
                labels: const ['Downloads', 'Opened', 'Processed'],
                selectedIndex: _chipIndex,
                onSelected: (i) => setState(() => _chipIndex = i),
              ),
              const SizedBox(height: 16),
              if (recent.isEmpty)
                _RecentEmptyState(onImport: _import, importing: _importing)
              else
                SizedBox(
                  height: 232,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    clipBehavior: Clip.none,
                    itemCount: recent.length + 1,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      if (index == recent.length) {
                        return _ImportCard(onTap: _import);
                      }
                      final file = recent[index];
                      return _RecentFileCard(
                        file: file,
                        onTap: () => _openFile(file),
                        onMore: () => _showFileMenu(file),
                      );
                    },
                  ),
                ),
              const SizedBox(height: 22),
              PremiumBanner(
                freeTasks: library.freeTasks,
                isPro: isPro,
                onTap: () => context.push('/premium'),
              ),
              const SizedBox(height: 24),
              SectionTitle(
                title: 'Popular tools',
                actionLabel: 'All tools',
                onAction: () => context.go('/tools'),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 158,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  itemCount: 4,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    final tool = kPdfTools[index];
                    return _PopularToolCard(
                      tool: tool,
                      onTap: () => context.push('/tool/${tool.id}'),
                    );
                  },
                ),
              ),
              const SizedBox(height: 22),
              _QuickActionCard(
                icon: Icons.add_rounded,
                title: 'Import a document',
                subtitle: 'Bring PDFs, images or Office files into PDFly',
                onTap: _import,
              ),
              const SizedBox(height: 18),
              const AdBanner(),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showFileMenu(AppFile file) async {
    final c = context.colors;
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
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
              ListTile(
                leading: Icon(Icons.open_in_new_rounded, color: c.textPrimary),
                title: const Text('Open'),
                onTap: () => Navigator.pop(sheetContext, 'open'),
              ),
              ListTile(
                leading: Icon(Icons.delete_outline_rounded, color: c.danger),
                title: Text('Move to Bin', style: TextStyle(color: c.danger)),
                onTap: () => Navigator.pop(sheetContext, 'bin'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'open') _openFile(file);
    if (action == 'bin') {
      await ref.read(libraryProvider.notifier).moveToBin(file);
      if (mounted) showAppSnack(context, 'Moved ${file.name} to Bin');
    }
  }
}

class _HomeChipRow extends StatelessWidget {
  const _HomeChipRow({
    required this.labels,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: List.generate(labels.length, (i) {
          final selected = i == selectedIndex;
          final selectedBg = context.isDark
              ? const Color(0xFFF1F2F5)
              : const Color(0xFF1F2127);
          final selectedFg = context.isDark
              ? const Color(0xFF1B1D22)
              : Colors.white;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Material(
              color: selected ? selectedBg : c.surface,
              shape: StadiumBorder(
                side: BorderSide(
                  color: selected ? Colors.transparent : c.border,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onSelected(i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 9,
                  ),
                  child: Text(
                    labels[i],
                    style: context.texts.bodySmall?.copyWith(
                      color: selected ? selectedFg : c.textSecondary,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _RecentEmptyState extends StatelessWidget {
  const _RecentEmptyState({required this.onImport, required this.importing});

  final VoidCallback onImport;
  final bool importing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 20),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: c.border),
      ),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: c.surfaceAlt,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.folder_open_rounded,
              color: c.textTertiary,
              size: 30,
            ),
          ),
          const SizedBox(height: 14),
          Text('No files found', style: context.texts.titleMedium),
          const SizedBox(height: 4),
          Text(
            'Tap the button to import your first document',
            textAlign: TextAlign.center,
            style: context.texts.bodySmall,
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: importing ? null : onImport,
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 20),
            ),
            icon: importing
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.add_rounded, size: 20),
            label: const Text('Import files'),
          ),
        ],
      ),
    );
  }
}

class _RecentFileCard extends StatelessWidget {
  const _RecentFileCard({
    required this.file,
    required this.onTap,
    required this.onMore,
  });

  final AppFile file;
  final VoidCallback onTap;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      width: 148,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Material(
            color: c.surface,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Container(
                height: 172,
                width: 148,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: c.border),
                ),
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
                child: FileThumb(
                  file: file,
                  width: double.infinity,
                  height: 146,
                  radius: 8,
                ),
              ),
            ),
          ),
          const SizedBox(height: 9),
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
            style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}

class _ImportCard extends StatelessWidget {
  const _ImportCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      width: 112,
      child: Material(
        color: c.surface.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: 172,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: c.border),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: c.primarySoft.withValues(
                      alpha: context.isDark ? 0.22 : 1,
                    ),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.add_rounded, color: c.primary, size: 24),
                ),
                const SizedBox(height: 10),
                Text('Import', style: context.texts.titleSmall),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PopularToolCard extends StatelessWidget {
  const _PopularToolCard({required this.tool, required this.onTap});

  final ToolDefinition tool;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      width: 162,
      child: Material(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadii.card),
              border: Border.all(color: c.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ToolGlyph(tool: tool, size: 44),
                    const Spacer(),
                    if (tool.isPro) const ProBadge(),
                  ],
                ),
                const SizedBox(height: 10),
                Text(tool.title, style: context.texts.titleMedium),
                const SizedBox(height: 4),
                Expanded(
                  child: Text(
                    tool.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.texts.bodySmall?.copyWith(
                      fontSize: 11.5,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: c.primarySoft.withValues(alpha: context.isDark ? 0.22 : 1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: c.primary, size: 24),
          ),
          const SizedBox(width: 12),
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
          Icon(Icons.chevron_right_rounded, color: c.textTertiary),
        ],
      ),
    );
  }
}
