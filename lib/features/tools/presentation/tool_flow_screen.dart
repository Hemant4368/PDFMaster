import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/constants/tool_catalog.dart';
import '../../../app/state/pro_provider.dart';
import '../../../app/state/providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/models/app_file.dart';
import '../../../services/ad_service.dart';
import '../../../shared/widgets/branding.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/feedback.dart';
import '../../../shared/widgets/file_widgets.dart';
import '../../files/presentation/file_actions.dart';
import '../../premium/presentation/pro_unlock.dart';
import 'tool_models.dart';
import 'tool_options_basic.dart';
import 'tool_options_editors.dart';
import 'tool_options_markup.dart';
import 'tool_picker_view.dart';

enum _FlowStep { picker, options, success }

class ToolFlowScreen extends ConsumerStatefulWidget {
  const ToolFlowScreen({super.key, required this.toolId});

  final String toolId;

  @override
  ConsumerState<ToolFlowScreen> createState() => _ToolFlowScreenState();
}

class _ToolFlowScreenState extends ConsumerState<ToolFlowScreen> {
  ToolDefinition? _tool;
  _FlowStep _step = _FlowStep.picker;
  final List<AppFile> _selected = [];
  bool _processing = false;
  ToolOutcome? _outcome;

  bool get _skipsPicker =>
      _tool?.id == 'create_pdf' || _tool?.id == 'pdf_to_pdfa';

  @override
  void initState() {
    super.initState();
    _tool = toolById(widget.toolId);
    if (_tool != null && _skipsPicker) {
      _step = _FlowStep.options;
    }
  }

