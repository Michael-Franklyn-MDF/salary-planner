import 'dart:async';

import 'package:flutter/foundation.dart' hide Category;

import '../domain/cycle.dart';
import '../domain/dates.dart' as dates;
import '../domain/ids.dart';
import '../domain/models.dart';
import 'prefs.dart';
import 'storage.dart';

/// An unsaved expense or income entry, kept in memory across navigation.
final class EntryDraft {
  const EntryDraft({
    this.expression = '',
    this.category = 'cat-food',
    this.date,
    this.note = '',
    this.editingId,
    this.isIncome = false,
  });

  final String expression;
  final Id category;
  final String? date;
  final String note;
  final Id? editingId;
  final bool isIncome;

  bool get isDirty => expression.isNotEmpty || note.isNotEmpty;

  EntryDraft copyWith({String? expression, Id? category, String? date, String? note}) => EntryDraft(
    expression: expression ?? this.expression,
    category: category ?? this.category,
    date: date ?? this.date,
    note: note ?? this.note,
    editingId: editingId,
    isIncome: isIncome,
  );
}

/// Holds the app data, applies every change, and saves after each one.
///
/// Mutations that remove data return the previous state so the UI can offer
/// Undo via [restore].
class AppStore extends ChangeNotifier {
  AppStore({
    required this._store,
    AppState initial = const AppState(),
    this._theme = ThemePreference.system,
    String Function()? clock,
  }) : _state = initial,
       _clock = clock ?? dates.today;

  final KeyValueStore _store;
  final String Function() _clock;
  AppState _state;
  ThemePreference _theme;
  String? _saveError;
  Future<void> _saving = Future.value();
  EntryDraft? draft;

  AppState get state => _state;
  ThemePreference get theme => _theme;
  String get today => _clock();

  /// Non-null when the latest save failed. The data is still in memory.
  String? get saveError => _saveError;

  (AppState, String)? _allowanceKey;
  Allowance? _allowance;

  Allowance get allowanceToday {
    final key = (_state, today);
    if (_allowanceKey == null || !identical(_allowanceKey!.$1, key.$1) || _allowanceKey!.$2 != key.$2) {
      _allowance = allowance(_state, key.$2);
      _allowanceKey = key;
    }
    return _allowance!;
  }

  bool get hasCycle => _state.cycle != null;

  /// Changes only when a pay cycle starts or is cleared. The router listens
  /// to this rather than to every data change.
  late final ValueNotifier<bool> cycleStatus = ValueNotifier(hasCycle);

  /// Applies [next], notifies listeners and saves. Returns the previous state.
  AppState commit(AppState next) {
    final previous = _state;
    if (identical(previous, next)) return previous;
    _state = next;
    cycleStatus.value = hasCycle;
    notifyListeners();
    _queueSave();
    return previous;
  }

  void _queueSave() {
    _saving = _saving.then((_) async {
      final error = await saveState(_store, _state);
      if (error != _saveError) {
        _saveError = error;
        notifyListeners();
      }
    });
  }

  /// Completes when every queued save has finished (used by tests).
  Future<void> get settled => _saving;

  Future<void> retrySave() {
    _queueSave();
    return _saving;
  }

  AppState restore(AppState previous) => commit(previous);

  // Spending -----------------------------------------------------------------

  AppState saveSpend({
    Id? id,
    required double amount,
    required Id category,
    required String date,
    String note = '',
  }) {
    final item = DailySpend(
      id: id ?? newId(),
      amount: amount,
      category: category,
      date: date,
      note: note.trim(),
    );
    final exists = _state.dailySpend.any((x) => x.id == item.id);
    return commit(
      _state.copyWith(
        dailySpend: exists
            ? [for (final x in _state.dailySpend) x.id == item.id ? item : x]
            : [..._state.dailySpend, item],
      ),
    );
  }

  AppState deleteSpend(Id id) => commit(
    _state.copyWith(
      dailySpend: [
        for (final x in _state.dailySpend)
          if (x.id != id) x,
      ],
    ),
  );

  // Income received in the current cycle -------------------------------------

  AppState recordIncome({required double amount, required String date, String note = ''}) {
    final cycle = _state.cycle;
    if (cycle == null) throw const CycleException('Set up your pay cycle first.');
    return commit(
      _state.copyWith(
        cycle: () => cycle.copyWith(
          received: [
            ...cycle.received,
            ReceivedIncome(id: newId(), amount: amount, date: date, note: note.trim()),
          ],
        ),
      ),
    );
  }

