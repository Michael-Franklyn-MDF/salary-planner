import 'package:flutter_test/flutter_test.dart';
import 'package:obol/domain/amount_expression.dart';
import 'package:obol/domain/cycle.dart';
import 'package:obol/domain/dates.dart';
import 'package:obol/domain/format.dart';
import 'package:obol/domain/migrate.dart';
import 'package:obol/domain/models.dart';

import 'parity_test.dart' show jsonEquals;

AppState fixture() => configureCycle(
  const AppState(
    recurring: [RecurringExpense(id: 'rent', name: 'Rent', amount: 45000, dayOfMonth: DayOfMonth.day(20))],
  ),
  const CycleSetup(
    nextPayday: '2026-11-28',
    frequency: Frequency.monthly,
    expectedIncome: 60000,
    balance: 87300,
    reserveBills: true,
  ),
  '2026-11-10',
);

AppState withSpend(AppState s, DailySpend x) => s.copyWith(dailySpend: [...s.dailySpend, x]);

void main() {
  test('matcher rejects differences (guards the parity tests)', () {
    expect({'a': 1}, isNot(jsonEquals({'a': 2})));
    expect([1, 2], isNot(jsonEquals([1])));
    expect({'a': 1.0}, jsonEquals({'a': 1}));
  });

  test('reserves bills and divides available money across days to payday', () {
    var s = fixture();
    final a = allowance(s, '2026-11-10');
    expect((a.free, a.days, a.daily, a.safe), (42300, 18, 2350, 2350));
    s = withSpend(s, const DailySpend(id: 'lunch', amount: 1200, category: 'cat-food', date: '2026-11-10'));
    final b = allowance(s, '2026-11-10');
    expect((b.balance, b.daily, b.safe), (86100, 2350, 1150));
    expect(allowance(s, '2026-11-11').daily, 2417.65);
  });

  test('paying a reserved bill reduces balance and reservation once', () {
    final s = fixture();
    final bill = allowance(s, '2026-11-10').bills.first;
    final paid = payBill(s, bill, '2026-11-10');
    final a = allowance(paid, '2026-11-10');
    expect((a.balance, a.reserved, a.free), (42300, 0, 42300));
    expect(payBill(paid, bill, '2026-11-10'), same(paid));
  });

  test('unpaying restores the reservation and balance', () {
    final s = fixture();
    final bill = allowance(s, '2026-11-10').bills.first;
    final restored = unpayBill(payBill(s, bill, '2026-11-10'), bill);
    expect(allowance(restored, '2026-11-10').toJson(), jsonEquals(allowance(s, '2026-11-10').toJson()));
    expect(restored.paidOccurrences, isEmpty);
  });

  test('does not reserve bills twice when income already excludes them', () {
    final s = fixture();
    final excl = s.copyWith(cycle: () => s.cycle!.copyWith(reserveBills: false));
    expect(allowance(excl, '2026-11-10').reserved, 0);
    final paid = payBill(excl, allowance(excl, '2026-11-10').bills.first, '2026-11-10');
    expect(allowance(paid, '2026-11-10').balance, 87300);
  });

  test('keeps negative amounts visible when bills exceed balance', () {
    final s = fixture();
    final poor = s.copyWith(cycle: () => s.cycle!.copyWith(openingBalance: 1000));
    expect(allowance(poor, '2026-11-10').free, -44000);
    expect(allowance(poor, '2026-11-10').safe, lessThan(0));
  });

  test('rollover carries unpaid bills and balance without counting old expenses again', () {
    final s = withSpend(
      fixture(),
      const DailySpend(id: 'x', amount: 100, category: 'cat-other', date: '2026-11-10'),
    );
    final n = rollover(s, 60000, '2026-11-28');
    final a = allowance(n, '2026-11-28');
    expect((a.balance, a.reserved), (147200, 90000));
    expect(n.cycle!.nextPayday, '2026-12-28');
  });

  test('starting a cycle does not subtract existing expenses twice and survives a JSON round trip', () {
    final s = withSpend(
      fixture(),
      const DailySpend(id: 'x', amount: 1200, category: 'cat-other', date: '2026-11-10'),
    );
    final n = configureCycle(
      s,
      const CycleSetup(
        nextPayday: '2026-11-28',
        frequency: Frequency.monthly,
        expectedIncome: 60000,
        balance: 86100,
        reserveBills: true,
      ),
      '2026-11-10',
    );
    expect(allowance(n, '2026-11-10').balance, 86100);
    expect(allowance(n, '2026-11-10').safe, 1150);
    expect(migrateState(n.toJson()).toJson(), jsonEquals(n.toJson()));
  });

  test('deleting or editing a spend from before the cycle adjusts the balance', () {
    final s = withSpend(
      fixture(),
      const DailySpend(id: 'old', amount: 500, category: 'cat-food', date: '2026-11-01'),
    );
    final cycled = configureCycle(
      s,
      const CycleSetup(
        nextPayday: '2026-11-28',
        frequency: Frequency.monthly,
        expectedIncome: 60000,
        balance: 87300,
        reserveBills: true,
      ),
      '2026-11-10',
    );
    expect(allowance(cycled, '2026-11-10').balance, 87300);
    // Deleting it gives the money back.
    expect(allowance(cycled.copyWith(dailySpend: const []), '2026-11-10').balance, 87800);
    // Correcting it to 200 gives back the difference.
    final edited = cycled.copyWith(dailySpend: [cycled.dailySpend.single.copyWith(amount: 200)]);
    expect(allowance(edited, '2026-11-10').balance, 87600);
  });

  test('updateCycle changes payday and balance without restarting the cycle', () {
    var s = withSpend(
      fixture(),
      const DailySpend(id: 'x', amount: 300, category: 'cat-food', date: '2026-11-12'),
    );
    s = updateCycle(
      s,
      const CycleSetup(
        nextPayday: '2026-11-30',
        frequency: Frequency.monthly,
        expectedIncome: 65000,
        balance: 90000,
        reserveBills: true,
      ),
      '2026-11-12',
    );
    final a = allowance(s, '2026-11-12');
    expect(a.balance, 90000);
    expect(a.spentToday, 300);
    expect(s.cycle!.start, '2026-11-10');
    expect(s.cycle!.nextPayday, '2026-11-30');
    expect(s.cycle!.expectedIncome, 65000);
  });

  test('expired on and after payday', () {
    final s = fixture();
    expect(allowance(s, '2026-11-27').expired, isFalse);
    expect(allowance(s, '2026-11-28').expired, isTrue);
    expect(allowance(s, '2026-11-28').days, 1);
  });

  test('pay frequencies handle month ends', () {
    expect(nextPayday('2026-01-31', Frequency.monthly), '2026-02-28');
    expect(nextPayday('2026-11-15', Frequency.twiceMonthly), '2026-11-30');
    expect(nextPayday('2026-11-30', Frequency.twiceMonthly), '2026-12-15');
    expect(nextPayday('2026-12-31', Frequency.weekly), '2027-01-07');
  });

  test('amount expressions', () {
    expect(evaluateAmount('500 + 700'), 1200);
    expect(evaluateAmount('10 + 2 × 3'), 16);
    expect(evaluateAmount('1 / 0'), isNull);
    expect(evaluateAmount('1 +'), isNull);
    expect(evaluateAmount('alert(1)'), isNull);
    expect(isIncompleteExpression('12+'), isTrue);
    expect(isIncompleteExpression('12'), isFalse);
  });

  test('dates', () {
    expect(today(DateTime(2026, 3, 1, 0, 5)), '2026-03-01');
    expect(isValidDateString('2028-02-29'), isTrue);
    expect(isValidDateString('2026-02-29'), isFalse);
    expect(isValidDateString('2026-2-01'), isFalse);
    expect(addDays('2026-12-31', 1), '2027-01-01');
    expect(daysBetween('2026-03-28', '2026-03-01'), -27);
    expect(mondayIndex('2026-12-07'), 0);
    expect(formatRelativeDate('2026-12-02', '2026-12-03'), 'Yesterday');
    expect(formatMoney(-0.0), 'KSh 0');
    expect(formatMoney(-5), 'KSh -5');
  });
}
