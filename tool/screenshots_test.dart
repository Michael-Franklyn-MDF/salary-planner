// Renders screenshots with real fonts for visual review.
// Run: FLUTTER_ROOT=<sdk> flutter test tool/screenshots_test.dart --dart-define=OUT=<dir>

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:obol/app.dart';
import 'package:obol/data/app_store.dart';
import 'package:obol/data/prefs.dart';
import 'package:obol/data/storage.dart';
import 'package:obol/domain/cycle.dart';
import 'package:obol/domain/models.dart';

const out = String.fromEnvironment('OUT');

Future<void> loadFont(String family, String path) async {
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.sublistView(File(path).readAsBytesSync())));
  await loader.load();
}

AppStore demo({
  String today = '2026-11-10',
  ThemePreference theme = ThemePreference.light,
  bool cycle = true,
}) {
  final s = AppStore(store: MemoryStore(), clock: () => today, theme: theme);
  s.savePlanItem(
    const RecurringExpense(id: 'rent', name: 'Rent', amount: 45000, dayOfMonth: DayOfMonth.day(20)),
  );
  s.savePlanItem(
    const RecurringExpense(id: 'net', name: 'Home internet', amount: 3500, dayOfMonth: DayOfMonth.day(15)),
  );
  s.savePlanItem(const Debt(id: 'loan', name: 'SACCO loan', amount: 8000, dayOfMonth: DayOfMonth.day(25)));
  s.savePlanItem(
    const OneOffCost(id: 'gift', name: 'Wedding contribution', amount: 5000, date: '2026-11-21'),
  );
  if (cycle) {
    s.saveCycle(
      const CycleSetup(
        nextPayday: '2026-11-28',
        frequency: Frequency.monthly,
        expectedIncome: 95000,
        balance: 87300,
        reserveBills: true,
      ),
    );
    s.setName('Michael');
    s.saveSpend(amount: 350, category: 'cat-food', date: today, note: 'Lunch');
    s.saveSpend(amount: 120, category: 'cat-transport', date: today, note: 'Matatu');
    s.saveSpend(amount: 2400, category: 'cat-shopping', date: '2026-11-09', note: 'Shoes');
  }
  return s;
}

Future<void> shot(
  WidgetTester tester,
  String name,
  AppStore store, {
  Size size = const Size(390, 844),
  String? location,
  Future<void> Function()? act,
}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  await tester.pumpWidget(ObolApp(key: UniqueKey(), store: store, initialLocation: location));
  await tester.pumpAndSettle();
  if (act != null) {
    await act();
    await tester.pumpAndSettle();
  }
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byType(RepaintBoundary).first);
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$out/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() async {
    await loadFont('Inter', 'assets/fonts/Inter-Variable.ttf');
    await loadFont('Lora', 'assets/fonts/Lora-Variable.ttf');
    await loadFont(
      'MaterialIcons',
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
  });
  testWidgets('shots', (tester) async {
    await shot(tester, '01-welcome', AppStore(store: MemoryStore(), clock: () => '2026-11-10'));
    await shot(tester, '02-home', demo());
    await shot(tester, '03-home-dark', demo(theme: ThemePreference.dark));
    await shot(tester, '04-entry', demo(), location: '/entry');
    await shot(tester, '05-calendar', demo(), location: '/calendar');
    await shot(tester, '06-plan', demo(), location: '/plan');
    await shot(tester, '07-settings', demo(), location: '/settings');
    await shot(
      tester,
      '08-payday',
      AppStore(store: MemoryStore(), clock: () => '2026-11-28', initial: demo().state),
    );
    await shot(tester, '09-home-wide', demo(), size: const Size(1280, 800));
    await shot(tester, '10-entry-small', demo(), size: const Size(360, 640), location: '/entry');
    await shot(tester, '11-setup', demo(cycle: false), location: '/setup');
    await shot(tester, '12-calendar-dark', demo(theme: ThemePreference.dark), location: '/calendar');
  });
}
