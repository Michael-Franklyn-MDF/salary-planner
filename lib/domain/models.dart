/// Data model, schema v4. JSON shapes match the v2/Obol web app exactly so
/// backups move freely between the old and new apps.
library;

typedef Id = String;

/// Day of the month an item repeats on: 1–31 or the last day.
final class DayOfMonth {
  const DayOfMonth.day(int this.day) : assert(day >= 1 && day <= 31);
  const DayOfMonth.last() : day = null;

  /// `null` means the last day of the month.
  final int? day;

  bool get isLast => day == null;

  Object toJson() => day ?? 'last';

  @override
  bool operator ==(Object other) => other is DayOfMonth && other.day == day;

  @override
  int get hashCode => day.hashCode;

  @override
  String toString() => isLast ? 'last' : '$day';
}

enum DueKind {
  recurring('recurring'),
  oneOff('oneOff'),
  debt('debt');

  const DueKind(this.json);
  final String json;

  static DueKind? fromJson(Object? value) {
    for (final kind in values) {
      if (kind.json == value) return kind;
    }
    return null;
  }
}

/// Common shape of the three plan item kinds.
sealed class PlanItem {
  const PlanItem();
  Id get id;
  String get name;
  double get amount;
  String get note;
  DueKind get kind;
  Map<String, Object?> toJson();
}

final class RecurringExpense extends PlanItem {
  const RecurringExpense({
    required this.id,
    required this.name,
    required this.amount,
    required this.dayOfMonth,
    this.note = '',
  });

  @override
  final Id id;
  @override
  final String name;
  @override
  final double amount;
  final DayOfMonth? dayOfMonth;
  @override
  final String note;

  @override
  DueKind get kind => DueKind.recurring;

  RecurringExpense copyWith({
    String? name,
    double? amount,
    DayOfMonth? Function()? dayOfMonth,
    String? note,
  }) => RecurringExpense(
    id: id,
    name: name ?? this.name,
    amount: amount ?? this.amount,
    dayOfMonth: dayOfMonth != null ? dayOfMonth() : this.dayOfMonth,
    note: note ?? this.note,
  );

  @override
  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'amount': amount,
    'dayOfMonth': dayOfMonth?.toJson(),
    'note': note,
  };
}

final class OneOffCost extends PlanItem {
  const OneOffCost({
    required this.id,
    required this.name,
    required this.amount,
    required this.date,
    this.note = '',
  });

  @override
  final Id id;
  @override
  final String name;
  @override
  final double amount;
  final String? date;
  @override
  final String note;

  @override
  DueKind get kind => DueKind.oneOff;

  @override
  Map<String, Object?> toJson() => {'id': id, 'name': name, 'amount': amount, 'date': date, 'note': note};
}

final class Debt extends PlanItem {
  const Debt({
    required this.id,
    required this.name,
    required this.amount,
    required this.dayOfMonth,
    this.endDate,
    this.note = '',
  });

  @override
  final Id id;
  @override
  final String name;
  @override
  final double amount;
  final DayOfMonth? dayOfMonth;
  final String? endDate;
  @override
  final String note;

  @override
  DueKind get kind => DueKind.debt;

  @override
  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'amount': amount,
    'dayOfMonth': dayOfMonth?.toJson(),
    'endDate': endDate,
    'note': note,
  };
}

final class Category {
  const Category({required this.id, required this.name});
  final Id id;
  final String name;

  Map<String, Object?> toJson() => {'id': id, 'name': name};

  @override
  bool operator ==(Object other) => other is Category && other.id == id && other.name == name;
  @override
  int get hashCode => Object.hash(id, name);
}

final class DailySpend {
  const DailySpend({
    required this.id,
    required this.amount,
    required this.category,
    required this.date,
    this.note = '',
  });
  final Id id;
  final double amount;
  final Id category;
  final String date;
  final String note;

  DailySpend copyWith({double? amount, Id? category, String? date, String? note}) => DailySpend(
    id: id,
    amount: amount ?? this.amount,
    category: category ?? this.category,
    date: date ?? this.date,
    note: note ?? this.note,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'amount': amount,
    'category': category,
    'date': date,
    'note': note,
  };

