import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdfx/pdfx.dart';

import '../../../app/state/providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/models/app_file.dart';
import '../../../shared/widgets/feedback.dart';
import '../../files/presentation/file_actions.dart';

class PdfViewerScreen extends ConsumerStatefulWidget {
  const PdfViewerScreen({super.key, required this.path, this.name});

  final String path;
  final String? name;

  @override
  ConsumerState<PdfViewerScreen> createState() => _PdfViewerScreenState();
}

class _PdfViewerScreenState extends ConsumerState<PdfViewerScreen> {
  PdfControllerPinch? _controller;
  AppFile? _file;
  String? _loadError;
  int _page = 1;
  int _pagesCount = 0;
  bool _isImage = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final path = widget.path;
    final f = File(path);
    if (path.isEmpty || !f.existsSync()) {
      setState(() => _loadError = 'This file no longer exists on this device.');
      return;
    }
    final file = await ref.read(storageServiceProvider).find(path);
    if (!mounted) return;
    final isImage = file?.isImage ?? false;
    setState(() {
      _file = file;
      _isImage = isImage;
    });
    await ref.read(libraryProvider.notifier).markOpened(path);
    if (isImage) return;
    try {
      final document = PdfDocument.openFile(path);
      final controller = PdfControllerPinch(document: document, initialPage: 1);
      if (!mounted) {
        controller.dispose();
        return;
      }
      setState(() => _controller = controller);
      controller.pageListenable.addListener(_onPageChanged);
    } catch (e) {
      if (mounted) {
        setState(
          () => _loadError =
              'Could not open this PDF. It may be password-protected or damaged.\nUse Unlock PDF or Repair PDF from the Tools tab first.',
        );
      }
    }
  }

  void _onPageChanged() {
    final current = _controller?.pageListenable.value ?? 1;
    if (current != _page && mounted) {
      setState(() => _page = current);
    }
  }

  @override
  void dispose() {
    _controller?.pageListenable.removeListener(_onPageChanged);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final name = widget.name ?? _file?.name ?? widget.path.split('/').last;
    final subtitle = _file != null
        ? '${_file!.typeLabel} - ${_file!.sizeLabel}${_pagesCount > 0 ? ' - $_pagesCount page${_pagesCount == 1 ? '' : 's'}' : ''}'
        : null;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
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
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.texts.titleMedium,
                        ),
                        if (subtitle != null)
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.texts.bodySmall?.copyWith(
                              fontSize: 11.5,
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Share',
                    onPressed: _file == null
                        ? null
                        : () => shareAppFile(context, _file!),
                    icon: const Icon(Icons.ios_share_rounded),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'More options',
                    icon: const Icon(Icons.more_vert_rounded),
                    onSelected: _onMenuAction,
                    itemBuilder: (context) => const [
                      PopupMenuItem(
                        value: 'info',
                        child: Row(
                          children: [
                            Icon(Icons.info_outline_rounded, size: 19),
                            SizedBox(width: 10),
                            Text('File info'),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'bin',
                        child: Row(
                          children: [
                            Icon(Icons.delete_outline_rounded, size: 19),
                            SizedBox(width: 10),
                            Text('Move to Bin'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(child: _buildBody(context, c)),
            if (!_isImage &&
                _controller != null &&
                _pagesCount > 0 &&
                _loadError == null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: c.background,
                  border: Border(top: BorderSide(color: c.border)),
                ),
                child: SafeArea(
                  top: false,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: c.border),
                      ),
                      child: Text(
                        'Page $_page of $_pagesCount  -  pinch to zoom',
                        style: context.texts.bodySmall?.copyWith(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, PdflyColors c) {
    if (_loadError != null) {
      return ErrorView(title: 'Cannot preview file', message: _loadError!);
    }
    if (_file == null) {
      return const ProgressOverlay(
        title: 'Opening document',
        subtitle: 'Preparing preview...',
      );
    }
    if (_isImage) {
      return Container(
        width: double.infinity,
        color: c.surfaceAlt,
        child: InteractiveViewer(
          minScale: 1,
          maxScale: 6,
          child: Center(
            child: Image.file(
              File(widget.path),
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => Center(
                child: Text(
                  'This image could not be displayed.',
                  style: context.texts.bodyMedium?.copyWith(
                    color: c.textSecondary,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }
    final controller = _controller;
    if (controller == null) {
      return const ProgressOverlay(
        title: 'Opening document',
        subtitle: 'Loading pages...',
      );
    }
    return Container(
      color: c.surfaceAlt,
      child: PdfViewPinch(
        controller: controller,
        padding: 14,
        minScale: 1.0,
        maxScale: 8.0,
        backgroundDecoration: BoxDecoration(color: c.surfaceAlt),
        onDocumentLoaded: (doc) {
          if (!mounted) return;
          setState(() => _pagesCount = doc.pagesCount);
        },
        onDocumentError: (error) {
          if (!mounted) return;
          setState(() {
            _loadError =
                'Could not render this PDF. It may be password-protected or damaged.\nUse Unlock PDF or Repair PDF from the Tools tab first.';
          });
        },
        onPageChanged: (page) {
          if (page != _page && mounted) setState(() => _page = page);
        },
      ),
    );
  }

  Future<void> _onMenuAction(String action) async {
    final file = _file;
    if (file == null) return;
    if (action == 'info') {
      await showInfoSheet(
        context,
        title: file.name,
        icon: Icons.description_rounded,
        message:
            'Type: ${file.typeLabel}\nSize: ${file.sizeLabel} (${file.sizeBytes} bytes)\nModified: ${file.dateLabel}\nLocation: ${file.location.label}\nPages: ${_pagesCount > 0 ? _pagesCount : 'n/a'}\nPath: ${file.path}',
        actionLabel: 'Close',
      );
      return;
    }
    if (action == 'bin') {
      final ok = await showConfirmDialog(
        context,
        title: 'Move to Bin?',
        message:
            '${file.name} will be moved to Bin. You can restore it later from Files > Bin.',
        confirmLabel: 'Move to Bin',
        destructive: true,
      );
      if (!ok || !mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      await ref.read(libraryProvider.notifier).moveToBin(file);
      if (!mounted) return;
      Navigator.of(context).maybePop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('Moved ${file.name} to Bin')));
    }
  }
}
