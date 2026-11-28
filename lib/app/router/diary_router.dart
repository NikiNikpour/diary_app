import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/backup/presentation/backup_screen.dart';
import '../../features/categories/presentation/categories_screen.dart';
import '../../features/memories/presentation/memory_details.dart';
import '../../features/memories/presentation/memory_editor.dart';
import '../../features/memories/presentation/memory_list_screen.dart';
import '../../features/onboarding/presentation/welcome_screen.dart';
import '../../features/security/data/pin_service.dart';
import '../../features/security/presentation/pin_widgets.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../shared/widgets/app_background.dart';
import '../../shared/widgets/diary_widgets.dart';

class DiaryGate extends ChangeNotifier {
  DiaryGate({
    required this.onboarded,
    required this.enabled,
    required this.initializationError,
  }) : startupLocked = enabled || initializationError;

  bool onboarded;
  bool enabled;
  bool startupLocked;
  bool sessionLocked = false;
  bool obscured = false;
  final bool initializationError;

  void finishWelcome() {
    onboarded = true;
    notifyListeners();
  }

  void setEnabled(bool value) {
    enabled = value;
    if (!value) sessionLocked = false;
    notifyListeners();
  }

  void unlock() {
    if (obscured) return;
    startupLocked = false;
    sessionLocked = false;
    notifyListeners();
  }

  void lifecycle(AppLifecycleState state) {
    final nextObscured = state != AppLifecycleState.resumed;
    final nextLocked = sessionLocked || (!startupLocked && enabled &&
        (state == AppLifecycleState.paused || state == AppLifecycleState.hidden));
    if (obscured == nextObscured && sessionLocked == nextLocked) return;
    obscured = nextObscured;
    sessionLocked = nextLocked;
    notifyListeners();
  }
}

int _id(GoRouterState state, String name) => int.parse(state.pathParameters[name]!);

GoRouterWidgetBuilder _withBackground(GoRouterWidgetBuilder builder) =>
    (context, state) => AppBackground(child: builder(context, state));

GoRouter createRouter(DiaryGate gate, PinService pin) => GoRouter(
  initialLocation: '/memories',
  refreshListenable: gate,
  redirect: (_, state) {
    final location = state.matchedLocation;
    if (gate.startupLocked) return location == '/lock' ? null : '/lock';
    if (!gate.onboarded) return location == '/welcome' ? null : '/welcome';
    if (location == '/lock' || location == '/welcome' || location == '/') return '/memories';
    return null;
  },
  errorBuilder: _withBackground((_, state) => const Scaffold(body: ErrorState())),
  routes: [
    GoRoute(path: '/welcome', builder: (_, state) => WelcomeScreen(onComplete: gate.finishWelcome)),
    GoRoute(path: '/lock', builder: (_, state) => LockScreen(
      service: pin, onUnlock: gate.unlock, initializationError: gate.initializationError,
    )),
    StatefulShellRoute.indexedStack(
      builder: (_, state, shell) => AppBackground(child: _DiaryShell(shell)),
      branches: [
        StatefulShellBranch(routes: [
          GoRoute(path: '/memories', builder: (_, state) => const MemoryListScreen()),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/categories', builder: (_, state) => const CategoriesScreen()),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/settings', builder: (_, state) => AnimatedBuilder(
            animation: gate,
            builder: (_, child) => SettingsScreen(enabled: gate.enabled, onLockChanged: gate.setEnabled),
          )),
        ]),
      ],
    ),
    GoRoute(path: '/new', builder: _withBackground((_, state) => MemoryEditor(
      category: int.tryParse(state.uri.queryParameters['category'] ?? ''),
    ))),
    GoRoute(path: '/memory/:id', builder: _withBackground((_, state) => MemoryDetails(_id(state, 'id'))), routes: [
      GoRoute(path: 'edit', builder: _withBackground((_, state) => MemoryEditor(id: _id(state, 'id')))),
      GoRoute(path: 'photos/:index', builder: (_, state) => PhotoViewer(_id(state, 'id'), _id(state, 'index'))),
    ]),
    GoRoute(path: '/category/:id', builder: _withBackground((_, state) => MemoryListScreen(category: _id(state, 'id')))),
    GoRoute(path: '/backup', builder: _withBackground((_, state) => const BackupScreen(restore: false))),
    GoRoute(path: '/restore', builder: _withBackground((_, state) => const BackupScreen(restore: true))),
  ],
);

class _DiaryShell extends StatelessWidget {
  const _DiaryShell(this.shell);
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: shell,
    bottomNavigationBar: NavigationBar(
      selectedIndex: shell.currentIndex,
      onDestinationSelected: (index) => shell.goBranch(index),
      destinations: const [
        NavigationDestination(icon: Icon(Icons.auto_stories_outlined), label: 'خاطره‌ها'),
        NavigationDestination(icon: Icon(Icons.folder_outlined), label: 'دسته‌بندی‌ها'),
        NavigationDestination(icon: Icon(Icons.settings_outlined), label: 'تنظیمات'),
      ],
    ),
  );
}
