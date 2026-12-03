/// Pay-cycle budgeting: money until payday, bills reserved, daily allowance.
/// Port of `src/domain/obol.ts` from the web app; results are checked against
/// fixtures generated from that code (`test/fixtures/parity/cycle.json`).
library;

import 'dart:math' as math;

import 'calendar.dart';
import 'dates.dart';
import 'models.dart';
import 'money.dart';

class CycleException implements Exception {
  const CycleException(this.message);
  final String message;
  @override
  String toString() => message;
}

String nextPayday(String date, Frequency frequency) {
  switch (frequency) {
    case Frequency.weekly:
      return addDays(date, 7);
    case Frequency.fortnightly:
      return addDays(date, 14);
    case Frequency.twiceMonthly:
      final d = parseDateKey(date);
      final last = daysInMonth(d.year, d.month);
      if (d.day < 15) return formatDateKey(d.year, d.month, 15);
      if (d.day < last) return formatDateKey(d.year, d.month, last);
      return dateKeyOf(DateTime.utc(d.year, d.month + 1, 15));
    case Frequency.monthly:
      final d = parseDateKey(date);
      final target = DateTime.utc(d.year, d.month + 1, 1);
      return formatDateKey(
        target.year,
        target.month,
        math.min(d.day, daysInMonth(target.year, target.month)),
      );
  }
}

/// The numbers behind "safe to spend today".
final class Allowance {
  const Allowance({
    required this.balance,
    required this.reserved,
    required this.free,
    required this.days,
    required this.daily,
    required this.safe,
    required this.spentToday,
    required this.bills,
    required this.expired,
  });

  static const none = Allowance(
    balance: 0,
    reserved: 0,
    free: 0,
    days: 0,
    daily: 0,
    safe: 0,
    spentToday: 0,
    bills: [],
    expired: false,
  );

  /// Money until payday after spending, income received and bills paid.
  final double balance;

  /// Unpaid bills set aside (0 when the cycle does not reserve bills).
  final double reserved;

  /// [balance] minus [reserved].
  final double free;

  /// Days left until payday, at least 1.
  final int days;

  /// Today's allowance, before today's spending.
  final double daily;

  /// What is still safe to spend today.
  final double safe;
  final double spentToday;

  /// Unpaid bills in this cycle, carried ones first by date.
  final List<Bill> bills;

  /// True on or after payday: the cycle should be rolled over.
  final bool expired;

  Map<String, Object?> toJson() => {
    'balance': balance,
    'reserved': reserved,
    'free': free,
    'days': days,
    'daily': daily,
    'safe': safe,
    'spentToday': spentToday,
    'bills': [for (final b in bills) b.toJson()],
    'expired': expired,
  };
}

Allowance allowance(AppState state, String date) {
  final cycle = state.cycle;
  if (cycle == null) return Allowance.none;

  final days = math.max(1, daysBetween(date, cycle.nextPayday));
  final spendIds = {for (final x in state.dailySpend) x.id};

  var changed = 0.0;
  for (final x in state.dailySpend) {
    changed = changed + x.amount - (cycle.capturedSpend[x.id] ?? 0);
  }
  var removed = 0.0;
  for (final entry in cycle.capturedSpend.entries) {
    if (!spendIds.contains(entry.key)) removed += entry.value;
  }
  final delta = changed - removed;

  final received = cycle.received.fold(0.0, (n, x) => n + x.amount);
  final paid = cycle.payments.fold(0.0, (n, x) => n + x.amount);
  final balance = roundMoney(cycle.openingBalance - delta + received - paid);

  final upcoming = unpaidBills(state, cycle.start, addDays(cycle.nextPayday, -1));
  final paidKeys = {for (final p in cycle.payments) p.key};
  final seen = <String>{};
  final bills = <Bill>[
    for (final b in [...cycle.carried, ...upcoming])
      if (seen.add(b.key) && !paidKeys.contains(b.key)) b,
  ];
  _stableSortByDate(bills);

  final reserved = cycle.reserveBills ? roundMoney(bills.fold(0.0, (n, b) => n + b.amount)) : 0.0;
  final free = roundMoney(balance - reserved);
  final spentToday = roundMoney(
    state.dailySpend.where((x) => x.date == date).fold(0.0, (n, x) => n + x.amount),
  );
  final daily = roundMoney((free + spentToday) / days);

  return Allowance(
    balance: balance,
    reserved: reserved,
    free: free,
    days: days,
    daily: daily,
    safe: roundMoney(daily - spentToday),
    spentToday: spentToday,
    bills: bills,
    expired: date.compareTo(cycle.nextPayday) >= 0,
  );
}

