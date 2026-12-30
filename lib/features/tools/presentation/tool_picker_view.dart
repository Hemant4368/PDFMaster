import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/constants/tool_catalog.dart';
import '../../../app/state/providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/models/app_file.dart';
import '../../../shared/widgets/branding.dart';
import '../../../shared/widgets/feedback.dart';
import '../../../shared/widgets/file_widgets.dart';

/// In-app file picker matching the reference's "select files then Next" step.
/// Lists files already in the PDFly library that the tool accepts and lets the
/// user import more from the system document picker.
class ToolPickerView extends ConsumerStatefulWidget {
  const ToolPickerView({
    super.key,
    required this.tool,
    required this.initialSelection,
    required this.onSelectionChanged,
    required this.onNext,
  });

  final ToolDefinition tool;
  final List<AppFile> initialSelection;
  final ValueChanged<List<AppFile>> onSelectionChanged;
  final ValueChanged<List<AppFile>> onNext;

  @override
  ConsumerState<ToolPickerView> createState() => _ToolPickerViewState();
}

class _ToolPickerViewState extends ConsumerState<ToolPickerView> {
  late List<AppFile> _selected;
  bool _importing = false;
  int _sourceFilter = 0; // all, downloads, processed

  @override
  void initState() {
    super.initState();
    _selected = [...widget.initialSelection];
  }

  bool get _isMulti => widget.tool.minFiles > 1 || widget.tool.maxFiles != null;
  int? get _maxFiles => widget.tool.maxFiles;

  void _notify() {
    widget.onSelectionChanged(List.unmodifiable(_selected));
  }

  void _toggle(AppFile file) {
    final existing = _selected.indexWhere((f) => f.path == file.path);
    if (existing >= 0) {
      setState(() => _selected.removeAt(existing));
    } else {
      if (!_isMulti) {
        setState(() => _selected = [file]);
      } else if (_maxFiles != null && _selected.length >= _maxFiles!) {
        showAppSnack(
          context,
          'You can select up to ${_maxFiles!} files for this tool.',
          error: true,
        );
        return;
      } else {
        setState(() => _selected.add(file));
      }
    }
    _notify();
  }

