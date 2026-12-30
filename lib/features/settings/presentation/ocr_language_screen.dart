import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/state/providers.dart';
import '../../../app/theme/app_theme.dart';

class OcrLanguageScreen extends ConsumerWidget {
  const OcrLanguageScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final c = context.colors;
    final selected = settings.ocrLanguages.toSet();

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 4, 12, 4),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back_rounded),
                    tooltip: 'Back',
                  ),
                  Expanded(
                    child: Text(
                      'OCR languages',
                      style: context.texts.titleLarge?.copyWith(fontSize: 18),
                    ),
                  ),
                  if (selected.length > 1)
                    TextButton(
                      onPressed: () => ref
                          .read(settingsProvider.notifier)
                          .setOcrLanguages(['en-US']),
                      child: const Text('Reset'),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Text(
                'Choose one or more languages. Recognition is powered by Apple Vision on this device, so only languages supported by your iOS version can be used.',
                style: context.texts.bodySmall?.copyWith(
                  fontSize: 12.5,
                  height: 1.45,
                ),
              ),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
                itemCount: kOcrLanguages.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final lang = kOcrLanguages[index];
                  final isSelected = selected.contains(lang.code);
                  return Material(
                    color: isSelected
                        ? c.primarySoft.withValues(
                            alpha: context.isDark ? 0.22 : 0.65,
                          )
                        : c.surface,
                    borderRadius: BorderRadius.circular(14),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () {
                        final next = selected.toSet();
                        if (isSelected) {
                          next.remove(lang.code);
                        } else {
                          next.add(lang.code);
                        }
                        final ordered = kOcrLanguages
                            .where((l) => next.contains(l.code))
                            .map((l) => l.code)
                            .toList();
                        ref
                            .read(settingsProvider.notifier)
                            .setOcrLanguages(ordered);
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSelected
                                ? c.primary.withValues(alpha: 0.5)
                                : c.border,
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 13,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    lang.name,
                                    style: context.texts.titleMedium,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    lang.code,
                                    style: context.texts.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              isSelected
                                  ? Icons.check_circle_rounded
                                  : Icons.circle_outlined,
                              color: isSelected ? c.primary : c.border,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
              decoration: BoxDecoration(
                color: c.surface,
                border: Border(top: BorderSide(color: c.border)),
              ),
              child: SafeArea(
                top: false,
                child: Text(
                  '${selected.length} language${selected.length == 1 ? '' : 's'} selected. More languages improve coverage but recognition takes longer for each additional language.',
                  textAlign: TextAlign.center,
                  style: context.texts.bodySmall?.copyWith(fontSize: 12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
