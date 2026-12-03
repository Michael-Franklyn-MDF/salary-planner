import 'dart:math' as math;

import 'dates.dart';
import 'models.dart';

/// A plan item falling due on a specific date.
final class DueItem {
  const DueItem(this.item, this.date);
  final PlanItem item;
  final String date;

  DueKind get kind => item.kind;
  String get key => Bill.keyFor(kind, item.id, date);

  Bill toBill() => Bill(key: key, id: item.id, kind: kind, name: item.name, amount: item.amount, date: date);
}

bool isPaid(AppState state, DueKind kind, Id itemId, String date) =>
    state.paidOccurrences.any((p) => p.kind == kind && p.itemId == itemId && p.date == date);

int? _dayForMonth(DayOfMonth? dayOfMonth, int year, int month) {
  if (dayOfMonth == null) return null;
  final length = daysInMonth(year, month);
  return dayOfMonth.isLast ? length : math.min(dayOfMonth.day!, length);
}

bool _matchesMonthlyDay(DayOfMonth? dayOfMonth, String date) {
  final d = parseDateKey(date);
  return _dayForMonth(dayOfMonth, d.year, d.month) == d.day;
}

bool _isDue(PlanItem item, String date) => switch (item) {
  OneOffCost(date: final dueDate) => dueDate == date,
  RecurringExpense(:final dayOfMonth) => _matchesMonthlyDay(dayOfMonth, date),
  Debt(:final dayOfMonth, :final endDate) =>
    (endDate == null || date.compareTo(endDate) <= 0) && _matchesMonthlyDay(dayOfMonth, date),
};

/// All plan items in the order the v2 app uses: recurring, debts, one-offs.
Iterable<PlanItem> _allItems(AppState state) => [...state.recurring, ...state.debts, ...state.oneOffs];

List<DueItem> dueItemsForDate(AppState state, String date) {
  if (!isValidDateString(date)) return const [];
  return [
    for (final item in _allItems(state))
      if (_isDue(item, date)) DueItem(item, date),
  ];
}

List<DueItem> dueItemsForRange(AppState state, String from, String to) {
  if (!isValidDateString(from) || !isValidDateString(to) || from.compareTo(to) > 0) return const [];
  final results = <DueItem>[];
  for (var date = from; date.compareTo(to) <= 0; date = addDays(date, 1)) {
    results.addAll(dueItemsForDate(state, date));
  }
  return results;
}

/// Unpaid due items in a range, as bills.
List<Bill> unpaidBills(AppState state, String from, String to) => [
  for (final due in dueItemsForRange(state, from, to))
    if (!isPaid(state, due.kind, due.item.id, due.date)) due.toBill(),
];
