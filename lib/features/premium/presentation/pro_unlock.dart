import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/state/pro_provider.dart';
import '../../../app/state/providers.dart';
import '../../../services/ad_service.dart';
import '../../../shared/widgets/feedback.dart';

enum ProUnlockChoice { unlocked, subscribe, dismissed }

/// Checks whether a free user may run a task.
///
/// Pro subscribers always pass. Free tools pass while daily free tasks remain;
/// after the 3 daily tasks are used up, the dialog offers a one-time rewarded
/// unlock or a Pro subscription. Pro-only tools ([proTool] true) always show
/// the dialog for free users and do not consume a daily free task. A rewarded
/// video never activates Pro: it only unlocks the current feature for one use.
Future<bool> ensureTaskAccess(
  BuildContext context,
  WidgetRef ref, {
  String? featureLabel,
  bool proTool = false,
}) async {
  if (ref.read(proProvider).isPro) return true;
  if (!proTool && ref.read(libraryProvider).freeTasks > 0) return true;

  final choice =
      await showDialog<ProUnlockChoice>(
        context: context,
        barrierDismissible: false,
        builder: (_) => ProUnlockDialog(
          featureLabel: featureLabel,
          proTool: proTool,
          onUnlock: () => unlockOneUseWithAd(context),
        ),
      ) ??
      ProUnlockChoice.dismissed;
  if (!context.mounted) return false;

  if (choice == ProUnlockChoice.subscribe) {
    await context.push('/premium');
    if (!context.mounted) return false;
    return ref.read(proProvider).isPro;
  }
  return choice == ProUnlockChoice.unlocked;
}

/// Shows a rewarded video and unlocks the current feature for one use only if
/// the video is fully watched.
Future<bool> unlockOneUseWithAd(BuildContext context) async {
  final result = await AdService.showRewardedAd();
  if (!context.mounted) return false;

  switch (result) {
    case RewardedAdResult.rewarded:
      showAppSnack(
        context,
        'Reward earned. This feature is unlocked for one use.',
        success: true,
      );
      return true;
    case RewardedAdResult.dismissed:
      showAppSnack(
        context,
        'Ad closed early. Watch the full video to unlock one use.',
        error: true,
      );
      return false;
    case RewardedAdResult.unavailable:
      showAppSnack(
        context,
        'No rewarded ad is ready right now. Please try again in a moment.',
        error: true,
      );
      return false;
    case RewardedAdResult.failed:
      showAppSnack(
        context,
        'Could not show the ad. Please try again.',
        error: true,
      );
      return false;
  }
}

/// Prompt shown when a free user opens a Pro tool or uses all daily tasks.
class ProUnlockDialog extends StatefulWidget {
  const ProUnlockDialog({
    super.key,
    required this.onUnlock,
    this.featureLabel,
    this.proTool = false,
  });

  final Future<bool> Function() onUnlock;
  final String? featureLabel;
  final bool proTool;

  @override
  State<ProUnlockDialog> createState() => _ProUnlockDialogState();
}

class _ProUnlockDialogState extends State<ProUnlockDialog> {
  bool _busy = false;

  Future<void> _watchAd() async {
    if (_busy) return;
    setState(() => _busy = true);
    final unlocked = await widget.onUnlock();
    if (!mounted) return;
    setState(() => _busy = false);
    if (unlocked) {
      Navigator.of(context).pop(ProUnlockChoice.unlocked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final feature = widget.featureLabel ?? 'this feature';
    return AlertDialog(
      icon: Icon(
        widget.proTool
            ? Icons.lock_open_rounded
            : Icons.workspace_premium_rounded,
        size: 36,
      ),
      title: Text(widget.proTool ? 'Pro tool' : 'Unlock one more use'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _busy
                ? 'Loading your video ad...'
                : widget.proTool
                ? '$feature is a Pro tool. Watch a short video to use it '
                      'once, or subscribe to Pro for unlimited use.'
                : 'You have used all 3 free tasks for today. Watch a short '
                      'video to use $feature once, or subscribe to Pro for '
                      'unlimited tasks and no banner ads.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 10),
          TextButton.icon(
            onPressed: _busy
                ? null
                : () => Navigator.of(context).pop(ProUnlockChoice.subscribe),
            icon: const Icon(Icons.workspace_premium_outlined, size: 18),
            label: const Text('See subscription plans'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy
              ? null
              : () => Navigator.of(context).pop(ProUnlockChoice.dismissed),
          child: const Text('Not now'),
        ),
        FilledButton.icon(
          onPressed: _busy ? null : _watchAd,
          icon: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.play_circle_fill_rounded, size: 19),
          label: Text(_busy ? 'Please wait...' : 'Watch ad'),
        ),
      ],
    );
  }
}
