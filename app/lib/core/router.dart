import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/profile/profile_screen.dart';
import 'app_tab.dart';
import 'coming_soon_screen.dart';
import 'home_shell.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: AppTab.home.path,
    routes: [
      // Each tab keeps its own navigation stack, like Instagram and WhatsApp.
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => HomeShell(shell: shell),
        branches: [
          for (final tab in AppTab.values)
            StatefulShellBranch(
              routes: [GoRoute(path: tab.path, builder: (context, state) => _screenFor(tab))],
            ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

Widget _screenFor(AppTab tab) => switch (tab) {
      AppTab.profile => const ProfileScreen(),
      _ => ComingSoonScreen(tab: tab),
    };