void _stableSortByDate(List<Bill> bills) {
  final indexed = [for (var i = 0; i < bills.length; i++) (i, bills[i])];
  indexed.sort((a, b) {
    final byDate = a.$2.date.compareTo(b.$2.date);
    return byDate != 0 ? byDate : a.$1.compareTo(b.$1);
  });
  for (var i = 0; i < indexed.length; i++) {
    bills[i] = indexed[i].$2;
  }
}

/// Settings for starting (or editing) a pay cycle.
final class CycleSetup {
  const CycleSetup({
    required this.nextPayday,
    required this.frequency,
    required this.expectedIncome,
    required this.balance,
    required this.reserveBills,
  });
  final String nextPayday;
  final Frequency frequency;
  final double expectedIncome;
  final double balance;
  final bool reserveBills;
}

/// Starts a cycle today with [setup]. Existing spending is treated as already
/// reflected in the balance. Bills overdue from a previous cycle carry over.
AppState configureCycle(AppState state, CycleSetup setup, String date) {
  if (!isValidDateString(setup.nextPayday) ||
      setup.nextPayday.compareTo(date) <= 0 ||
      !setup.balance.isFinite ||
      !setup.expectedIncome.isFinite ||
      setup.expectedIncome < 0) {
    throw const CycleException('Choose a future payday and valid amounts.');
  }
  final previous = state.cycle;
  return state.copyWith(
    cycle: () => PayCycle(
      start: date,
      nextPayday: setup.nextPayday,
      frequency: setup.frequency,
      expectedIncome: setup.expectedIncome,
      openingBalance: setup.balance,
      reserveBills: setup.reserveBills,
      capturedSpend: {for (final x in state.dailySpend) x.id: x.amount},
      carried: previous == null
          ? const []
          : [
              for (final b in allowance(state, date).bills)
                if (b.date.compareTo(date) < 0) b,
            ],
      sources: previous?.sources ?? const [],
      name: previous?.name ?? '',
    ),
  );
}

/// Records a bill as paid once. Paying an already-paid bill changes nothing.
AppState payBill(AppState state, Bill bill, String date) {
  final cycle = state.cycle;
  if (cycle == null ||
      cycle.payments.any((p) => p.key == bill.key) ||
      isPaid(state, bill.kind, bill.id, bill.date)) {
    return state;
  }
  return state.copyWith(
    paidOccurrences: [
      ...state.paidOccurrences,
      PaidOccurrence(kind: bill.kind, itemId: bill.id, date: bill.date),
    ],
    cycle: () => cycle.copyWith(
      payments: [
        ...cycle.payments,
        BillPayment(key: bill.key, amount: cycle.reserveBills ? bill.amount : 0, date: date),
      ],
    ),
  );
}

/// Undoes [payBill] for [bill].
AppState unpayBill(AppState state, Bill bill) {
  final cycle = state.cycle;
  return state.copyWith(
    paidOccurrences: [
      for (final p in state.paidOccurrences)
        if (!(p.kind == bill.kind && p.itemId == bill.id && p.date == bill.date)) p,
    ],
    cycle: cycle == null
        ? null
        : () => cycle.copyWith(
            payments: [
              for (final p in cycle.payments)
                if (p.key != bill.key) p,
            ],
          ),
  );
}

/// Starts the next cycle on payday: carries the balance plus [received]
/// income and any unpaid bills.
AppState rollover(AppState state, double received, String date) {
  final cycle = state.cycle;
  if (cycle == null || !received.isFinite || received < 0) {
    throw const CycleException('Enter the income actually received.');
  }
  final previous = allowance(state, date);
  var next = nextPayday(cycle.nextPayday, cycle.frequency);
  while (next.compareTo(date) <= 0) {
    next = nextPayday(next, cycle.frequency);
  }
  final configured = configureCycle(
    state,
    CycleSetup(
      nextPayday: next,
      frequency: cycle.frequency,
      expectedIncome: cycle.expectedIncome,
      balance: previous.balance + received,
      reserveBills: cycle.reserveBills,
    ),
    date,
  );
  return configured.copyWith(cycle: () => configured.cycle!.copyWith(carried: previous.bills));
}

