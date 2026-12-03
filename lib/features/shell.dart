import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/store_scope.dart';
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

/// Main navigation: a floating dock with an Add button on phones, a
/// navigation rail with Add actions on wide screens.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.location, required this.child});
  final String location;
  final Widget child;

  int get _index => _tabs.indexWhere((t) => location.startsWith(t.path)).clamp(0, _tabs.length - 1);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (context.isWide) {
      final extended = MediaQuery.sizeOf(context).width >= 1200;
      return Scaffold(
        body: Row(
          children: [
            SafeArea(
              right: false,
              child: NavigationRail(
                extended: extended,
                minExtendedWidth: 240,
                selectedIndex: _index,
                onDestinationSelected: (i) => context.go(_tabs[i].path),
                labelType: extended ? NavigationRailLabelType.none : NavigationRailLabelType.all,
                leading: Padding(
                  padding: const EdgeInsets.fromLTRB(Space.s, Space.l, Space.s, Space.xl),
                  child: Column(
                    crossAxisAlignment: extended ? CrossAxisAlignment.start : CrossAxisAlignment.center,
                    children: [
                      Text('Obol', style: Styles.title.copyWith(fontSize: extended ? 28 : 20)),
                      if (extended) Text('DAILY CLARITY', style: Styles.eyebrow.copyWith(color: c.muted)),
                      const SizedBox(height: Space.xl),
                      if (extended) ...[
                        FilledButton.icon(
                          onPressed: () => context.push('/entry'),
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('Add expense'),
                        ),
                        const SizedBox(height: Space.s),
                        OutlinedButton.icon(
                          onPressed: () => context.push('/entry?kind=income'),
                          icon: const Icon(Icons.south_west_rounded),
                          label: const Text('Record income'),
                        ),
                      ] else
                        FloatingActionButton(
                          elevation: 0,
                          tooltip: 'Add expense',
                          backgroundColor: c.dock,
                          foregroundColor: c.onDock,
                          onPressed: () => context.push('/entry'),
                          child: const Icon(Icons.add_rounded),
                        ),
                    ],
                  ),
                ),
                trailing: Expanded(
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: Space.l),
                      child: IconButton(
                        tooltip: 'Settings',
                        icon: const Icon(Icons.settings_outlined),
                        onPressed: () => context.push('/settings'),
                      ),
                    ),
                  ),
                ),
                destinations: [
                  for (final t in _tabs)
                    NavigationRailDestination(
                      icon: Icon(t.icon),
                      selectedIcon: Icon(t.selectedIcon),
                      label: Text(t.label),
                    ),
                ],
              ),
            ),
            VerticalDivider(width: 1, color: c.separator),
            Expanded(child: child),
          ],
        ),
      );
    }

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