  Future<void> _import() async {
    if (_importing) return;
    setState(() => _importing = true);
    try {
      final imported = await ref
          .read(libraryProvider.notifier)
          .pickAndImport(
            allowedExtensions: widget.tool.acceptedExtensions,
            allowMultiple: _isMulti,
          );
      if (!mounted) return;
      if (imported.isNotEmpty) {
        final accepted = imported
            .where((f) => widget.tool.accepts(f.extension))
            .toList();
        if (accepted.isNotEmpty) {
          setState(() {
            if (!_isMulti) {
              _selected = [accepted.last];
            } else {
              for (final f in accepted) {
                if (_selected.any((s) => s.path == f.path)) continue;
                if (_maxFiles != null && _selected.length >= _maxFiles!) break;
                _selected.add(f);
              }
            }
            _sourceFilter = 0;
          });
          _notify();
          final skipped = imported.length - accepted.length;
          showAppSnack(
            context,
            skipped > 0
                ? 'Added ${accepted.length} file${accepted.length == 1 ? '' : 's'}. $skipped unsupported file${skipped == 1 ? ' was' : 's were'} skipped.'
                : 'Added ${accepted.length} file${accepted.length == 1 ? '' : 's'} to Downloads',
            success: true,
          );
        } else {
          showAppSnack(
            context,
            '${widget.tool.title} does not accept the selected file type.',
            error: true,
          );
        }
      }
    } catch (e) {
      if (mounted) showAppSnack(context, 'Import failed: $e', error: true);
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(libraryProvider);
    final c = context.colors;
    final all = library.all
        .where((f) => widget.tool.accepts(f.extension))
        .toList();
    final files = all.where((f) {
      if (_sourceFilter == 1) return f.location == AppLocation.downloads;
      if (_sourceFilter == 2) return f.location == AppLocation.processed;
      return true;
    }).toList();

    final minFiles = widget.tool.minFiles;
    final canProceed =
        _selected.length >= minFiles &&
        (_maxFiles == null || _selected.length <= _maxFiles!);

    return Column(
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            widget.tool.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.texts.titleLarge?.copyWith(
                              fontSize: 18,
                            ),
                          ),
                        ),
                        if (widget.tool.isPro) ...[
                          const SizedBox(width: 6),
                          const ProBadge(compact: true),
                        ],
                      ],
                    ),
                    Text(
                      widget.tool.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Select ${widget.tool.category == ToolCategory.image ? 'images' : 'files'}',
                  style: context.texts.titleMedium,
                ),
              ),
              TextButton.icon(
                onPressed: _importing ? null : _import,
                icon: _importing
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.add_rounded, size: 18),
                label: const Text('Import'),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  minimumSize: const Size(0, 34),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 2, 18, 8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Wrap(
              spacing: 8,
              children: List.generate(3, (i) {
                final label = ['All', 'Downloads', 'Processed'][i];
                final selected = _sourceFilter == i;
                return GestureDetector(
                  onTap: () => setState(() => _sourceFilter = i),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: selected ? c.primarySoft : c.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: selected
                            ? c.primary.withValues(alpha: 0.4)
                            : c.border,
                      ),
                    ),
                    child: Text(
                      label,
                      style: context.texts.labelSmall?.copyWith(
                        fontSize: 11.5,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: selected
                            ? (context.isDark
                                  ? const Color(0xFF3B1B17)
                                  : const Color(0xFF8A231C))
                            : c.textSecondary,
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
        Expanded(
          child: files.isEmpty
              ? ListView(
                  padding: const EdgeInsets.fromLTRB(18, 24, 18, 24),
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 28,
                        horizontal: 20,
                      ),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(AppRadii.card),
                        border: Border.all(color: c.border),
                      ),
                      child: Column(
                        children: [
                          Icon(
                            Icons.folder_open_rounded,
                            size: 40,
                            color: c.textTertiary,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            all.isEmpty
                                ? 'No compatible files yet'
                                : 'No files in this folder',
                            style: context.texts.titleMedium,
                          ),
                          const SizedBox(height: 5),
                          Text(
                            all.isEmpty
                                ? 'Import ${widget.tool.acceptedExtensions.map((e) => '.$e').join(', ')} files to get started.'
                                : 'Switch the filter above or import a new file.',
                            textAlign: TextAlign.center,
                            style: context.texts.bodySmall,
                          ),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: _importing ? null : _import,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 42),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                              ),
                            ),
                            icon: const Icon(
                              Icons.upload_file_rounded,
                              size: 18,
                            ),
                            label: const Text('Import from device'),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 20),
                  itemCount: files.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final file = files[index];
                    final selectedIndex = _selected.indexWhere(
                      (f) => f.path == file.path,
                    );
                    final selected = selectedIndex >= 0;
                    return FileRowCard(
                      file: file,
                      selected: selected,
                      subtitle:
                          '${file.typeLabel} - ${file.sizeLabel} - ${file.location == AppLocation.downloads ? 'Downloads' : 'Processed'}',
                      onTap: () => _toggle(file),
                      trailing: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: selected ? c.primary : Colors.transparent,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: selected ? c.primary : c.border,
                            width: 1.6,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: selected
                            ? _isMulti
                                  ? Text(
                                      '${selectedIndex + 1}',
                                      style: const TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.check_rounded,
                                      size: 17,
                                      color: Colors.white,
                                    )
                            : null,
                      ),
                    );
                  },
                ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
          decoration: BoxDecoration(
            color: c.background,
            border: Border(top: BorderSide(color: c.border)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${_selected.length} ${_isMulti ? 'files' : 'file'} selected',
                        style: context.texts.titleSmall,
                      ),
                    ),
                    if (_maxFiles != null)
                      Text(
                        'Up to ${_maxFiles!}',
                        style: context.texts.bodySmall,
                      ),
                    if (_maxFiles == null && _isMulti)
                      Text('Unlimited', style: context.texts.bodySmall),
                  ],
                ),
                const SizedBox(height: 2),
                if (!canProceed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        _selected.length < minFiles
                            ? 'Select at least $minFiles file${minFiles == 1 ? '' : 's'} to continue'
                            : 'Select no more than ${_maxFiles ?? ''} files',
                        style: context.texts.bodySmall?.copyWith(
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                  ),
                SizedBox(
                  height: 50,
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: canProceed
                        ? () => widget.onNext(List.of(_selected))
                        : null,
                    child: const Text('Next'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
