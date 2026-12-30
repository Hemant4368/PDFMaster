import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/state/providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/models/app_file.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/feedback.dart';
import '../../../shared/widgets/file_widgets.dart';
import 'file_actions.dart';

enum _SortMode { newest, oldest, name, size }

class FileBrowserScreen extends ConsumerStatefulWidget {
  const FileBrowserScreen({super.key, required this.locationKey});

  final String locationKey;

  @override
  ConsumerState<FileBrowserScreen> createState() => _FileBrowserScreenState();
}

class _FileBrowserScreenState extends ConsumerState<FileBrowserScreen> {
  int _filter = 0; // all, folders, pdfs, images
  bool _grid = false;
  bool _searching = false;
  _SortMode _sort = _SortMode.newest;
  String _query = '';
  final _searchController = TextEditingController();
  bool _importing = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String get _title {
    switch (widget.locationKey) {
      case 'internal':
        return 'Internal Storage';
      case 'downloads':
        return 'Downloads';
      default:
        return 'Processed files';
    }
  }

  List<AppFile> _sourceFiles() {
    final library = ref.watch(libraryProvider);
    switch (widget.locationKey) {
      case 'internal':
        return library.all;
      case 'downloads':
        return library.downloads;
      default:
        return library.processed;
    }
  }

  List<AppFile> _visibleFiles() {
    var files = _sourceFiles();
    if (_filter == 2) files = files.where((f) => f.isPdf).toList();
    if (_filter == 3) files = files.where((f) => f.isImage).toList();
    if (_query.trim().isNotEmpty) {
      final q = _query.trim().toLowerCase();
      files = files.where((f) => f.name.toLowerCase().contains(q)).toList();
    }
    switch (_sort) {
      case _SortMode.newest:
        files.sort((a, b) => b.modified.compareTo(a.modified));
        break;
      case _SortMode.oldest:
        files.sort((a, b) => a.modified.compareTo(b.modified));
        break;
      case _SortMode.name:
        files.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
        break;
      case _SortMode.size:
        files.sort((a, b) => b.sizeBytes.compareTo(a.sizeBytes));
        break;
    }
    return files;
  }

  Future<void> _import() async {
    if (_importing) return;
    setState(() => _importing = true);
    try {
      final files = await ref.read(libraryProvider.notifier).pickAndImport();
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

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final files = _visibleFiles();
    final showFolders = _filter == 1 && widget.locationKey == 'internal';
    const tabLabels = ['All files', 'Folders', 'PDFs', 'Images'];

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 4, 8, 0),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back_rounded),
                    tooltip: 'Back',
                  ),
                  Expanded(
                    child: Text(
                      _title,
                      style: context.texts.titleLarge?.copyWith(fontSize: 18),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Search',
                    onPressed: () {
                      setState(() {
                        _searching = !_searching;
                        if (!_searching) {
                          _query = '';
                          _searchController.clear();
                        }
                      });
                    },
                    icon: Icon(
                      _searching ? Icons.close_rounded : Icons.search_rounded,
                    ),
                  ),
                  IconButton(
                    tooltip: _grid ? 'List view' : 'Grid view',
                    onPressed: () => setState(() => _grid = !_grid),
                    icon: Icon(
                      _grid ? Icons.view_list_rounded : Icons.grid_view_rounded,
                    ),
                  ),
                  PopupMenuButton<_SortMode>(
                    tooltip: 'Sort by',
                    icon: const Icon(Icons.swap_vert_rounded),
                    onSelected: (mode) => setState(() => _sort = mode),
                    itemBuilder: (context) => [
                      _sortItem(
                        _SortMode.newest,
                        'Newest first',
                        Icons.schedule_rounded,
                      ),
                      _sortItem(
                        _SortMode.oldest,
                        'Oldest first',
                        Icons.history_rounded,
                      ),
                      _sortItem(
                        _SortMode.name,
                        'Name (A-Z)',
                        Icons.sort_by_alpha_rounded,
                      ),
                      _sortItem(
                        _SortMode.size,
                        'Largest first',
                        Icons.data_usage_rounded,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: SelectableChipRow(
                  labels: tabLabels,
                  selectedIndex: _filter,
                  onSelected: (i) => setState(() => _filter = i),
                  scrollable: true,
                ),
              ),
            ),
            if (_searching)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
                child: TextField(
                  controller: _searchController,
                  autofocus: true,
                  decoration: const InputDecoration(
                    hintText: 'Search in this folder',
                    prefixIcon: Icon(Icons.search_rounded, size: 20),
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
            const SizedBox(height: 12),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => ref.read(libraryProvider.notifier).refresh(),
                color: c.primary,
                child: _buildContent(files, showFolders),
              ),
            ),
          ],
        ),
      ),
    );
  }

  PopupMenuItem<_SortMode> _sortItem(
    _SortMode mode,
    String label,
    IconData icon,
  ) {
    final selected = _sort == mode;
    return PopupMenuItem<_SortMode>(
      value: mode,
      child: Row(
        children: [
          Icon(icon, size: 18),
          const SizedBox(width: 10),
          Expanded(child: Text(label)),
          if (selected) const Icon(Icons.check_rounded, size: 18),
        ],
      ),
    );
  }

  Widget _buildContent(List<AppFile> files, bool showFolders) {
    if (showFolders) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
        children: [
          FolderRow(
            icon: Icons.download_rounded,
            title: 'Downloads',
            subtitle: 'Imported files',
            onTap: () => Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (_) =>
                    const FileBrowserScreen(locationKey: 'downloads'),
              ),
            ),
          ),
          FolderRow(
            icon: Icons.auto_awesome_motion_rounded,
            title: 'Processed files',
            subtitle: 'Tool outputs',
            onTap: () => Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (_) =>
                    const FileBrowserScreen(locationKey: 'processed'),
              ),
            ),
          ),
        ],
      );
    }
    if (files.isEmpty) {
      final isInternalOrDownloads = widget.locationKey != 'processed';
      return ListView(
        children: [
          const SizedBox(height: 40),
          EmptyState(
            icon: _query.isNotEmpty
                ? Icons.search_off_rounded
                : Icons.folder_open_rounded,
            title: _query.isNotEmpty
                ? 'No matching files'
                : 'No files here yet',
            subtitle: _query.isNotEmpty
                ? 'Try a different file name.'
                : widget.locationKey == 'processed'
                ? 'Run any tool and its output will be saved here.'
                : 'Import documents and they will appear in this folder.',
            actionLabel: _query.isEmpty && isInternalOrDownloads && !_importing
                ? 'Import files'
                : null,
            onAction: _import,
          ),
        ],
      );
    }
    if (_grid) {
      return GridView.builder(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
        physics: const AlwaysScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 0.82,
        ),
        itemCount: files.length,
        itemBuilder: (context, index) {
          final file = files[index];
          return FileGridTile(
            file: file,
            onTap: () => openAppFile(context, ref, file),
            onMore: () => showFileActionsSheet(context, ref, file),
          );
        },
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: files.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final file = files[index];
        return FileRowCard(
          file: file,
          onTap: () => openAppFile(context, ref, file),
          onMore: () => showFileActionsSheet(context, ref, file),
        );
      },
    );
  }
}
