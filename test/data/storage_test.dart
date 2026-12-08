import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:obol/data/app_store.dart';
import 'package:obol/data/backup.dart';
import 'package:obol/data/prefs.dart';
import 'package:obol/data/storage.dart';
import 'package:obol/domain/cycle.dart';
import 'package:obol/domain/models.dart';

void main() {
  group('loadState', () {
    test('empty storage gives the empty state and writes nothing', () async {
      final store = MemoryStore();
      final result = await loadState(store);
      expect(result, isA<Loaded>());
      expect((result as Loaded).state.hasAnyData, isFalse);
      expect(store.values, isEmpty);
    });

    test('v1 data migrates and the raw backup is written first', () async {
      final raw = jsonEncode({
        'income': 100000,
        'exp': [
          {'name': 'Rent', 'amount': 30000, 'due': '5th'},
        ],
      });
      final store = MemoryStore({storageKey: raw});
      final result = await loadState(store) as Loaded;
      expect(result.state.recurring.single.dayOfMonth, const DayOfMonth.day(5));
      expect(store.values[preMigrationBackupKey], raw);
      expect(store.values[storageKey], raw, reason: 'loading never rewrites the data');
    });

    test('a failed safety-copy write does not stop valid data from loading', () async {
      final store = MemoryStore({storageKey: '{"income":1}'})..failWrites = true;
      final result = await loadState(store);
      expect(result, isA<Loaded>());
      expect(store.values[storageKey], '{"income":1}');
    });

    test('an existing backup key is never overwritten', () async {
      final store = MemoryStore({storageKey: '{"income":1}', preMigrationBackupKey: 'original'});
      await loadState(store);
      expect(store.values[preMigrationBackupKey], 'original');
    });

    test('corrupt or unsupported data fails and leaves storage untouched', () async {
      for (final raw in ['{not json', '[1,2]', '{"schemaVersion":99}', '{"obol":{"start":"x"}}']) {
        final store = MemoryStore({storageKey: raw, preMigrationBackupKey: 'b'});
        final result = await loadState(store);
        expect(result, isA<LoadFailed>(), reason: raw);
        expect((result as LoadFailed).raw, raw);
        expect(store.values, {storageKey: raw, preMigrationBackupKey: 'b'});
      }
    });
  });

  group('AppStore', () {
    test('saves every change and reloads it', () async {
      final store = MemoryStore();
      final app = AppStore(store: store, clock: () => '2026-12-03');
      app.saveSpend(amount: 250, category: 'cat-food', date: '2026-12-03', note: ' Lunch ');
      await app.settled;
      final reloaded = await loadState(store) as Loaded;
      expect(reloaded.state.dailySpend.single.note, 'Lunch');
      expect(reloaded.state.dailySpend.single.amount, 250);
    });

    test('a failed save is reported and retry recovers', () async {
      final store = MemoryStore()..failWrites = true;
      final app = AppStore(store: store, clock: () => '2026-12-03');
      app.saveSpend(amount: 1, category: 'cat-food', date: '2026-12-03');
      await app.settled;
      expect(app.saveError, isNotNull);
      store.failWrites = false;
      await app.retrySave();
      expect(app.saveError, isNull);
      expect(store.values[storageKey], contains('"amount":1'));
    });

    test('undo restores a deleted entry', () async {
      final app = AppStore(store: MemoryStore(), clock: () => '2026-12-03');
      app.saveSpend(id: 'a', amount: 5, category: 'cat-food', date: '2026-12-03');
      final before = app.deleteSpend('a');
      expect(app.state.dailySpend, isEmpty);
      app.restore(before);
      expect(app.state.dailySpend.single.id, 'a');
    });

    test('deleting a category moves its entries to Other; Other cannot be deleted', () {
      final app = AppStore(store: MemoryStore(), clock: () => '2026-12-03');
      app.saveSpend(id: 'a', amount: 5, category: 'cat-food', date: '2026-12-03');
      app.deleteCategory('cat-food');
      expect(app.state.dailySpend.single.category, otherCategoryId);
      expect(app.state.categories.any((c) => c.id == 'cat-food'), isFalse);
      final before = app.state;
      app.deleteCategory(otherCategoryId);
      expect(app.state, same(before));
    });

    test('marking a bill paid inside the cycle releases its reservation once', () {
      final app = AppStore(store: MemoryStore(), clock: () => '2026-11-10');
      app.savePlanItem(
        const RecurringExpense(id: 'rent', name: 'Rent', amount: 45000, dayOfMonth: DayOfMonth.day(20)),
      );
      app.saveCycle(
        const CycleSetup(
          nextPayday: '2026-11-28',
          frequency: Frequency.monthly,
          expectedIncome: 60000,
          balance: 87300,
          reserveBills: true,
        ),
      );
      final bill = app.allowanceToday.bills.single;
      app.markPaid(bill);
      app.markPaid(bill);
      expect(app.allowanceToday.reserved, 0);
      expect(app.allowanceToday.balance, 42300);
      app.unmarkPaid(bill);
      expect(app.allowanceToday.reserved, 45000);
      expect(app.allowanceToday.balance, 87300);
    });

    test('bills outside the cycle are only marked, not deducted', () {
      final app = AppStore(store: MemoryStore(), clock: () => '2026-11-10');
      const bill = Bill(
        key: 'recurring:rent:2026-10-20',
        id: 'rent',
        kind: DueKind.recurring,
        name: 'Rent',
        amount: 45000,
        date: '2026-10-20',
      );
      app.markPaid(bill);
      expect(app.isPaidBill(bill), isTrue);
      expect(app.state.cycle, isNull);
    });
  });

  group('backup', () {
    test('round trips and accepts old formats', () {
      final app = AppStore(store: MemoryStore(), clock: () => '2026-12-03');
      app.saveSpend(amount: 12.5, category: 'cat-food', date: '2026-12-03');
      final restored = importBackup(exportBackup(app.state));
      expect(restored.toJson(), app.state.toJson());
      expect(
        importBackup('{"exp":[{"name":"Rent","amount":1,"due":"last day"}]}').recurring.single.dayOfMonth,
        const DayOfMonth.last(),
      );
    });

    test('rejects invalid files with a readable message', () {
      expect(() => importBackup('nope'), throwsA(isA<InvalidBackupException>()));
      expect(() => importBackup('[]'), throwsA(isA<InvalidBackupException>()));
      expect(
        () => importBackup('{"schemaVersion":5}'),
        throwsA(isA<InvalidBackupException>().having((e) => e.message, 'message', contains('Unsupported'))),
      );
    });
  });

  test('theme preference is stored apart from the data', () async {
    final store = MemoryStore();
    expect(loadThemePreference(store), ThemePreference.system);
    await saveThemePreference(store, ThemePreference.dark);
    expect(loadThemePreference(store), ThemePreference.dark);
    expect(store.values.keys, [prefsKey]);
    store.values[prefsKey] = 'garbage';
    expect(loadThemePreference(store), ThemePreference.system);
  });
}
