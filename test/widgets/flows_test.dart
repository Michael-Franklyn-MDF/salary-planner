import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:obol/app.dart';
import 'package:obol/data/app_store.dart';
import 'package:obol/data/prefs.dart';
import 'package:obol/data/storage.dart';
import 'package:obol/domain/cycle.dart';
import 'package:obol/domain/models.dart';
import 'package:obol/ui/theme/tokens.dart';

const today = '2026-11-10';

AppStore newStore({bool withCycle = true}) {
  final store = AppStore(store: MemoryStore(), clock: () => today);
  store.savePlanItem(
    const RecurringExpense(id: 'rent', name: 'Rent', amount: 45000, dayOfMonth: DayOfMonth.day(20)),
  );
  if (withCycle) {
    store.saveCycle(
      const CycleSetup(
        nextPayday: '2026-11-28',
        frequency: Frequency.monthly,
        expectedIncome: 60000,
        balance: 87300,
        reserveBills: true,
      ),
    );
  }
  return store;
}

Future<void> pumpApp(
  WidgetTester tester,
  AppStore store, {
  Size size = const Size(390, 844),
  double textScale = 1,
  String? location,
}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(ObolApp(store: store, initialLocation: location));
  await tester.pumpAndSettle();
}

Future<void> tapKeys(WidgetTester tester, String keys) async {
  for (final k in keys.split('')) {
    await tester.tap(find.bySemanticsLabel(k == '.' ? 'Decimal point' : k));
    await tester.pump();
  }
}