  @override
  bool operator ==(Object other) =>
      other is DailySpend &&
      other.id == id &&
      other.amount == amount &&
      other.category == category &&
      other.date == date &&
      other.note == note;
  @override
  int get hashCode => Object.hash(id, amount, category, date, note);
}

final class PaidOccurrence {
  const PaidOccurrence({required this.kind, required this.itemId, required this.date});
  final DueKind kind;
  final Id itemId;
  final String date;

  Map<String, Object?> toJson() => {'kind': kind.json, 'itemId': itemId, 'date': date};

  @override
  bool operator ==(Object other) =>
      other is PaidOccurrence && other.kind == kind && other.itemId == itemId && other.date == date;
  @override
  int get hashCode => Object.hash(kind, itemId, date);
}

enum Frequency {
  monthly('monthly', 'Monthly'),
  twiceMonthly('twice-monthly', 'Twice monthly'),
  fortnightly('fortnightly', 'Every two weeks'),
  weekly('weekly', 'Weekly');

  const Frequency(this.json, this.label);
  final String json;
  final String label;

  static Frequency? fromJson(Object? value) {
    for (final f in values) {
      if (f.json == value) return f;
    }
    return null;
  }
}

/// A bill due in (or carried into) the current pay cycle.
final class Bill {
  const Bill({
    required this.key,
    required this.id,
    required this.kind,
    required this.name,
    required this.amount,
    required this.date,
  });

  final String key;
  final Id id;
  final DueKind kind;
  final String name;
  final double amount;
  final String date;

  static String keyFor(DueKind kind, Id id, String date) => '${kind.json}:$id:$date';

  Map<String, Object?> toJson() => {
    'key': key,
    'id': id,
    'kind': kind.json,
    'name': name,
    'amount': amount,
    'date': date,
  };

  @override
  bool operator ==(Object other) =>
      other is Bill && other.key == key && other.amount == amount && other.name == name;
  @override
  int get hashCode => Object.hash(key, amount, name);
}

final class ReceivedIncome {
  const ReceivedIncome({required this.id, required this.amount, required this.date, this.note = ''});
  final Id id;
  final double amount;
  final String date;
  final String note;

  Map<String, Object?> toJson() => {'id': id, 'amount': amount, 'date': date, 'note': note};
}

final class BillPayment {
  const BillPayment({required this.key, required this.amount, required this.date});
  final String key;
  final double amount;
  final String date;

  Map<String, Object?> toJson() => {'key': key, 'amount': amount, 'date': date};
}

/// Stored for compatibility with the Obol web app; not used in calculations.
final class IncomeSource {
  const IncomeSource({
    required this.id,
    required this.name,
    required this.amount,
    required this.date,
    required this.frequency,
    this.extra = const {},
  });
  final Id id;
  final String name;
  final double amount;
  final String date;
  final Frequency frequency;

  /// Any other fields the web app stored (for example `note`), kept as-is.
  final Map<String, Object?> extra;

  Map<String, Object?> toJson() => {
    ...extra,
    'id': id,
    'name': name,
    'amount': amount,
    'date': date,
    'frequency': frequency.json,
  };
}

/// The current pay cycle ("Obol" data).
final class PayCycle {
  const PayCycle({
    required this.start,
    required this.nextPayday,
    required this.frequency,
    required this.expectedIncome,
    required this.openingBalance,
    required this.reserveBills,
    required this.capturedSpend,
    this.received = const [],
    this.payments = const [],
    this.carried = const [],
    this.sources = const [],
    this.name = '',
  });

  final String start;
  final String nextPayday;
  final Frequency frequency;
  final double expectedIncome;
  final double openingBalance;
  final bool reserveBills;

  /// Daily spend amounts that existed when the cycle started, by spend id.
  /// They are already reflected in [openingBalance].
  final Map<Id, double> capturedSpend;
  final List<ReceivedIncome> received;
  final List<BillPayment> payments;
  final List<Bill> carried;
  final List<IncomeSource> sources;
  final String name;