  AppState deleteIncome(Id id) {
    final cycle = _state.cycle;
    if (cycle == null) return _state;
    return commit(
      _state.copyWith(
        cycle: () => cycle.copyWith(
          received: [
            for (final x in cycle.received)
              if (x.id != id) x,
          ],
        ),
      ),
    );
  }

  // Plan items ----------------------------------------------------------------

  AppState savePlanItem(PlanItem item) {
    List<T> upsert<T extends PlanItem>(List<T> items, T item) => items.any((x) => x.id == item.id)
        ? [for (final x in items) x.id == item.id ? item : x]
        : [...items, item];
    return commit(switch (item) {
      RecurringExpense() => _state.copyWith(recurring: upsert(_state.recurring, item)),
      OneOffCost() => _state.copyWith(oneOffs: upsert(_state.oneOffs, item)),
      Debt() => _state.copyWith(debts: upsert(_state.debts, item)),
    });
  }

  AppState deletePlanItem(PlanItem item) => commit(switch (item) {
    RecurringExpense() => _state.copyWith(
      recurring: [
        for (final x in _state.recurring)
          if (x.id != item.id) x,
      ],
    ),
    OneOffCost() => _state.copyWith(
      oneOffs: [
        for (final x in _state.oneOffs)
          if (x.id != item.id) x,
      ],
    ),
    Debt() => _state.copyWith(
      debts: [
        for (final x in _state.debts)
          if (x.id != item.id) x,
      ],
    ),
  });

  // Bills ---------------------------------------------------------------------

  /// Marks [bill] paid. Inside the current cycle this also records the payment
  /// so the reserved money is released exactly once.
  AppState markPaid(Bill bill) {
    final inCycle = allowanceToday.bills.any((b) => b.key == bill.key);
    if (inCycle) return commit(payBill(_state, bill, today));
    if (isPaidBill(bill)) return _state;
    return commit(
      _state.copyWith(
        paidOccurrences: [
          ..._state.paidOccurrences,
          PaidOccurrence(kind: bill.kind, itemId: bill.id, date: bill.date),
        ],
      ),
    );
  }

  AppState unmarkPaid(Bill bill) => commit(unpayBill(_state, bill));

  bool isPaidBill(Bill bill) =>
      _state.paidOccurrences.any((p) => p.kind == bill.kind && p.itemId == bill.id && p.date == bill.date);

  // Categories ----------------------------------------------------------------

  AppState addCategory(String name) => commit(
    _state.copyWith(
      categories: [
        ..._state.categories,
        Category(id: newId(), name: name.trim()),
      ],
    ),
  );

  AppState renameCategory(Id id, String name) => commit(
    _state.copyWith(
      categories: [for (final c in _state.categories) c.id == id ? Category(id: id, name: name.trim()) : c],
    ),
  );

  /// Deletes a category; its entries move to "Other". "Other" cannot be deleted.
  AppState deleteCategory(Id id) {
    if (id == otherCategoryId) return _state;
    return commit(
      _state.copyWith(
        categories: [
          for (final c in _state.categories)
            if (c.id != id) c,
        ],
        dailySpend: [
          for (final x in _state.dailySpend) x.category == id ? x.copyWith(category: otherCategoryId) : x,
        ],
      ),
    );
  }

  // Pay cycle -----------------------------------------------------------------

  /// Starts a cycle, or edits the running one without restarting it.
  AppState saveCycle(CycleSetup setup) =>
      commit(hasCycle ? updateCycle(_state, setup, today) : configureCycle(_state, setup, today));

  AppState startNextCycle(double received) => commit(rollover(_state, received, today));

  AppState setName(String name) {
    final cycle = _state.cycle;
    if (cycle == null) return _state;
    return commit(_state.copyWith(cycle: () => cycle.copyWith(name: name.trim())));
  }

  // Whole data ----------------------------------------------------------------

  AppState replaceAll(AppState next) {
    draft = null;
    return commit(next);
  }

  AppState clearAll() {
    draft = null;
    return commit(const AppState());
  }

  // Preferences ---------------------------------------------------------------

  Future<void> setTheme(ThemePreference theme) async {
    _theme = theme;
    notifyListeners();
    await saveThemePreference(_store, theme);
  }

  void setDraft(EntryDraft? value) {
    draft = value;
  }
}
