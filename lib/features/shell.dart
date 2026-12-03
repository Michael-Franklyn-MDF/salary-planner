import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/store_scope.dart';
import '../ui/theme/app_theme.dart';
import '../ui/theme/tokens.dart';
import '../ui/widgets/common.dart';

class _Tab {
  const _Tab(this.path, this.label, this.icon, this.selectedIcon);
  final String path;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

const _tabs = [
  _Tab('/home', 'Home', Icons.home_outlined, Icons.home_rounded),
  _Tab('/calendar', 'Calendar', Icons.calendar_month_outlined, Icons.calendar_month_rounded),
  _Tab('/plan', 'Plan', Icons.receipt_long_outlined, Icons.receipt_long_rounded),
];

/// Height reserved under tab content for the floating dock on phones.
const dockClearance = 112.0;

/// Main navigation on phones: a floating dock with an Add button. On wide
/// screens [DesktopFrame] supplies the navigation instead, around every page.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.location, required this.child});
  final String location;
  final Widget child;

  int get _index => _tabs.indexWhere((t) => location.startsWith(t.path)).clamp(0, _tabs.length - 1);

  @override
  Widget build(BuildContext context) {
    if (context.isWide) return child;

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(child: child),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: _Dock(index: _index)),
          ),
        ],
      ),
    );
  }
}

/// Tracks dialogs and sheets on the app navigator (routes with a barrier
/// colour), so the desktop chrome outside the navigator can block clicks
/// and dim while one is open, as a Mac window does under a sheet.
class ModalRouteTracker extends NavigatorObserver with ChangeNotifier {
  final List<ModalRoute<dynamic>> _open = [];

  /// The topmost open dialog or sheet, if any.
  ModalRoute<dynamic>? get top => _open.isEmpty ? null : _open.last;

  static bool _isModal(Route<dynamic>? r) =>
      r is PopupRoute && r.barrierColor != null && r.barrierColor!.a > 0;

  void _add(Route<dynamic>? r) {
    if (_isModal(r)) {
      _open.add(r! as ModalRoute<dynamic>);
      notifyListeners();
    }
  }