  PayCycle copyWith({
    String? nextPayday,
    Frequency? frequency,
    double? expectedIncome,
    double? openingBalance,
    bool? reserveBills,
    List<ReceivedIncome>? received,
    List<BillPayment>? payments,
    List<Bill>? carried,
    String? name,
  }) => PayCycle(
    start: start,
    nextPayday: nextPayday ?? this.nextPayday,
    frequency: frequency ?? this.frequency,
    expectedIncome: expectedIncome ?? this.expectedIncome,
    openingBalance: openingBalance ?? this.openingBalance,
    reserveBills: reserveBills ?? this.reserveBills,
    capturedSpend: capturedSpend,
    received: received ?? this.received,
    payments: payments ?? this.payments,
    carried: carried ?? this.carried,
    sources: sources,
    name: name ?? this.name,
  );

  Map<String, Object?> toJson() => {
    'start': start,
    'nextPayday': nextPayday,
    'frequency': frequency.json,
    'expectedIncome': expectedIncome,
    'openingBalance': openingBalance,
    'reserveBills': reserveBills,
    'capturedSpend': capturedSpend,
    'received': [for (final x in received) x.toJson()],
    'payments': [for (final x in payments) x.toJson()],
    'carried': [for (final x in carried) x.toJson()],
    'sources': [for (final x in sources) x.toJson()],
    'name': name,
  };
}

const int currentSchemaVersion = 4;
const Id otherCategoryId = 'cat-other';

const List<Category> defaultCategories = [
  Category(id: 'cat-food', name: 'Food & Groceries'),
  Category(id: 'cat-transport', name: 'Transport'),
  Category(id: 'cat-bills', name: 'Bills & Utilities'),
  Category(id: 'cat-shopping', name: 'Shopping'),
  Category(id: 'cat-entertainment', name: 'Entertainment'),
  Category(id: otherCategoryId, name: 'Other'),
];

final class AppState {
  const AppState({
    this.income = 0,
    this.recurring = const [],
    this.oneOffs = const [],
    this.debts = const [],
    this.dailySpend = const [],
    this.categories = defaultCategories,
    this.paidOccurrences = const [],
    this.cycle,
  });

  static const empty = AppState();

  final double income;
  final List<RecurringExpense> recurring;
  final List<OneOffCost> oneOffs;
  final List<Debt> debts;
  final List<DailySpend> dailySpend;
  final List<Category> categories;
  final List<PaidOccurrence> paidOccurrences;
  final PayCycle? cycle;

  int get schemaVersion => currentSchemaVersion;

  bool get hasAnyData =>
      cycle != null ||
      income != 0 ||
      recurring.isNotEmpty ||
      oneOffs.isNotEmpty ||
      debts.isNotEmpty ||
      dailySpend.isNotEmpty;

  AppState copyWith({
    double? income,
    List<RecurringExpense>? recurring,
    List<OneOffCost>? oneOffs,
    List<Debt>? debts,
    List<DailySpend>? dailySpend,
    List<Category>? categories,
    List<PaidOccurrence>? paidOccurrences,
    PayCycle? Function()? cycle,
  }) => AppState(
    income: income ?? this.income,
    recurring: recurring ?? this.recurring,
    oneOffs: oneOffs ?? this.oneOffs,
    debts: debts ?? this.debts,
    dailySpend: dailySpend ?? this.dailySpend,
    categories: categories ?? this.categories,
    paidOccurrences: paidOccurrences ?? this.paidOccurrences,
    cycle: cycle != null ? cycle() : this.cycle,
  );

  Category categoryFor(Id id) => categories.firstWhere(
    (c) => c.id == id,
    orElse: () => categories.firstWhere((c) => c.id == otherCategoryId, orElse: () => defaultCategories.last),
  );

  /// Same keys and value shapes as the web app's `AppState`.
  Map<String, Object?> toJson() => {
    'schemaVersion': schemaVersion,
    'income': income,
    if (cycle != null) 'obol': cycle!.toJson(),
    'recurring': [for (final x in recurring) x.toJson()],
    'oneOffs': [for (final x in oneOffs) x.toJson()],
    'debts': [for (final x in debts) x.toJson()],
    'dailySpend': [for (final x in dailySpend) x.toJson()],
    'categories': [for (final x in categories) x.toJson()],
    'paidOccurrences': [for (final x in paidOccurrences) x.toJson()],
  };
}
