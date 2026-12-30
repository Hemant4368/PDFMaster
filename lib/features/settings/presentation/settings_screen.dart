import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/constants/app_links.dart';
import '../../../app/state/pro_provider.dart';
import '../../../app/state/providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../shared/widgets/branding.dart';
import '../../../shared/widgets/cards.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final settings = ref.watch(settingsProvider);
    final library = ref.watch(libraryProvider);
    final isPro = ref.watch(proProvider).isPro;
    final langNames = settings.ocrLanguages.map(ocrLanguageName).join(', ');
    final themeLabel = switch (settings.themePreference) {
      ThemePreference.system => 'System default',
      ThemePreference.light => 'Light',
      ThemePreference.dark => 'Dark',
    };

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
          children: [
            const Padding(
              padding: EdgeInsets.only(left: 2),
              child: PdflyLogo(),
            ),
            const SizedBox(height: 20),
            PremiumBanner(
              onTap: () => context.push('/premium'),
              compact: true,
              isPro: isPro,
            ),
            const SizedBox(height: 24),
            Text('Preferences', style: context.texts.titleMedium),
            const SizedBox(height: 10),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _SettingsRow(
                    icon: Icons.dark_mode_outlined,
                    title: 'Appearance',
                    value: themeLabel,
                    onTap: () => _pickTheme(context, ref, settings),
                  ),
                  const _RowDivider(),
                  _SettingsRow(
                    icon: Icons.translate_rounded,
                    title: 'OCR languages',
                    value: langNames,
                    onTap: () => context.push('/settings/ocr'),
                  ),
                  const _RowDivider(),
                  _SettingsSwitchRow(
                    icon: Icons.network_cell_rounded,
                    title: 'Ask before using mobile data',
                    subtitle:
                        'Show a reminder when downloading large updates over cellular. Processing is always on-device.',
                    value: settings.askBeforeMobileData,
                    onChanged: (v) => ref
                        .read(settingsProvider.notifier)
                        .setAskBeforeMobileData(v),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Text('Storage', style: context.texts.titleMedium),
            const SizedBox(height: 10),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _SettingsRow(
                    icon: Icons.folder_rounded,
                    title: 'Downloads',
                    value:
                        '${library.downloads.length} file${library.downloads.length == 1 ? '' : 's'}',
                    onTap: () =>
                        context.push('/files/browser?location=downloads'),
                  ),
                  const _RowDivider(),
                  _SettingsRow(
                    icon: Icons.auto_awesome_motion_rounded,
                    title: 'Processed files',
                    value:
                        '${library.processed.length} file${library.processed.length == 1 ? '' : 's'}',
                    onTap: () =>
                        context.push('/files/browser?location=processed'),
                  ),
                  const _RowDivider(),
                  _SettingsRow(
                    icon: Icons.delete_outline_rounded,
                    title: 'Bin',
                    value:
                        '${library.bin.length} item${library.bin.length == 1 ? '' : 's'}',
                    onTap: () => context.push('/files/bin'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Text('About & legal', style: context.texts.titleMedium),
            const SizedBox(height: 10),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _SettingsRow(
                    icon: Icons.description_outlined,
                    title: 'Terms and conditions',
                    onTap: () => AppLinks.open(
                      context,
                      AppLinks.termsOfService,
                      name: 'Terms of Service',
                    ),
                  ),
                  const _RowDivider(),
                  _SettingsRow(
                    icon: Icons.privacy_tip_outlined,
                    title: 'Privacy policy',
                    onTap: () => AppLinks.open(
                      context,
                      AppLinks.privacyPolicy,
                      name: 'Privacy Policy',
                    ),
                  ),
                  const _RowDivider(),
                  _SettingsRow(
                    icon: Icons.support_agent_rounded,
                    title: 'Support center',
                    onTap: () => AppLinks.open(
                      context,
                      AppLinks.supportCenter,
                      name: 'Support Center',
                    ),
                  ),
                  const _RowDivider(),
                  _SettingsRow(
                    icon: Icons.info_outline_rounded,
                    title: 'About PDFly',
                    value: 'Version 1.0.0',
                    onTap: () => showAboutDialog(
                      context: context,
                      applicationName: 'PDFly',
                      applicationVersion: '1.0.0',
                      applicationIcon: const Padding(
                        padding: EdgeInsets.all(8),
                        child: PdflyLogo(fontSize: 18),
                      ),
                      applicationLegalese:
                          'Local-first PDF toolkit. Your files stay on this device.',
                      children: const [
                        SizedBox(height: 12),
                        Text(
                          'Every tool in PDFly runs on your device. No documents are uploaded to a server, and no account is required.',
                        ),
                      ],
                    ),
                  ),
                  const _RowDivider(),
                  _SettingsRow(
                    icon: Icons.workspace_premium_outlined,
                    title: 'Open-source licenses',
                    onTap: () => showLicensePage(
                      context: context,
                      applicationName: 'PDFly',
                      applicationVersion: '1.0.0',
                      applicationLegalese:
                          'PDFly is built with Flutter and open-source packages.',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Center(
              child: Text(
                'PDFly 1.0.0 - 100% on-device processing',
                style: context.texts.bodySmall?.copyWith(color: c.textTertiary),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickTheme(
    BuildContext context,
    WidgetRef ref,
    SettingsState settings,
  ) async {
    final c = context.colors;
    final selected = await showModalBottomSheet<ThemePreference>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text('Appearance', style: sheetContext.texts.titleLarge),
              ),
              const SizedBox(height: 10),
              for (final pref in ThemePreference.values)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  leading: Icon(switch (pref) {
                    ThemePreference.system => Icons.brightness_auto_rounded,
                    ThemePreference.light => Icons.light_mode_rounded,
                    ThemePreference.dark => Icons.dark_mode_rounded,
                  }, color: c.textPrimary),
                  title: Text(switch (pref) {
                    ThemePreference.system => 'System default',
                    ThemePreference.light => 'Light',
                    ThemePreference.dark => 'Dark',
                  }, style: sheetContext.texts.bodyLarge),
                  trailing: settings.themePreference == pref
                      ? Icon(Icons.check_circle_rounded, color: c.primary)
                      : Icon(Icons.circle_outlined, color: c.border),
                  onTap: () => Navigator.pop(sheetContext, pref),
                ),
            ],
          ),
        ),
      ),
    );
    if (selected != null) {
      ref.read(settingsProvider.notifier).setTheme(selected);
    }
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.title,
    this.value,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 22, color: c.textSecondary),
            const SizedBox(width: 13),
            Expanded(
              child: Text(
                title,
                style: context.texts.bodyLarge?.copyWith(fontSize: 14.5),
              ),
            ),
            if (value != null) ...[
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 150),
                child: Text(
                  value!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: context.texts.bodySmall?.copyWith(fontSize: 12.5),
                ),
              ),
            ],
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, size: 20, color: c.textTertiary),
          ],
        ),
      ),
    );
  }
}

class _SettingsSwitchRow extends StatelessWidget {
  const _SettingsSwitchRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 22, color: c.textSecondary),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: context.texts.bodyLarge?.copyWith(fontSize: 14.5),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: context.texts.bodySmall?.copyWith(
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _RowDivider extends StatelessWidget {
  const _RowDivider();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 50),
      child: Divider(height: 1, color: context.colors.border),
    );
  }
}