/// Changes payday, frequency, income or reserving without restarting the
/// cycle: the cycle start, spending baseline, income and payments are kept,
/// and [balance] becomes today's balance.
AppState updateCycle(AppState state, CycleSetup setup, String date) {
  final cycle = state.cycle;
  if (cycle == null) return configureCycle(state, setup, date);
  if (!isValidDateString(setup.nextPayday) ||
      setup.nextPayday.compareTo(date) <= 0 ||
      !setup.balance.isFinite ||
      !setup.expectedIncome.isFinite ||
      setup.expectedIncome < 0) {
    throw const CycleException('Choose a future payday and valid amounts.');
  }
  final current = allowance(state, date).balance;
  return state.copyWith(
    cycle: () => cycle.copyWith(
      nextPayday: setup.nextPayday,
      frequency: setup.frequency,
      expectedIncome: setup.expectedIncome,
      reserveBills: setup.reserveBills,
      openingBalance: roundMoney(cycle.openingBalance + setup.balance - current),
    ),
  );
}

/// Parses `PayCycle` JSON with the same checks as the web app.
PayCycle parseCycle(Object? raw) {
  const invalid = CycleException('Obol pay-cycle data is invalid. Original data has been preserved.');
  if (raw is! Map) throw invalid;
  final o = raw.cast<String, Object?>();
  final start = o['start'];
  final next = o['nextPayday'];
  final frequency = Frequency.fromJson(o['frequency']);
  final opening = o['openingBalance'];
  final expected = o['expectedIncome'];
  final captured = o['capturedSpend'];
  final lists = [o['received'], o['payments'], o['carried'], o['sources']];
  if (!isValidDateString(start) ||
      !isValidDateString(next) ||
      (next as String).compareTo(start as String) <= 0 ||
      frequency == null ||
      opening is! num ||
      !opening.isFinite ||
      expected is! num ||
      !expected.isFinite ||
      captured is! Map ||
      lists.any((x) => x is! List)) {
    throw invalid;
  }

  final capturedSpend = <Id, double>{};
  for (final MapEntry(:key, :value) in captured.entries) {
    if (value is! num || !value.isFinite) throw const CycleException('Invalid saved expense baseline');
    capturedSpend['$key'] = value.toDouble();
  }

  const badEntry = CycleException('Invalid saved pay-cycle entry');
  Map<String, Object?> entry(Object? x) {
    if (x is! Map) throw badEntry;
    final m = x.cast<String, Object?>();
    final amount = m['amount'];
    if (amount is! num || !amount.isFinite || amount < 0 || !isValidDateString(m['date'])) throw badEntry;
    return m;
  }

  String text(Object? v) => v is String ? v : '';
  double amount(Map<String, Object?> m) => (m['amount']! as num).toDouble();

  final received = [
    for (final m in (lists[0]! as List).map(entry))
      ReceivedIncome(id: text(m['id']), amount: amount(m), date: m['date']! as String, note: text(m['note'])),
  ];
  final payments = [
    for (final m in (lists[1]! as List).map(entry))
      BillPayment(key: text(m['key']), amount: amount(m), date: m['date']! as String),
  ];
  final carried = [
    for (final m in (lists[2]! as List).map(entry))
      Bill(
        key: text(m['key']),
        id: text(m['id']),
        kind: DueKind.fromJson(m['kind']) ?? (throw badEntry),
        name: text(m['name']),
        amount: amount(m),
        date: m['date']! as String,
      ),
  ];
  final sources = [
    for (final m in (lists[3]! as List).map(entry))
      IncomeSource(
        id: text(m['id']),
        name: text(m['name']),
        amount: amount(m),
        date: m['date']! as String,
        frequency: Frequency.fromJson(m['frequency']) ?? Frequency.monthly,
        extra: {
          for (final e in m.entries)
            if (!const {'id', 'name', 'amount', 'date', 'frequency'}.contains(e.key)) e.key: e.value,
        },
      ),
  ];

  return PayCycle(
    start: start,
    nextPayday: next,
    frequency: frequency,
    expectedIncome: expected.toDouble(),
    openingBalance: opening.toDouble(),
    reserveBills: o['reserveBills'] != false,
    capturedSpend: capturedSpend,
    received: received,
    payments: payments,
    carried: carried,
    sources: sources,
    name: text(o['name']),
  );
}