  void _remove(Route<dynamic>? r) {
    if (r != null && _open.remove(r)) notifyListeners();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => _add(route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _remove(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) => _remove(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    _remove(oldRoute);
    _add(newRoute);
  }
}

/// Wide layout in the manner of a Mac app: a tinted source-list sidebar and
/// a slim toolbar around the whole navigator, so every page (Settings, Add
/// expense, Activity) opens inside the window. Phones get [child] unchanged.
class DesktopFrame extends StatelessWidget {
  const DesktopFrame({super.key, required this.router, required this.modals, required this.child});
  final GoRouter router;
  final ModalRouteTracker modals;
  final Widget child;

  static const sidebarWidth = 220.0;
  static const toolbarHeight = 52.0;

  /// Routes shown without the window chrome: first-run screens.
  static bool _bare(String path) => path.isEmpty || path == '/' || path == '/welcome' || path == '/setup';

  static String _title(Uri uri) {
    final path = uri.path;
    for (final t in _tabs) {
      if (path.startsWith(t.path)) return t.label;
    }
    if (path.startsWith('/settings')) return 'Settings';
    if (path.startsWith('/activity')) return 'Activity';
    if (path.startsWith('/payday')) return 'Payday';
    if (path.startsWith('/entry')) {
      if (uri.queryParameters['kind'] == 'income') return 'Record income';
      return uri.queryParameters['id'] != null ? 'Edit expense' : 'Add expense';
    }
    return 'Obol';
  }

  @override
  Widget build(BuildContext context) {
    if (!context.isWide) return child;
    final base = Theme.of(context);
    final themed = Theme(data: buildTheme(base.brightness, desktop: true), child: child);
    return ListenableBuilder(
      // The route information provider reports after each frame, including
      // pops, so rebuilding from it never runs during the router's build.
      listenable: router.routeInformationProvider,
      builder: (context, _) {
        final uri = router.routeInformationProvider.value.uri;
        if (_bare(uri.path)) return themed;
        final c = context.colors;
        return Material(
          color: c.bg,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _BlockedUnderModal(
                modals: modals,
                child: _Sidebar(router: router, path: uri.path, width: sidebarWidth),
              ),
              VerticalDivider(width: 1, color: c.separator),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _BlockedUnderModal(
                      modals: modals,
                      child: _Toolbar(
                        router: router,
                        title: _title(uri),
                        showAdd: !uri.path.startsWith('/entry'),
                        height: toolbarHeight,
                      ),
                    ),
                    Expanded(
                      child: MediaQuery.removePadding(
                        context: context,
                        removeTop: true,
                        removeLeft: true,
                        child: ToolbarTitle(title: _title(uri), child: themed),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// While a dialog or sheet is open, covers [child] with the dialog's own
/// barrier colour; a click there dismisses it like a click on the barrier.
class _BlockedUnderModal extends StatelessWidget {
  const _BlockedUnderModal({required this.modals, required this.child});
  final ModalRouteTracker modals;
  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: modals,
    builder: (context, child) {
      final top = modals.top;
      return Stack(
        children: [
          ExcludeSemantics(excluding: top != null, child: child!),
          if (top != null)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: top.barrierDismissible ? () => top.navigator?.maybePop() : null,
                child: AnimatedBuilder(
                  animation: top.animation ?? kAlwaysCompleteAnimation,
                  builder: (context, _) => ColoredBox(
                    color: top.barrierColor!.withValues(
                      alpha: top.barrierColor!.a * (top.animation?.value ?? 1),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    },
    child: child,
  );
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.router, required this.path, required this.width});
  final GoRouter router;
  final String path;
  final double width;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      key: const ValueKey('sidebar'),
      width: width,
      color: Color.alphaBlend(c.surface2.withValues(alpha: 0.55), c.bg),
      child: SafeArea(
        right: false,
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          label: 'Main navigation',
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Space.m, Space.l, Space.m, Space.m),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.s),
                  child: Row(
                    children: [
                      Text('Obol', style: Styles.headline.copyWith(fontSize: 19, letterSpacing: -0.3)),
                      const SizedBox(width: Space.s),
                      Flexible(
                        child: Text(
                          'Daily clarity',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Styles.small.copyWith(color: c.muted),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: Space.xl),
                Padding(
                  padding: const EdgeInsets.fromLTRB(Space.s, 0, Space.s, Space.xs),
                  child: Text('Overview', style: Styles.label.copyWith(fontSize: 11, color: c.muted)),
                ),
                for (final t in _tabs)
                  _SidebarItem(
                    label: t.label,
                    icon: path.startsWith(t.path) ? t.selectedIcon : t.icon,
                    selected: path.startsWith(t.path),
                    onTap: () => router.go(t.path),
                  ),
                const Spacer(),
                _SidebarItem(
                  label: 'Settings',
                  icon: path.startsWith('/settings') ? Icons.settings_rounded : Icons.settings_outlined,
                  selected: path.startsWith('/settings'),
                  onTap: () => router.go('/settings'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One source-list row: 32px tall, small rounded highlight, hover tint.
class _SidebarItem extends StatelessWidget {
  const _SidebarItem({required this.label, required this.icon, required this.selected, required this.onTap});
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = selected ? c.onAccent : c.text;
    final radius = BorderRadius.circular(8);
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Semantics(
        selected: selected,
        button: true,
        label: label,
        excludeSemantics: true,
        child: Material(
          color: selected ? c.accent : Colors.transparent,
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            hoverColor: c.text.withValues(alpha: 0.06),
            splashFactory: NoSplash.splashFactory,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 34),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.s, vertical: 6),
                child: Row(
                  children: [
                    Icon(icon, size: 18, color: selected ? fg : c.muted),
                    const SizedBox(width: Space.s + 2),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Styles.body.copyWith(fontSize: 14, color: fg, height: 1.3),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({required this.router, required this.title, required this.showAdd, required this.height});
  final GoRouter router;
  final String title;
  final bool showAdd;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const compact = Size(0, 32);
    const pad = EdgeInsets.symmetric(horizontal: Space.m);
    final text = Styles.label;
    return Container(
      key: const ValueKey('toolbar'),
      decoration: BoxDecoration(
        color: c.bg,
        border: Border(bottom: BorderSide(color: c.separator)),
      ),
      child: SafeArea(
        bottom: false,
        left: false,
        child: SizedBox(
          height: height,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.xl),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Styles.headline),
                  ),
                ),
                if (showAdd) ...[
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: compact,
                      padding: pad,
                      textStyle: text,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    onPressed: () => router.push('/entry?kind=income'),
                    icon: const Icon(Icons.south_west_rounded, size: 16),
                    label: const Text('Record income'),
                  ),
                  const SizedBox(width: Space.s),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: compact,
                      padding: pad,
                      textStyle: text,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    onPressed: () => router.push('/entry'),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add expense'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Dock extends StatelessWidget {
  const _Dock({required this.index});
  final int index;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final shadow = [
      BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 24, offset: const Offset(0, 8)),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [c.bg.withValues(alpha: 0), c.bg],
          stops: const [0, 0.5],
        ),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: Space.l),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: Space.content),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(Space.xl, Space.m, Space.xl, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Semantics(
                      container: true,
                      explicitChildNodes: true,
                      label: 'Main navigation',
                      child: Container(
                        padding: const EdgeInsets.all(Space.s),
                        decoration: BoxDecoration(
                          color: c.dock,
                          borderRadius: BorderRadius.circular(36),
                          boxShadow: shadow,
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (final (i, t) in _tabs.indexed) _DockButton(tab: t, selected: i == index),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: Space.m),
                  Semantics(
                    button: true,
                    label: 'Add expense',
                    excludeSemantics: true,
                    child: Material(
                      color: c.dock,
                      shape: const CircleBorder(),
                      elevation: 0,
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => context.push('/entry'),
                        onLongPress: () => context.push('/entry?kind=income'),
                        child: DecoratedBox(
                          decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: shadow),
                          child: SizedBox(
                            width: 64,
                            height: 64,
                            child: Icon(Icons.add_rounded, size: 32, color: c.onDock),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DockButton extends StatelessWidget {
  const _DockButton({required this.tab, required this.selected});
  final _Tab tab;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = selected ? c.onActive : c.onDock;
    return Semantics(
      selected: selected,
      button: true,
      label: tab.label,
      excludeSemantics: true,
      child: Material(
        color: selected ? c.active : Colors.transparent,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () => context.go(tab.path),
          child: AnimatedSize(
            duration: context.reduceMotion ? Duration.zero : motionBase,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: selected ? Space.l : Space.m),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(selected ? tab.selectedIcon : tab.icon, color: fg, size: 22),
                    if (selected) ...[
                      const SizedBox(width: Space.s),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 92),
                        child: Text(
                          tab.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Styles.label.copyWith(color: fg),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown above everything when the last save failed: the data is still in
/// memory, and the user can retry or export it.
class SaveErrorBanner extends StatelessWidget {
  const SaveErrorBanner({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final error = store.saveError;
    return Column(
      children: [
        if (error != null)
          Material(
            color: context.colors.danger,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(Space.l, Space.s, Space.s, Space.s),
                child: Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          'Your latest change is not saved on this device. Free some storage, then retry. '
                          'You can also export a backup from Settings.',
                          style: Styles.small.copyWith(color: context.colors.bg),
                        ),
                      ),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(foregroundColor: context.colors.bg),
                      onPressed: store.retrySave,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Expanded(
          child: MediaQuery.removePadding(context: context, removeTop: error != null, child: child),
        ),
      ],
    );
  }
}

class NotFoundScreen extends StatelessWidget {
  const NotFoundScreen({super.key});

  @override
  Widget build(BuildContext context) => PageFrame(
    title: 'Page not found',
    eyebrow: '404',
    showBack: false,
    actions: [FilledButton(onPressed: () => context.go('/'), child: const Text('Back to overview'))],
    children: [
      Text(
        'This page may have moved. Your saved plan is still here.',
        style: Styles.body.copyWith(color: context.colors.muted),
      ),
    ],
  );
}
