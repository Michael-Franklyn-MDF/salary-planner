// Replays fixtures generated from the TypeScript implementation
// (src/__parity__/generate.test.ts) and checks the Dart port gives identical
// results.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:obol/domain/amount_expression.dart';
import 'package:obol/domain/calc.dart';
import 'package:obol/domain/calendar.dart';
import 'package:obol/domain/cycle.dart';
import 'package:obol/domain/format.dart';
import 'package:obol/domain/migrate.dart';
import 'package:obol/domain/models.dart';

Map<String, Object?> fixture(String name) =>
    jsonDecode(File('test/fixtures/parity/$name.json').readAsStringSync()) as Map<String, Object?>;

/// Deep equality where 45000 == 45000.0, as in JSON.
Matcher jsonEquals(Object? expected) => _JsonEquals(expected);

class _JsonEquals extends Matcher {
  _JsonEquals(this.expected);
  final Object? expected;

  static String? diff(Object? a, Object? b, String path) {
    if (a is num && b is num) return a == b ? null : '$path: $a != $b';
    if (a is Map && b is Map) {
      final keys = {...a.keys, ...b.keys};
      for (final k in keys) {
        if (!a.containsKey(k) || !b.containsKey(k)) return '$path.$k missing on one side';
        final d = diff(a[k], b[k], '$path.$k');
        if (d != null) return d;
      }
      return null;
    }
    if (a is List && b is List) {
      if (a.length != b.length) return '$path: length ${a.length} != ${b.length}';
      for (var i = 0; i < a.length; i++) {
        final d = diff(a[i], b[i], '$path[$i]');
        if (d != null) return d;
      }
      return null;
    }
    return a == b ? null : '$path: $a != $b';
  }

  @override
  bool matches(Object? item, Map<Object?, Object?> matchState) {
    final d = diff(jsonDecode(jsonEncode(item)), expected, r'$');
    if (d != null) matchState['diff'] = d;
    return d == null;
  }

  @override
  Description describe(Description description) => description.add('JSON equal to fixture');

  @override
  Description describeMismatch(Object? item, Description m, Map<Object?, Object?> state, bool verbose) =>
      m.add('${state['diff']}');
}

