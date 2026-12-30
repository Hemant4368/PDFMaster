import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/state/providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../shared/widgets/file_widgets.dart';
import 'file_actions.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key, this.initialQuery = ''});

  final String initialQuery;

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialQuery);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final library = ref.watch(libraryProvider);
    final query = _controller.text.trim().toLowerCase();
    final results = query.isEmpty
        ? const []
        : library.all
              .where((f) => f.name.toLowerCase().contains(query))
              .toList();

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 8, 16, 8),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back_rounded),
                    tooltip: 'Back',
                  ),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      autofocus: true,
                      textInputAction: TextInputAction.search,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Search files',
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        suffixIcon: _controller.text.isEmpty
                            ? null
                            : IconButton(
                                icon: const Icon(Icons.close_rounded, size: 19),
                                onPressed: () {
                                  _controller.clear();
                                  setState(() {});
                                },
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: query.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 40),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 76,
                              height: 76,
                              decoration: BoxDecoration(
                                color: c.surface,
                                shape: BoxShape.circle,
                                border: Border.all(color: c.border),
                              ),
                              child: Icon(
                                Icons.manage_search_rounded,
                                size: 34,
                                color: c.textTertiary,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Search your files',
                              style: context.texts.titleLarge,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Find documents by name across Downloads and Processed files.',
                              textAlign: TextAlign.center,
                              style: context.texts.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    )
                  : results.isEmpty
                  ? Center(
                      child: Text(
                        'No files match "$query"',
                        style: context.texts.bodyMedium?.copyWith(
                          color: c.textSecondary,
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
                      itemCount: results.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final file = results[index];
                        return FileRowCard(
                          file: file,
                          onTap: () => openAppFile(context, ref, file),
                          onMore: () =>
                              showFileActionsSheet(context, ref, file),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