void main() {
  testWidgets('a new user sees the welcome screen', (tester) async {
    await pumpApp(tester, AppStore(store: MemoryStore(), clock: () => today));
    expect(find.text('Know what’s safe to spend today'), findsOneWidget);
    expect(find.text('Restore a backup'), findsOneWidget);
  });

  testWidgets('onboarding sets up a cycle and shows the first number', (tester) async {
    final store = AppStore(
      store: MemoryStore(),
      clock: () => today,
      initial: newStore(withCycle: false).state,
    );
    await pumpApp(tester, store);
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();

    // Step 1: payday via the date picker.
    await tester.tap(find.bySemanticsLabel(RegExp('^Next payday')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('28'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '60000');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Step 2: balance.
    await tester.enterText(find.byType(TextField).first, '87300');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Step 3: bills (rent already in the plan).
    expect(find.text('Rent'), findsWidgets);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Step 4: preview, then start.
    expect(find.text('KSh 2,350'), findsWidgets);
    await tester.tap(find.text('Start using Obol'));
    await tester.pumpAndSettle();
    expect(store.state.cycle?.nextPayday, '2026-11-28');
    expect(find.text('Safe to spend today'), findsOneWidget);
  });

  testWidgets('home shows the allowance and adding an expense updates it, with undo', (tester) async {
    final store = newStore();
    await pumpApp(tester, store);
    expect(find.text('KSh 2,350'), findsWidgets);

    await tester.tap(find.bySemanticsLabel('Add expense'));
    await tester.pumpAndSettle();
    await tapKeys(tester, '1200');
    await tester.tap(find.widgetWithText(FilledButton, 'Add expense'));
    await tester.pumpAndSettle();

    expect(store.state.dailySpend.single.amount, 1200);
    expect(find.text('KSh 1,150'), findsWidgets);
    expect(find.textContaining('Expense of KSh 1,200 added'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(store.state.dailySpend, isEmpty);
  });

  testWidgets('keypad sums: 500 + 2 × 350', (tester) async {
    final store = newStore();
    await pumpApp(tester, store, location: '/entry');
    await tapKeys(tester, '500');
    await tester.tap(find.bySemanticsLabel('Plus'));
    await tapKeys(tester, '2');
    await tester.tap(find.bySemanticsLabel('Times'));
    await tapKeys(tester, '350');
    await tester.pump();
    expect(find.text('KSh 1,200'), findsOneWidget);
  });

  testWidgets('an unsaved expense draft survives leaving the screen', (tester) async {
    final store = newStore();
    await pumpApp(tester, store);
    await tester.tap(find.bySemanticsLabel('Add expense'));
    await tester.pumpAndSettle();
    await tapKeys(tester, '75');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Add expense'));
    await tester.pumpAndSettle();
    expect(find.text('KSh 75'), findsOneWidget);
    expect(find.text('Clear draft'), findsOneWidget);
  });

  testWidgets('the expense screen fits a 360×640 phone', (tester) async {
    await pumpApp(tester, newStore(), size: const Size(360, 640), location: '/entry');
    final button = tester.getRect(find.widgetWithText(FilledButton, 'Add expense'));
    expect(button.bottom, lessThanOrEqualTo(640));
    expect(tester.getRect(find.bySemanticsLabel('0')).top, greaterThan(0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('marking a bill paid releases its reservation', (tester) async {
    final store = newStore();
    await pumpApp(tester, store);
    await tester.tap(find.text('Rent'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark as paid'));
    await tester.pumpAndSettle();
    expect(store.allowanceToday.reserved, 0);
    expect(store.allowanceToday.balance, 42300);
    expect(find.textContaining('Rent paid'), findsOneWidget);
  });

  testWidgets('calendar shows due bills on their day', (tester) async {
    final store = newStore();
    await pumpApp(tester, store, location: '/calendar');
    expect(find.text('November 2026'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel(RegExp(r'^Friday 20 November')));
    await tester.pumpAndSettle();
    expect(find.text('Rent'), findsOneWidget);
  });

  testWidgets('plan: add a debt', (tester) async {
    final store = newStore();
    await pumpApp(tester, store, location: '/plan');
    await tester.tap(find.textContaining('Debts'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add debt repayment'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Car loan');
    await tester.enterText(fields.at(1), '8000');
    await tester.tap(find.text('Add to plan'));
    await tester.pumpAndSettle();
    expect(store.state.debts.single.name, 'Car loan');
    expect(store.state.debts.single.amount, 8000);
  });

  testWidgets('plan item validation explains what is missing', (tester) async {
    await pumpApp(tester, newStore(), location: '/plan');
    await tester.tap(find.text('Add recurring expense'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to plan'));
    await tester.pumpAndSettle();
    expect(find.text('Add a name.'), findsOneWidget);
    expect(find.text('Enter an amount greater than zero.'), findsOneWidget);
  });

  testWidgets('settings: choose dark theme', (tester) async {
    final store = newStore();
    await pumpApp(tester, store, location: '/settings');
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(store.theme, ThemePreference.dark);
  });

  testWidgets('payday: confirm income to start the next cycle', (tester) async {
    final store = AppStore(store: MemoryStore(), clock: () => '2026-11-28', initial: newStore().state);
    await pumpApp(tester, store);
    expect(find.text('It’s payday'), findsOneWidget);
    await tester.tap(find.text('Start next cycle'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Start next cycle'));
    await tester.pumpAndSettle();
    expect(store.state.cycle!.nextPayday, '2026-12-28');
    expect(store.allowanceToday.balance, 147300);
  });

  for (final (name, location) in [
    ('home', '/home'),
    ('entry', '/entry'),
    ('calendar', '/calendar'),
    ('plan', '/plan'),
    ('settings', '/settings'),
    ('cycle', '/settings/cycle'),
    ('activity', '/activity'),
  ]) {
    testWidgets('$name has no overflow at 200% text on a small phone', (tester) async {
      await pumpApp(tester, newStore(), size: const Size(360, 640), textScale: 2, location: location);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('wide screens use a sidebar and toolbar', (tester) async {
    await pumpApp(tester, newStore(), size: const Size(1280, 800));
    expect(find.byKey(const ValueKey('sidebar')), findsOneWidget);
    expect(find.byKey(const ValueKey('toolbar')), findsOneWidget);
    expect(find.text('Record income'), findsWidgets);
    expect(find.text('Add expense'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the sidebar navigates between sections', (tester) async {
    await pumpApp(tester, newStore(), size: const Size(1280, 800));
    await tester.tap(
      find.descendant(of: find.byKey(const ValueKey('sidebar')), matching: find.text('Calendar')),
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: find.byKey(const ValueKey('toolbar')), matching: find.text('Calendar')),
      findsOneWidget,
    );
  });

  testWidgets('phones keep the dock and have no sidebar', (tester) async {
    await pumpApp(tester, newStore());
    expect(find.byKey(const ValueKey('sidebar')), findsNothing);
    expect(find.bySemanticsLabel('Main navigation'), findsOneWidget);
  });

  testWidgets('on wide screens settings opens inside the window', (tester) async {
    await pumpApp(tester, newStore(), size: const Size(1280, 800));
    final sidebar = find.byKey(const ValueKey('sidebar'));
    await tester.tap(find.descendant(of: sidebar, matching: find.text('Settings')));
    await tester.pumpAndSettle();
    expect(sidebar, findsOneWidget);
    expect(
      find.descendant(of: find.byKey(const ValueKey('toolbar')), matching: find.text('Settings')),
      findsOneWidget,
    );
    await tester.tap(find.descendant(of: sidebar, matching: find.text('Plan')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: find.byKey(const ValueKey('toolbar')), matching: find.text('Plan')),
      findsOneWidget,
    );
  });

  testWidgets('on wide screens the toolbar opens Add expense inside the window', (tester) async {
    await pumpApp(tester, newStore(), size: const Size(1280, 800));
    await tester.tap(
      find.descendant(of: find.byKey(const ValueKey('toolbar')), matching: find.text('Add expense')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('sidebar')), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: find.byKey(const ValueKey('toolbar')), matching: find.text('Home')),
      findsOneWidget,
    );
  });

  testWidgets('on wide screens sheets open as dialogs', (tester) async {
    await pumpApp(tester, newStore(), size: const Size(1280, 800), location: '/plan');
    await tester.tap(find.textContaining('Add recurring'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);
    expect(tester.takeException(), isNull);

    // The sidebar is blocked under the dialog: a click dismisses the dialog
    // and does not navigate away underneath it.
    await tester.tap(
      find.descendant(of: find.byKey(const ValueKey('sidebar')), matching: find.text('Home')),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(
      find.descendant(of: find.byKey(const ValueKey('toolbar')), matching: find.text('Plan')),
      findsOneWidget,
    );
  });

  testWidgets('on wide screens a page does not repeat the toolbar title', (tester) async {
    await pumpApp(tester, newStore(), size: const Size(1280, 800), location: '/settings');
    // Once in the sidebar and once in the toolbar; no page heading.
    expect(find.text('Settings'), findsNWidgets(2));
    expect(find.text('Make it yours'.toUpperCase()), findsNothing);
  });

  testWidgets('on wide screens Add expense stays compact on a tall window', (tester) async {
    await pumpApp(tester, newStore(), size: const Size(1440, 1200), location: '/entry');
    final cancel = tester.getRect(find.text('Cancel'));
    final save = tester.getRect(find.widgetWithText(FilledButton, 'Add expense'));
    expect(save.bottom - cancel.top, lessThanOrEqualTo(700));
    // Centred in the pane below the toolbar, not pinned to the top.
    expect(cancel.top, greaterThan(150));
  });

  testWidgets('on wide screens the plan switch is compact', (tester) async {
    await pumpApp(tester, newStore(), size: const Size(1280, 800), location: '/plan');
    final rect = tester.getRect(find.byType(SegmentedButton<DueKind>));
    expect(rect.height, lessThanOrEqualTo(36));
    expect(rect.width, lessThan(Space.content));
  });

  for (final location in [
    '/home',
    '/calendar',
    '/plan',
    '/entry',
    '/settings',
    '/settings/cycle',
    '/settings/categories',
    '/settings/data',
    '/settings/help',
    '/activity',
  ]) {
    testWidgets('$location has no overflow at the widest desktop size', (tester) async {
      await pumpApp(tester, newStore(), size: const Size(1440, 900), location: location);
      expect(find.byKey(const ValueKey('sidebar')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final location in ['/home', '/calendar', '/plan', '/entry', '/settings', '/settings/cycle']) {
    testWidgets('$location has no overflow at the narrowest wide width', (tester) async {
      await pumpApp(tester, newStore(), size: const Size(840, 640), location: location);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a failed save shows a banner with retry', (tester) async {
    final memory = MemoryStore();
    final store = AppStore(store: memory, clock: () => today, initial: newStore().state);
    await pumpApp(tester, store);
    memory.failWrites = true;
    store.saveSpend(amount: 1, category: 'cat-food', date: today);
    await tester.runAsync(() => store.settled);
    await tester.pumpAndSettle();
    expect(find.textContaining('not saved on this device'), findsOneWidget);
    memory.failWrites = false;
    await tester.tap(find.text('Retry'));
    await tester.runAsync(() => store.settled);
    await tester.pumpAndSettle();
    expect(find.textContaining('not saved on this device'), findsNothing);
  });
}
