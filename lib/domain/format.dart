/// Money and date text, matching the web app (`src/lib/format.ts`).
library;

import 'dates.dart';

const _weekdaysShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _weekdaysLong = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// `KSh 1,234.5`: thousands separators, up to 2 decimals (half away from zero,
/// on the shortest decimal form like `Intl.NumberFormat`), minus sign if negative.
String formatMoney(double amount, {bool symbol = true}) {
  final text = formatNumber(amount);
  return symbol ? 'KSh $text' : text;
}

String formatNumber(double amount) {
  if (amount.isNaN) return 'NaN';
  if (amount.isInfinite) return amount > 0 ? '∞' : '-∞';
  if (amount == 0) return '0';
  final negative = amount < 0;
  var digits = amount.abs().toString();
  if (digits.contains('e')) digits = amount.abs().toStringAsFixed(amount.abs() < 1 ? 20 : 2);
  final dot = digits.indexOf('.');
  var whole = dot < 0 ? digits : digits.substring(0, dot);
  var frac = dot < 0 ? '' : digits.substring(dot + 1);

  if (frac.length > 2) {
    final roundUp = frac.codeUnitAt(2) >= 0x35; // '5'
    var cents = int.parse(frac.substring(0, 2)) + (roundUp ? 1 : 0);
    if (cents == 100) {
      cents = 0;
      whole = (BigInt.parse(whole) + BigInt.one).toString();
    }
    frac = cents.toString().padLeft(2, '0');
  }
  frac = frac.replaceFirst(RegExp(r'0+$'), '');

  final grouped = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) grouped.write(',');
    grouped.write(whole[i]);
  }
  final body = frac.isEmpty ? '$grouped' : '$grouped.$frac';
  return body == '0' ? '0' : (negative ? '-$body' : body);
}

/// `Tue 20 Oct`
String formatShortDate(String date) {
  final d = parseDateKey(date);
  return '${_weekdaysShort[d.weekday - 1]} ${d.day} ${monthNames[d.month - 1].substring(0, 3)}';
}

/// `Tuesday 20 October`
String formatLongDate(String date) {
  final d = parseDateKey(date);
  return '${_weekdaysLong[d.weekday - 1]} ${d.day} ${monthNames[d.month - 1]}';
}

/// `20 Oct`
String formatDayMonth(String date) {
  final d = parseDateKey(date);
  return '${d.day} ${monthNames[d.month - 1].substring(0, 3)}';
}

/// `October 2026`
String formatMonthYear(String date) {
  final d = parseDateKey(date);
  return '${monthNames[d.month - 1]} ${d.year}';
}

/// `Today`, `Yesterday`, `Tomorrow` or the short date.
String formatRelativeDate(String date, String today) {
  final diff = daysBetween(today, date);
  return switch (diff) {
    0 => 'Today',
    -1 => 'Yesterday',
    1 => 'Tomorrow',
    _ => formatShortDate(date),
  };
}

String weekdayInitial(int mondayIndex) => _weekdaysShort[mondayIndex].substring(0, 1);
String weekdayShort(int mondayIndex) => _weekdaysShort[mondayIndex];

String plural(int count, String one, [String? many]) => '$count ${count == 1 ? one : (many ?? '${one}s')}';
