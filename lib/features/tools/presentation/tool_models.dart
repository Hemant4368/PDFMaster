import 'package:flutter/material.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/models/app_file.dart';
import '../../../core/utils/formatters.dart';

class ToolInputException implements Exception {
  ToolInputException(this.message);
  final String message;
  @override
  String toString() => message;
}

class ToolOutcome {
  const ToolOutcome({required this.files, required this.message, this.notes});

  final List<AppFile> files;
  final String message;
  final String? notes;
}

/// Callback panels use to run work with the flow's processing overlay and
/// success/error handling. The closure performs the actual work and returns
/// the saved output files.
typedef ToolExecute =
    Future<void> Function(Future<ToolOutcome> Function() action);

String outputName(String sourcePath, String suffix, {String ext = 'pdf'}) =>
    '${fileBaseName(sourcePath)}_$suffix.$ext';

List<int> allPages(int count) => [for (var i = 1; i <= count; i++) i];

List<List<int>> parseRangeGroups(String raw, int pageCount) {
  if (pageCount <= 0) throw ToolInputException('This PDF has no pages.');
  final s = raw
      .trim()
      .toLowerCase()
      .replaceAll('–', '-')
      .replaceAll('—', '-')
      .replaceAll(' ', '');
  if (s.isEmpty) {
    throw ToolInputException('Enter page numbers, for example 1-3, 5.');
  }
  if (s == 'all' || s == '*') return [allPages(pageCount)];
  final groups = <List<int>>[];
  for (final rawPart in s.split(',')) {
    final part = rawPart.trim();
    if (part.isEmpty) continue;
    final dash = part.indexOf('-');
    if (dash < 0) {
      final p = int.tryParse(part);
      if (p == null)
        throw ToolInputException('"$part" is not a valid page number.');
      if (p < 1 || p > pageCount) {
        throw ToolInputException('Page $p is outside 1-$pageCount.');
      }
      groups.add([p]);
    } else {
      final aStr = part.substring(0, dash).trim();
      final bStr = part.substring(dash + 1).trim();
      final a = aStr.isEmpty ? 1 : int.tryParse(aStr);
      final b = bStr.isEmpty ? pageCount : int.tryParse(bStr);
      if (a == null || b == null) {
        throw ToolInputException('"$part" is not a valid page range.');
      }
      if (a < 1 || b < 1 || a > pageCount || b > pageCount) {
        throw ToolInputException('Range "$part" is outside 1-$pageCount.');
      }
      if (a > b) {
        throw ToolInputException('Range "$part" must go from low to high.');
      }
      groups.add([for (var p = a; p <= b; p++) p]);
    }
  }
  if (groups.isEmpty) throw ToolInputException('Enter valid page numbers.');
  return groups;
}

List<int> parsePageList(String raw, int pageCount) {
  final groups = parseRangeGroups(raw, pageCount);
  final out = <int>[];
  for (final group in groups) {
    for (final p in group) {
      if (!out.contains(p)) out.add(p);
    }
  }
  return out;
}

/// Standard layout for a tool option panel: scrollable body and a sticky
/// primary button bottom bar.
class ToolPanelScaffold extends StatelessWidget {
  const ToolPanelScaffold({
    super.key,
    required this.children,
    required this.actionLabel,
    required this.onAction,
    this.actionIcon,
    this.footerNote,
    this.showAction = true,
    this.scrollable = true,
  });

  final List<Widget> children;
  final String actionLabel;
  final VoidCallback? onAction;
  final IconData? actionIcon;
  final String? footerNote;
  final bool showAction;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final body = scrollable
        ? ListView(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
            children: children,
          )
        : Padding(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          );
    return Column(
      children: [
        Expanded(child: body),
        if (showAction)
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
                  if (footerNote != null) ...[
                    Text(
                      footerNote!,
                      textAlign: TextAlign.center,
                      style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
                    ),
                    const SizedBox(height: 8),
                  ],
                  SizedBox(
                    height: 50,
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: onAction,
                      icon: actionIcon == null
                          ? const SizedBox.shrink()
                          : Icon(actionIcon, size: 19),
                      label: Text(actionLabel),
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

class OptionSection extends StatelessWidget {
  const OptionSection({
    super.key,
    this.title,
    this.subtitle,
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });

  final String? title;
  final String? subtitle;
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title!, style: context.texts.titleMedium),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(subtitle!, style: context.texts.bodySmall),
                  ],
                ],
              ),
            ),
          Container(
            width: double.infinity,
            padding: padding,
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: c.border),
            ),
            child: child,
          ),
        ],
      ),
    );
  }
}

