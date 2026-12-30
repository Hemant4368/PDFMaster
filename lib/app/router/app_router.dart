import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/files/presentation/bin_screen.dart';
import '../../features/files/presentation/file_browser_screen.dart';
import '../../features/files/presentation/files_screen.dart';
import '../../features/files/presentation/search_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/premium/presentation/premium_screen.dart';
import '../../features/scanner/presentation/scanner_screen.dart';
import '../../features/settings/presentation/legal_screen.dart';
import '../../features/settings/presentation/ocr_language_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/tools/presentation/tool_flow_screen.dart';
import '../../features/tools/presentation/tools_screen.dart';
import '../../features/viewer/presentation/pdf_viewer_screen.dart';
import '../app_shell.dart';

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/home',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/files',
                builder: (context, state) => const FilesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/tools',
                builder: (context, state) => const ToolsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/scanner',
                builder: (context, state) => const ScannerScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                builder: (context, state) => const SettingsScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/search',
        builder: (context, state) =>
            SearchScreen(initialQuery: state.uri.queryParameters['q'] ?? ''),
      ),
      GoRoute(
        path: '/premium',
        builder: (context, state) => const PremiumScreen(),
      ),
      GoRoute(
        path: '/tool/:id',
        builder: (context, state) =>
            ToolFlowScreen(toolId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/files/browser',
        builder: (context, state) => FileBrowserScreen(
          locationKey: state.uri.queryParameters['location'] ?? 'all',
        ),
      ),
      GoRoute(
        path: '/files/bin',
        builder: (context, state) => const BinScreen(),
      ),
      GoRoute(
        path: '/viewer',
        builder: (context, state) => PdfViewerScreen(
          path: state.uri.queryParameters['path'] ?? '',
          name: state.uri.queryParameters['name'],
        ),
      ),
      GoRoute(
        path: '/settings/ocr',
        builder: (context, state) => const OcrLanguageScreen(),
      ),
      GoRoute(
        path: '/settings/legal',
        builder: (context, state) =>
            LegalScreen(kind: state.uri.queryParameters['kind'] ?? 'terms'),
      ),
    ],
  );
});
