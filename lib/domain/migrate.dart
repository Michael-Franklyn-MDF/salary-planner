/// Normalises stored or imported JSON (v1–v4, with or without pay-cycle data)
/// into the current [AppState]. Port of `src/domain/migrate.ts`.
library;

import 'cycle.dart';
import 'dates.dart';
import 'models.dart';
import 'money.dart';

class UnsupportedSchemaException implements Exception {
  UnsupportedSchemaException(Object? version) : message = 'Unsupported schema version: ${_jsString(version)}';
  final String message;
  @override
  String toString() => message;
}

String _jsString(Object? value) => value is num && value == value.truncate() ? '${value.toInt()}' : '$value';

String _text(Object? value) => value is String ? value : '';

Map<String, Object?> _object(Object? raw) => raw is Map ? raw.cast<String, Object?>() : const {};

String _id(String prefix, int index) => '$prefix-${index + 1}';

final _dayText = RegExp(r'^(\d{1,2})(?:st|nd|rd|th)?$');

DayOfMonth? parseDay(Object? value) {
  if (value == 'last') return const DayOfMonth.last();
  if (value is num && value.isFinite && value == value.truncate() && value >= 1 && value <= 31) {
    return DayOfMonth.day(value.toInt());
  }
  if (value is! String) return null;
  final text = value.trim().toLowerCase();
  if (text == 'last day' || text == 'end of month') return const DayOfMonth.last();
  final match = _dayText.firstMatch(text);
  if (match == null) return null;
  final day = int.parse(match.group(1)!);
  return day >= 1 && day <= 31 ? DayOfMonth.day(day) : null;
}

({DayOfMonth? dayOfMonth, String note}) _parseDue(Object? value) {
  final due = _text(value).trim();
  if (due.isEmpty) return (dayOfMonth: null, note: '');
  final day = parseDay(due);
  return (dayOfMonth: day, note: day == null ? due : '');
}

({DayOfMonth? dayOfMonth, String note}) _dueOf(Map<String, Object?> item) => item.containsKey('dayOfMonth')
    ? (dayOfMonth: parseDay(item['dayOfMonth']), note: _text(item['note']))
    : _parseDue(item['due']);

RecurringExpense _recurring(Object? raw, int index) {
  final item = _object(raw);
  final due = _dueOf(item);
  return RecurringExpense(
    id: _text(item['id']).isNotEmpty ? _text(item['id']) : _id('recurring', index),
    name: _text(item['name']),
    amount: safeAmount(item['amount']),
    dayOfMonth: due.dayOfMonth,
    note: due.note,
  );
}

OneOffCost _oneOff(Object? raw, int index) {
  final item = _object(raw);
  final legacyDue = _text(item['due']);
  final dateValue = item['date'] ?? legacyDue;
  final date = isValidDateString(dateValue) ? dateValue as String : null;
  final note = _text(item['note']).isNotEmpty ? _text(item['note']) : (date != null ? '' : legacyDue);
  return OneOffCost(
    id: _text(item['id']).isNotEmpty ? _text(item['id']) : _id('one-off', index),
    name: _text(item['name']),
    amount: safeAmount(item['amount']),
    date: date,
    note: note,
  );
}

Debt _debt(Object? raw, int index) {
  final item = _object(raw);
  final due = _dueOf(item);
  return Debt(
    id: _text(item['id']).isNotEmpty ? _text(item['id']) : _id('debt', index),
    name: _text(item['name']),
    amount: safeAmount(item['amount']),
    dayOfMonth: due.dayOfMonth,
    endDate: isValidDateString(item['endDate']) ? item['endDate']! as String : null,
    note: due.note,
  );
}

DailySpend _spend(Object? raw, int index) {
  final item = _object(raw);
  return DailySpend(
    id: _text(item['id']).isNotEmpty ? _text(item['id']) : _id('spend', index),
    amount: safeAmount(item['amount']),
    category: _text(item['category']).isNotEmpty ? _text(item['category']) : otherCategoryId,
    date: isValidDateString(item['date']) ? item['date']! as String : '1970-01-01',
    note: _text(item['note']),
  );
}

List<Category> _categories(Object? raw) {
  if (raw is! List || raw.isEmpty) return List.of(defaultCategories);
  final categories = [
    for (final (index, value) in raw.indexed)
      Category(
        id: _text(_object(value)['id']).isNotEmpty ? _text(_object(value)['id']) : _id('category', index),
        name: _text(_object(value)['name']).trim().isNotEmpty
            ? _text(_object(value)['name']).trim()
            : 'Unnamed',
      ),
  ];
  return categories.any((c) => c.id == otherCategoryId)
      ? categories
      : [...categories, defaultCategories.last];
}

List<PaidOccurrence> _paid(Object? raw) {
  if (raw is! List) return const [];
  return [
    for (final value in raw)
      if (_object(value) case final item
          when DueKind.fromJson(item['kind']) != null &&
              item['itemId'] is String &&
              isValidDateString(item['date']))
        PaidOccurrence(
          kind: DueKind.fromJson(item['kind'])!,
          itemId: item['itemId']! as String,
          date: item['date']! as String,
        ),
  ];
}

List<T> _list<T>(Object? primary, Object? legacy, T Function(Object?, int) normalize) {
  final source = primary is List ? primary : legacy;
  return source is List ? [for (final (i, x) in source.indexed) normalize(x, i)] : <T>[];
}

/// Throws [UnsupportedSchemaException] for newer schemas and
/// [CycleException] for damaged pay-cycle data; never loses fields it knows.
AppState migrateState(Object? raw) {
  if (raw is! Map) return const AppState();
  final source = raw.cast<String, Object?>();
  final version = source['schemaVersion'];
  if (version is num && version > currentSchemaVersion) throw UnsupportedSchemaException(version);

  final obol = source['obol'];
  final hasCycle = obol != null && obol != false && obol != 0 && obol != '';
  return AppState(
    income: safeAmount(source['income']),
    cycle: hasCycle ? parseCycle(obol) : null,
    recurring: _list(source['recurring'], source['exp'], _recurring),
    oneOffs: _list(source['oneOffs'], source['oneoff'], _oneOff),
    debts: _list(source['debts'], source['debt'], _debt),
    dailySpend: source['dailySpend'] is List
        ? [for (final (i, x) in (source['dailySpend']! as List).indexed) _spend(x, i)]
        : const [],
    categories: _categories(source['categories']),
    paidOccurrences: _paid(source['paidOccurrences']),
  );
}
