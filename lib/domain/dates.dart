/// Calendar dates as strict `YYYY-MM-DD` strings in local time.
///
/// Dates are compared as strings (lexical order equals chronological order).
/// Never use `toIso8601String()` on a local `DateTime` for "today": build it
/// from the local fields with [today].
library;

final _datePattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

String _pad2(int value) => value.toString().padLeft(2, '0');

/// Today's local date as `YYYY-MM-DD`.
String today([DateTime? now]) {
  final local = (now ?? DateTime.now()).toLocal();
  return formatDateKey(local.year, local.month, local.day);
}

String formatDateKey(int year, int month, int day) =>
    '${year.toString().padLeft(4, '0')}-${_pad2(month)}-${_pad2(day)}';

int daysInMonth(int year, int month) => DateTime.utc(year, month + 1, 0).day;

String lastDayOfMonth(int year, int month) =>
    formatDateKey(year, month, daysInMonth(year, month));

bool isValidDateString(Object? value) {
  if (value is! String) return false;
  final match = _datePattern.firstMatch(value);
  if (match == null) return false;
  final year = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  final day = int.parse(match.group(3)!);
  if (month < 1 || month > 12) return false;
  return day >= 1 && day <= daysInMonth(year, month);
}

/// Parses a valid date key into a UTC midday `DateTime` (safe for arithmetic).
DateTime parseDateKey(String value) {
  if (!isValidDateString(value)) {
    throw FormatException('Invalid calendar date: $value');
  }
  return DateTime.utc(
    int.parse(value.substring(0, 4)),
    int.parse(value.substring(5, 7)),
    int.parse(value.substring(8, 10)),
    12,
  );
}

String dateKeyOf(DateTime date) => formatDateKey(date.year, date.month, date.day);

String addDays(String date, int days) {
  final d = parseDateKey(date);
  return dateKeyOf(DateTime.utc(d.year, d.month, d.day + days, 12));
}

/// Whole days from [from] to [to] (negative when [to] is earlier).
int daysBetween(String from, String to) =>
    (parseDateKey(to).difference(parseDateKey(from)).inHours / 24).round();

/// Monday-based weekday index, 0 = Monday … 6 = Sunday.
int mondayIndex(String date) => parseDateKey(date).weekday - 1;