void main() {
  test('calc', () {
    for (final entry in (fixture('calc')['states']! as List).cast<Map<String, Object?>>()) {
      final state = migrateState(entry['state']);
      for (final r in (entry['results']! as List).cast<Map<String, Object?>>()) {
        expect(
          calculateSummary(state, r['today']! as String).toJson(),
          jsonEquals(r['summary']),
          reason: '${entry['name']} ${r['today']}',
        );
      }
    }
  });

  test('calendar', () {
    final f = fixture('calendar');
    final state = migrateState(f['state']);
    for (final r in (f['ranges']! as List).cast<Map<String, Object?>>()) {
      final due = dueItemsForRange(
        state,
        r['from']! as String,
        r['to']! as String,
      ).map((x) => {'kind': x.kind.json, 'id': x.item.id, 'date': x.date}).toList();
      expect(due, jsonEquals(r['due']), reason: '${r['from']}..${r['to']}');
    }
  });

  test('migrate', () {
    for (final (i, c) in (fixture('migrate')['cases']! as List).cast<Map<String, Object?>>().indexed) {
      final expected = c['result']! as Map<String, Object?>;
      Object? actual;
      try {
        actual = {'ok': migrateState(c['input']).toJson()};
      } on UnsupportedSchemaException catch (e) {
        actual = {'error': e.message};
      } on CycleException catch (e) {
        actual = {'error': e.message};
      }
      expect(actual, jsonEquals(expected), reason: 'case $i: ${jsonEncode(c['input'])}');
    }
  });

  test('migration is idempotent on its own output', () {
    for (final c in (fixture('migrate')['cases']! as List).cast<Map<String, Object?>>()) {
      final ok = (c['result']! as Map)['ok'];
      if (ok == null) continue;
      final once = migrateState(ok).toJson();
      expect(migrateState(jsonDecode(jsonEncode(once))).toJson(), jsonEquals(once));
    }
  });

  group('cycle', () {
    final f = fixture('cycle');

    test('nextPayday', () {
      for (final r in (f['nextPayday']! as List).cast<Map<String, Object?>>()) {
        expect(
          nextPayday(r['date']! as String, Frequency.fromJson(r['frequency'])!),
          r['next'],
          reason: '$r',
        );
      }
    });

    test('evaluateAmount', () {
      for (final r in (f['evaluateAmount']! as List).cast<Map<String, Object?>>()) {
        expect(
          evaluateAmount(r['expression']! as String),
          r['value'] ?? isNull,
          reason: '${r['expression']}',
        );
      }
    });

    test('scenarios', () {
      for (final scenario in (f['scenarios']! as List).cast<Map<String, Object?>>()) {
        final reserve = scenario['reserveBills']! as bool;
        final balance = (scenario['balance']! as num).toDouble();
        final label = 'reserve=$reserve balance=$balance';
        var s = migrateState(scenario['start']);
        for (final step in (scenario['steps']! as List).cast<Map<String, Object?>>()) {
          final op = step['op'];
          final reason = '$label $op ${step['date'] ?? ''}';
          switch (op) {
            case 'configure':
              s = configureCycle(
                s,
                CycleSetup(
                  nextPayday: '2026-03-28',
                  frequency: Frequency.monthly,
                  expectedIncome: 60000,
                  balance: balance,
                  reserveBills: reserve,
                ),
                '2026-02-27',
              );
              expect(s.toJson(), jsonEquals(step['state']), reason: reason);
            case 'allowance':
              expect(
                allowance(s, step['date']! as String).toJson(),
                jsonEquals(step['result']),
                reason: reason,
              );
            case 'edit-spend':
              s = s.copyWith(
                dailySpend: [
                  ...s.dailySpend,
                  const DailySpend(id: 'new1', amount: 333.33, category: 'cat-food', date: '2026-03-01'),
                ],
              );
              s = s.copyWith(
                dailySpend: [
                  for (final x in s.dailySpend)
                    if (x.id != 's2') x.id == 's3' ? x.copyWith(amount: 1500) : x,
                ],
              );
              expect(s.toJson(), jsonEquals(step['state']), reason: reason);
              expect(allowance(s, '2026-03-01').toJson(), jsonEquals(step['result']), reason: reason);
            case 'pay':
              final bill = allowance(s, '2026-03-01').bills.first;
              expect(bill.toJson(), jsonEquals(step['bill']), reason: reason);
              s = payBill(s, bill, '2026-03-01');
              expect(s.toJson(), jsonEquals(step['state']), reason: reason);
              expect(allowance(s, '2026-03-01').toJson(), jsonEquals(step['result']), reason: reason);
              expect(payBill(s, bill, '2026-03-01'), same(s), reason: 'paying twice is a no-op');
            case 'receive':
              s = s.copyWith(
                cycle: () => s.cycle!.copyWith(
                  received: [
                    ...s.cycle!.received,
                    const ReceivedIncome(id: 'r1', amount: 2500, date: '2026-03-02'),
                  ],
                ),
              );
              expect(s.toJson(), jsonEquals(step['state']), reason: reason);
              expect(allowance(s, '2026-03-02').toJson(), jsonEquals(step['result']), reason: reason);
            case 'rollover':
              final rolled = rollover(s, 61000.5, '2026-04-02');
              expect(rolled.toJson(), jsonEquals(step['state']), reason: reason);
              expect(allowance(rolled, '2026-04-02').toJson(), jsonEquals(step['result']), reason: reason);
            case 'configure-error':
              expect(
                () => configureCycle(
                  s,
                  CycleSetup(
                    nextPayday: '2026-03-01',
                    frequency: Frequency.monthly,
                    expectedIncome: 1,
                    balance: 1,
                    reserveBills: reserve,
                  ),
                  '2026-03-01',
                ),
                throwsA(
                  isA<CycleException>().having(
                    (e) => e.message,
                    'message',
                    ((step['result']! as Map)['error']),
                  ),
                ),
              );
            default:
              fail('unknown op $op');
          }
        }
      }
    });
  });

  test('format', () {
    final f = fixture('format');
    for (final r in (f['money']! as List).cast<Map<String, Object?>>()) {
      expect(formatMoney((r['amount']! as num).toDouble()), r['text'], reason: '${r['amount']}');
    }
    for (final r in (f['dates']! as List).cast<Map<String, Object?>>()) {
      final date = r['date']! as String;
      expect(formatShortDate(date), r['short']);
      expect(formatLongDate(date), r['long']);
      expect(formatMonthYear(date), r['monthYear']);
    }
  });
}
