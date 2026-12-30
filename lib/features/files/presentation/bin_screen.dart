import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/state/providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/feedback.dart';
import '../../../shared/widgets/file_widgets.dart';
import 'file_actions.dart';

class BinScreen extends ConsumerWidget {
  const BinScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final bin = ref.watch(libraryProvider.select((s) => s.bin));
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 4, 10, 4),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back_rounded),
                    tooltip: 'Back',
                  ),
                  Expanded(
                    child: Text(
                      'Bin',
                      style: context.texts.titleLarge?.copyWith(fontSize: 18),
                    ),
                  ),
                  if (bin.isNotEmpty)
                    TextButton(
                      onPressed: () async {
                        final ok = await showConfirmDialog(
                          context,
                          title: 'Empty Bin?',
                          message:
                              '${bin.length} item${bin.length == 1 ? '' : 's'} will be permanently deleted. This cannot be undone.',
                          confirmLabel: 'Empty bin',
                          destructive: true,
                        );
                        if (ok) {
                          await ref.read(libraryProvider.notifier).emptyBin();
                          if (context.mounted) {
                            showAppSnack(context, 'Bin emptied');
                          }
                        }
                      },
                      style: TextButton.styleFrom(foregroundColor: c.danger),
                      child: const Text('Empty Bin'),
                    ),
                ],
              ),
            ),
            Expanded(
              child: bin.isEmpty
                  ? const EmptyState(
                      icon: Icons.delete_outline_rounded,
                      title: 'Bin is empty',
                      subtitle:
                          'Files you move to Bin will appear here. You can restore them at any time.',
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
                      itemCount: bin.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final file = bin[index];
                        return FileRowCard(
                          file: file,
                          onTap: () => showFileActionsSheet(context, ref, file),
                          onMore: () =>
                              showFileActionsSheet(context, ref, file),
                        );
                      },
                    ),
            ),
            if (bin.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                child: Text(
                  'Items in Bin stay on this device until you empty the Bin.',
                  textAlign: TextAlign.center,
                  style: context.texts.bodySmall,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
