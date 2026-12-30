import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/constants/tool_catalog.dart';
import '../../../app/theme/app_theme.dart';
import '../../../shared/widgets/branding.dart';
import '../../../shared/widgets/cards.dart';

class ToolsScreen extends StatefulWidget {
  const ToolsScreen({super.key});

  @override
  State<ToolsScreen> createState() => _ToolsScreenState();
}

class _ToolsScreenState extends State<ToolsScreen> {
  bool _grid = true;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 14, 10),
                child: Row(
                  children: [
                    const PdflyLogo(),
                    const Spacer(),
                    CircleIconButton(
                      icon: Icons.search_rounded,
                      tooltip: 'Search files',
                      onTap: () => context.push('/search'),
                    ),
                    const SizedBox(width: 8),
                    CircleIconButton(
                      icon: _grid
                          ? Icons.view_list_rounded
                          : Icons.grid_view_rounded,
                      tooltip: _grid ? 'List view' : 'Grid view',
                      onTap: () => setState(() => _grid = !_grid),
                    ),
                  ],
                ),
              ),
            ),
            if (_grid)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 0.96,
                  ),
                  delegate: SliverChildBuilderDelegate((context, index) {
                    final tool = kPdfTools[index];
                    return _ToolTile(tool: tool);
                  }, childCount: kPdfTools.length),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
                sliver: SliverList.separated(
                  itemCount: kPdfTools.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) =>
                      _ToolRow(tool: kPdfTools[index]),
                ),
              ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
                child: Row(
                  children: [
                    Icon(
                      Icons.auto_awesome_rounded,
                      size: 17,
                      color: c.primary,
                    ),
                    const SizedBox(width: 7),
                    Text(
                      'Image tools',
                      style: context.texts.titleMedium?.copyWith(fontSize: 16),
                    ),
                  ],
                ),
              ),
            ),
            if (_grid)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 28),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 0.96,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => _ToolTile(tool: kImageTools[index]),
                    childCount: kImageTools.length,
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
                sliver: SliverList.separated(
                  itemCount: kImageTools.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) =>
                      _ToolRow(tool: kImageTools[index]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ToolTile extends StatelessWidget {
  const _ToolTile({required this.tool});

  final ToolDefinition tool;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: context.isDark ? const Color(0xFF202229) : c.surface,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/tool/${tool.id}'),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: context.isDark ? const Color(0xFF2A2D36) : c.border,
            ),
          ),
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 12, 6, 12),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ToolGlyph(tool: tool, size: 52),
                    const SizedBox(height: 10),
                    Text(
                      tool.title,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.texts.titleSmall?.copyWith(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
              if (tool.isNew)
                Positioned(
                  top: 8,
                  left: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFC84A),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'New!',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF2B2100),
                      ),
                    ),
                  ),
                ),
              if (tool.isPro)
                const Positioned(
                  top: 8,
                  right: 8,
                  child: ProBadge(compact: true),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToolRow extends StatelessWidget {
  const _ToolRow({required this.tool});

  final ToolDefinition tool;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      onTap: () => context.push('/tool/${tool.id}'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          ToolGlyph(tool: tool, size: 42),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(tool.title, style: context.texts.titleMedium),
                    ),
                    if (tool.isPro) ...[
                      const SizedBox(width: 6),
                      const ProBadge(compact: true),
                    ],
                    if (tool.isNew) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFC84A),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'New!',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF2B2100),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  tool.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.texts.bodySmall,
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: c.textTertiary),
        ],
      ),
    );
  }
}
