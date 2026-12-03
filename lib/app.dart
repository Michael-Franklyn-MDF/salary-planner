import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'data/app_store.dart';
import 'data/prefs.dart';
import 'features/activity/activity_screen.dart';
import 'features/calendar/calendar_screen.dart';
import 'features/entry/entry_screen.dart';
import 'features/home/home_screen.dart';
import 'features/onboarding/setup_flow.dart';
import 'features/onboarding/welcome_screen.dart';
import 'features/payday/payday_screen.dart';
import 'features/plan/plan_screen.dart';
import 'features/settings/categories_screen.dart';
import 'features/settings/cycle_screen.dart';
import 'features/settings/data_screen.dart';
import 'features/settings/help_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/shell.dart';
import 'ui/store_scope.dart';
import 'ui/theme/app_theme.dart';

const _tabs = {'/home', '/calendar', '/plan'};

GoRouter buildRouter(AppStore store, {String? initialLocation, List<NavigatorObserver>? observers}) =>
    GoRouter(
      observers: observers,
      initialLocation: initialLocation ?? (store.hasCycle ? '/home' : '/welcome'),
      refreshListenable: store.cycleStatus,
      redirect: (context, state) {
        final path = state.uri.path;
        if (!store.hasCycle && (_tabs.contains(path) || path == '/payday')) return '/welcome';
        if (store.hasCycle && path == '/welcome') return '/home';
        return null;
      },
      routes: [
        GoRoute(path: '/', redirect: (_, _) => store.hasCycle ? '/home' : '/welcome'),
        GoRoute(path: '/welcome', builder: (_, _) => const WelcomeScreen()),
        GoRoute(path: '/setup', builder: (_, _) => const SetupFlow()),
        ShellRoute(
          builder: (context, state, child) => AppShell(location: state.uri.path, child: child),
          routes: [
            GoRoute(
              path: '/home',
              pageBuilder: (_, _) => const NoTransitionPage(child: HomeScreen()),
            ),
            GoRoute(
              path: '/calendar',
              pageBuilder: (_, _) => const NoTransitionPage(child: CalendarScreen()),
            ),
            GoRoute(
              path: '/plan',
              pageBuilder: (_, _) => const NoTransitionPage(child: PlanScreen()),
            ),
          ],
        ),
        GoRoute(
          path: '/entry',
          pageBuilder: (context, state) => MaterialPage(
            fullscreenDialog: true,
            child: EntryScreen(
              income: state.uri.queryParameters['kind'] == 'income',
              editId: state.uri.queryParameters['id'],
            ),
          ),
        ),
        GoRoute(path: '/activity', builder: (_, _) => const ActivityScreen()),
        GoRoute(path: '/payday', builder: (_, _) => const PaydayScreen()),
        GoRoute(
          path: '/settings',
          builder: (_, _) => const SettingsScreen(),
          routes: [
            GoRoute(path: 'cycle', builder: (_, _) => const CycleScreen()),
            GoRoute(path: 'categories', builder: (_, _) => const CategoriesScreen()),
            GoRoute(path: 'data', builder: (_, _) => const DataScreen()),
            GoRoute(path: 'help', builder: (_, _) => const HelpScreen()),
            GoRoute(
              path: 'legal/:doc',
              builder: (_, state) => LegalScreen(privacy: state.pathParameters['doc'] == 'privacy'),
            ),
          ],
        ),
      ],
      errorBuilder: (context, state) => const NotFoundScreen(),
    );

class ObolApp extends StatefulWidget {
  const ObolApp({super.key, required this.store, this.initialLocation});
  final AppStore store;
  final String? initialLocation;

  @override
  State<ObolApp> createState() => _ObolAppState();
}

class _ObolAppState extends State<ObolApp> {
  final _modals = ModalRouteTracker();
  late final GoRouter _router = buildRouter(
    widget.store,
    initialLocation: widget.initialLocation,
    observers: [_modals],
  );

  @override
  void dispose() {
    _router.dispose();
    _modals.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StoreScope(
    store: widget.store,
    child: ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) => MaterialApp.router(
        title: 'Obol',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: switch (widget.store.theme) {
          ThemePreference.system => ThemeMode.system,
          ThemePreference.light => ThemeMode.light,
          ThemePreference.dark => ThemeMode.dark,
        },
        routerConfig: _router,
        builder: (context, child) => SaveErrorBanner(
          child: DesktopFrame(router: _router, modals: _modals, child: child!),
        ),
      ),
    ),
  );
}
