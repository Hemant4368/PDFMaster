import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'theme/app_theme.dart';

class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  static const _tabs = [
    _TabSpec('Home', Icons.home_rounded),
    _TabSpec('Files', Icons.folder_rounded),
    _TabSpec('Tools', Icons.grid_view_rounded),
    _TabSpec('Scanner', Icons.document_scanner_rounded),
    _TabSpec('Settings', Icons.settings_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: _AppBottomNav(
        currentIndex: navigationShell.currentIndex,
        tabs: _tabs,
        onTap: (index) => navigationShell.goBranch(
          index,
          initialLocation: index == navigationShell.currentIndex,
        ),
      ),
    );
  }
}

class _TabSpec {
  const _TabSpec(this.label, this.icon);
  final String label;
  final IconData icon;
}

class _AppBottomNav extends StatelessWidget {
  const _AppBottomNav({
    required this.currentIndex,
    required this.tabs,
    required this.onTap,
  });

  final int currentIndex;
  final List<_TabSpec> tabs;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bottomInset = MediaQuery.of(context).padding.bottom;
    return Container(
      decoration: BoxDecoration(
        color: c.navBackground,
        border: Border(top: BorderSide(color: c.border, width: 1)),
      ),
      padding: EdgeInsets.only(
        top: 8,
        bottom: bottomInset > 0 ? bottomInset - 2 : 8,
      ),
      child: Row(
        children: List.generate(tabs.length, (i) {
          final selected = i == currentIndex;
          final tab = tabs[i];
          return Expanded(
            child: Semantics(
              button: true,
              selected: selected,
              label: tab.label,
              child: InkResponse(
                onTap: () => onTap(i),
                radius: 30,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOut,
                      width: 52,
                      height: 30,
                      decoration: BoxDecoration(
                        color: selected
                            ? c.navSelectedPill
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        tab.icon,
                        size: 22,
                        color: selected
                            ? (context.isDark
                                  ? const Color(0xFFE04B43)
                                  : c.primary)
                            : c.textTertiary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      tab.label,
                      style: context.texts.labelSmall?.copyWith(
                        fontSize: 10.5,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: selected ? c.textPrimary : c.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

/// Convenience helper for switching tabs from nested screens.
void goHomeTab(BuildContext context) => context.go('/home');