class OptionSegmented<T> extends StatelessWidget {
  const OptionSegmented({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.expand = true,
  });

  final List<({T value, String label})> options;
  final T value;
  final ValueChanged<T> onChanged;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final children = options.map((option) {
      final selected = option.value == value;
      return Expanded(
        flex: expand ? 1 : 0,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Material(
            color: selected ? c.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => onChanged(option.value),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 10,
                ),
                child: Text(
                  option.label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.texts.bodySmall?.copyWith(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? c.onPrimary : c.textSecondary,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }).toList();
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: c.surfaceAlt,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: c.border),
      ),
      child: Row(children: children),
    );
  }
}

class OptionChips<T> extends StatelessWidget {
  const OptionChips({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final List<({T value, String label})> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((option) {
        final selected = option.value == value;
        return Material(
          color: selected ? c.primarySoft : c.surfaceAlt,
          shape: StadiumBorder(
            side: BorderSide(
              color: selected ? c.primary.withValues(alpha: 0.5) : c.border,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => onChanged(option.value),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Text(
                option.label,
                style: context.texts.bodySmall?.copyWith(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected
                      ? (context.isDark
                            ? const Color(0xFF3B1B17)
                            : const Color(0xFF8A231C))
                      : c.textSecondary,
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class OptionRadioTile extends StatelessWidget {
  const OptionRadioTile({
    super.key,
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.badge,
    this.icon,
  });

  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;
  final String? badge;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected
            ? c.primarySoft.withValues(alpha: context.isDark ? 0.2 : 0.55)
            : c.surfaceAlt,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? c.primary.withValues(alpha: 0.6) : c.border,
                width: selected ? 1.4 : 1,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  selected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                  size: 21,
                  color: selected ? c.primary : c.textTertiary,
                ),
                const SizedBox(width: 11),
                if (icon != null) ...[
                  Icon(icon, size: 19, color: c.textSecondary),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              title,
                              style: context.texts.titleSmall?.copyWith(
                                fontSize: 13.5,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                              ),
                            ),
                          ),
                          if (badge != null) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: c.primary,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                badge!,
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 3),
                        Text(
                          subtitle!,
                          style: context.texts.bodySmall?.copyWith(
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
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

class OptionSwitchTile extends StatelessWidget {
  const OptionSwitchTile({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.icon,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.fromLTRB(13, 9, 7, 9),
        decoration: BoxDecoration(
          color: c.surfaceAlt,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: c.border),
        ),
        child: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 20, color: c.textSecondary),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: context.texts.titleSmall?.copyWith(fontSize: 13),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
                    ),
                  ],
                ],
              ),
            ),
            Switch(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}

class ToolInfoBox extends StatelessWidget {
  const ToolInfoBox({
    super.key,
    required this.message,
    this.icon = Icons.info_outline_rounded,
    this.accent,
  });

  final String message;
  final IconData icon;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = accent ?? c.primary;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: color.withValues(alpha: context.isDark ? 0.12 : 0.07),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 19),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: context.texts.bodySmall?.copyWith(
                fontSize: 12.5,
                height: 1.5,
                color: c.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ColorSwatchPicker extends StatelessWidget {
  const ColorSwatchPicker({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final String value;
  final ValueChanged<String> onChanged;

  static const swatches = [
    '#1B1D22',
    '#6B7280',
    '#FFFFFF',
    '#E5484D',
    '#FF7A59',
    '#F5C84B',
    '#2FA36B',
    '#3B82F6',
    '#8B5CF6',
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: swatches.map((hex) {
        final color = parseHexColor(hex);
        final selected = value.toUpperCase() == hex.toUpperCase();
        return GestureDetector(
          onTap: () => onChanged(hex),
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                color: selected
                    ? c.primary
                    : (hex == '#FFFFFF'
                          ? c.border
                          : Colors.black.withValues(alpha: 0.15)),
                width: selected ? 2.6 : 1.2,
              ),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: c.primary.withValues(alpha: 0.3),
                        blurRadius: 6,
                      ),
                    ]
                  : null,
            ),
            child: selected
                ? Icon(
                    Icons.check_rounded,
                    size: 17,
                    color: parseHexColor(hex).computeLuminance() > 0.55
                        ? Colors.black
                        : Colors.white,
                  )
                : null,
          ),
        );
      }).toList(),
    );
  }
}

/// Compact placeholder for output file rows in success screen.
class OutputSummary {
  const OutputSummary(this.name, this.sizeLabel);
  final String name;
  final String sizeLabel;
}
