import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:obol/app.dart';
import 'package:obol/data/app_store.dart';
import 'package:obol/data/prefs.dart';
import 'package:obol/data/storage.dart';
import 'package:obol/domain/cycle.dart';
import 'package:obol/domain/models.dart';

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

  testWidgets('wide screens use a navigation rail', (tester) async {
    await pumpApp(tester, newStore(), size: const Size(1280, 800));
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.text('Record income'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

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