  void _finish() {
    if (context.canPop()) {
      Navigator.of(context).pop();
    } else {
      context.go('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final tool = _tool;
    if (tool == null) {
      return Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              AppPageHeader(title: 'Tool unavailable', onBack: _finish),
              Expanded(
                child: ErrorView(
                  title: 'Tool not found',
                  message:
                      'The tool "${widget.toolId}" is not part of this build of PDFly.',
                  onRetry: () => context.go('/tools'),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return PopScope(
      canPop: !_processing,
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: Stack(
            children: [
              Positioned.fill(child: _buildContent(context, tool)),
              if (_processing)
                Positioned.fill(
                  child: AbsorbPointer(
                    child: ProgressOverlay(
                      title: tool.title,
                      subtitle:
                          'Processing on your device. Keep PDFly open for a moment...',
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, ToolDefinition tool) {
    switch (_step) {
      case _FlowStep.picker:
        return ToolPickerView(
          tool: tool,
          initialSelection: _selected,
          onSelectionChanged: (files) {
            _selected
              ..clear()
              ..addAll(files);
          },
          onNext: (files) {
            setState(() {
              _selected
                ..clear()
                ..addAll(files);
              _step = _FlowStep.options;
            });
          },
        );
      case _FlowStep.options:
        return Column(
          children: [
            AppPageHeader(
              title: tool.title,
              subtitle: _selected.isEmpty
                  ? tool.description
                  : _selected.length == 1
                  ? _selected.first.name
                  : '${_selected.length} files selected',
              onBack: _processing
                  ? null
                  : () {
                      if (_skipsPicker) {
                        _finish();
                      } else {
                        setState(() => _step = _FlowStep.picker);
                      }
                    },
              actions: [
                if (!_skipsPicker)
                  IconButton(
                    tooltip: 'Change files',
                    onPressed: _processing
                        ? null
                        : () => setState(() => _step = _FlowStep.picker),
                    icon: const Icon(Icons.swap_horiz_rounded),
                  ),
              ],
            ),
            Expanded(child: _buildPanel(tool)),
          ],
        );
      case _FlowStep.success:
        return _buildSuccess(context, tool);
    }
  }

  Widget _buildPanel(ToolDefinition tool) {
    final files = _selected;
    Widget errorPanel() => ToolPanelScaffold(
      actionLabel: tool.title,
      onAction: null,
      children: [
        ToolInfoBox(
          message:
              'No files were selected for this tool. Go back and pick a file to continue.',
          icon: Icons.folder_off_outlined,
          accent: context.colors.danger,
        ),
      ],
    );

    switch (tool.id) {
      case 'merge':
        return MergeToolPanel(files: files, execute: _execute);
      case 'split':
        return SplitToolPanel(files: files, execute: _execute);
      case 'compress':
        return CompressToolPanel(files: files, execute: _execute);
      case 'pdf_to_word':
        return PdfToOfficePanel(
          files: files,
          execute: _execute,
          target: 'word',
        );
      case 'pdf_to_powerpoint':
        return PdfToOfficePanel(
          files: files,
          execute: _execute,
          target: 'powerpoint',
        );
      case 'pdf_to_excel':
        return PdfToOfficePanel(
          files: files,
          execute: _execute,
          target: 'excel',
        );
      case 'word_to_pdf':
        return OfficeToPdfPanel(files: files, execute: _execute, kind: 'word');
      case 'powerpoint_to_pdf':
        return OfficeToPdfPanel(
          files: files,
          execute: _execute,
          kind: 'powerpoint',
        );
      case 'excel_to_pdf':
        return OfficeToPdfPanel(files: files, execute: _execute, kind: 'excel');
      case 'edit_pdf':
        return EditPdfPanel(files: files, execute: _execute);
      case 'pdf_to_jpg':
        return PdfToJpgPanel(files: files, execute: _execute);
      case 'image_to_pdf':
        return ImageToPdfPanel(files: files, execute: _execute);
      case 'page_numbers':
        return PageNumbersPanel(files: files, execute: _execute);
      case 'watermark':
        return WatermarkPanel(files: files, execute: _execute);
      case 'rotate_pdf':
        return RotatePdfPanel(files: files, execute: _execute);
      case 'unlock_pdf':
        return UnlockPdfPanel(files: files, execute: _execute);
      case 'protect_pdf':
        return ProtectPdfPanel(files: files, execute: _execute);
      case 'organize_pdf':
        return OrganizePanel(files: files, execute: _execute);
      case 'repair_pdf':
        return RepairPdfPanel(files: files, execute: _execute);
      case 'sign_pdf':
        return SignPdfPanel(files: files, execute: _execute);
      case 'extract_txt':
        return ExtractTxtPanel(files: files, execute: _execute);
      case 'create_pdf':
        return CreatePdfPanel(execute: _execute);
      case 'ocr_pdf':
        return OcrToolPanel(files: files, execute: _execute);
      case 'pdf_to_pdfa':
        return const PdfaNoticePanel();
      case 'crop_pdf':
        return CropPanel(files: files, execute: _execute);
      case 'compress_image':
        return ImageCompressPanel(files: files, execute: _execute);
      case 'convert_to_jpg':
        return ImageConvertToJpgPanel(files: files, execute: _execute);
      case 'convert_from_jpg':
        return ImageConvertFromJpgPanel(files: files, execute: _execute);
      case 'resize_image':
        return ImageResizePanel(files: files, execute: _execute);
      default:
        return errorPanel();
    }
  }

  Future<void> _execute(Future<ToolOutcome> Function() action) async {
    if (_processing) return;

    // Free users get 3 tasks per day for regular tools. Pro tools require a
    // subscription, or a rewarded video for one single use. Once the daily
    // limit is exhausted, regular tools can also be unlocked once by video.
    // A rewarded video never activates Pro.
    final isProTool = _tool?.isPro ?? false;
    final canRun = await ensureTaskAccess(
      context,
      ref,
      featureLabel: _tool?.title ?? 'this tool',
      proTool: isProTool,
    );
    if (!mounted || !canRun) return;

    setState(() => _processing = true);
    // Let the progress overlay paint before heavy work begins.
    await Future<void>.delayed(const Duration(milliseconds: 50));
    try {
      final raw = await action();
      final valid = raw.files.where((f) => File(f.path).existsSync()).toList();
      if (valid.isEmpty) {
        throw ToolInputException(
          'The operation finished but did not produce an output file.',
        );
      }
      final outcome = ToolOutcome(
        files: valid,
        message: raw.message,
        notes: raw.notes,
      );
      await ref.read(libraryProvider.notifier).refresh();
      if (!ref.read(proProvider).isPro && !isProTool) {
        await ref.read(libraryProvider.notifier).consumeTask();
      }
      if (!mounted) return;
      setState(() {
        _processing = false;
        _outcome = outcome;
        _step = _FlowStep.success;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _processing = false);
      final message = _friendlyError(e);
      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          final c = dialogContext.colors;
          return AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.error_outline_rounded, color: Color(0xFFE5484D)),
                SizedBox(width: 8),
                Expanded(child: Text('Couldn\'t finish')),
              ],
            ),
            content: SingleChildScrollView(
              child: Text(
                message,
                style: dialogContext.texts.bodyMedium?.copyWith(
                  color: c.textSecondary,
                  height: 1.5,
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('OK'),
              ),
            ],
          );
        },
      );
    }
  }

  String _friendlyError(Object error) {
    var text = error.toString();
    text = text.replaceFirst(
      RegExp(
        r'^(Exception|ToolInputException|NativePdfException|DocumentException|ImageOpException|FileSystemException):\s*',
      ),
      '',
    );
    if (text.trim().isEmpty) {
      text = 'Something went wrong while processing the file.';
    }
    return text;
  }

  Widget _buildSuccess(BuildContext context, ToolDefinition tool) {
    final c = context.colors;
    final outcome = _outcome!;
    final library = ref.watch(libraryProvider);
    final isPro = ref.watch(proProvider).isPro;
    final single = outcome.files.length == 1 ? outcome.files.first : null;

    return Column(
      children: [
        AppPageHeader(title: tool.title, onBack: _finish),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
            children: [
              const SizedBox(height: 8),
              Center(
                child: Container(
                  width: 86,
                  height: 86,
                  decoration: BoxDecoration(
                    color: c.successSoft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.check_rounded, color: c.success, size: 46),
                ),
              ),
              const SizedBox(height: 18),
              Center(
                child: Text(
                  'Process finished',
                  textAlign: TextAlign.center,
                  style: context.texts.headlineMedium,
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: Text(
                  outcome.message,
                  textAlign: TextAlign.center,
                  style: context.texts.bodyMedium?.copyWith(
                    color: c.textSecondary,
                    height: 1.5,
                  ),
                ),
              ),
              const SizedBox(height: 22),
              if (single != null)
                FileRowCard(
                  file: single,
                  subtitle:
                      '${single.typeLabel} - ${single.sizeLabel} - Processed files',
                  onTap: () => _openOutput(single),
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    color: c.textTertiary,
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(AppRadii.card),
                    border: Border.all(color: c.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.folder_copy_outlined,
                            size: 19,
                            color: c.primary,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${outcome.files.length} files saved to Processed',
                            style: context.texts.titleSmall,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      for (
                        var i = 0;
                        i < outcome.files.length && i < 5;
                        i++
                      ) ...[
                        if (i > 0) Divider(height: 1, color: c.border),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              FileTypeBadge(
                                extension: outcome.files[i].extension,
                                size: 30,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  outcome.files[i].name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.texts.bodySmall?.copyWith(
                                    fontSize: 12.5,
                                    color: c.textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                outcome.files[i].sizeLabel,
                                style: context.texts.bodySmall?.copyWith(
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (outcome.files.length > 5)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            '+ ${outcome.files.length - 5} more files in Processed',
                            style: context.texts.bodySmall,
                          ),
                        ),
                    ],
                  ),
                ),
              if (outcome.notes != null) ...[
                const SizedBox(height: 12),
                Text(
                  outcome.notes!,
                  style: context.texts.bodySmall?.copyWith(fontSize: 12),
                ),
              ],
              const SizedBox(height: 22),
              PrimaryButton(
                label: single != null ? 'Go to file' : 'View all files',
                icon: single != null
                    ? Icons.open_in_new_rounded
                    : Icons.folder_open_rounded,
                onPressed: () {
                  if (single != null) {
                    _openOutput(single);
                  } else {
                    context.pushReplacement(
                      '/files/browser?location=processed',
                    );
                  }
                },
              ),
              if (single != null) ...[
                const SizedBox(height: 10),
                SecondaryButton(
                  label: 'Share',
                  icon: Icons.ios_share_rounded,
                  onPressed: () => shareAppFile(context, single),
                ),
              ],
              const SizedBox(height: 18),
              PremiumBanner(
                freeTasks: library.freeTasks,
                isPro: isPro,
                onTap: () => context.push('/premium'),
              ),
              const SizedBox(height: 16),
              Center(
                child: TextButton(
                  onPressed: () async {
                    if (!ref.read(proProvider).isPro) {
                      await AdService.maybeShowInterstitial();
                    }
                    if (!mounted) return;
                    _finish();
                  },
                  child: const Text('Done'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _openOutput(AppFile file) {
    context.pushReplacement(
      '/viewer?path=${Uri.encodeQueryComponent(file.path)}&name=${Uri.encodeQueryComponent(file.name)}',
    );
  }
}
