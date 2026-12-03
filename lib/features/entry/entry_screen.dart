import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/app_store.dart';
import '../../domain/amount_expression.dart';
import '../../domain/format.dart';
import '../../domain/models.dart';
import '../../ui/store_scope.dart';
import '../../ui/theme/tokens.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/icons.dart';
import 'keypad.dart';

/// Add or edit an expense, or record income received, with a keypad that
/// accepts simple sums. A new entry's draft survives leaving the screen.
class EntryScreen extends StatefulWidget {
  const EntryScreen({super.key, this.income = false, this.editId});
  final bool income;
  final String? editId;

  @override
  State<EntryScreen> createState() => _EntryScreenState();
}

class _EntryScreenState extends State<EntryScreen> {
  late final AppStore _store = context.storeRead;
  final _note = TextEditingController();
  final _keypadFocus = FocusNode(debugLabel: 'keypad');
  String _expression = '';
  String _category = 'cat-food';
  late String _date = _store.today;
  DailySpend? _editing;
  String? _error;
  bool _restoredDraft = false;
  String _initialSignature = '';

  bool get _isEdit => _editing != null;

  @override
  void initState() {
    super.initState();
    final categories = _store.state.categories;
    if (!categories.any((c) => c.id == _category)) _category = categories.first.id;

    if (widget.editId != null) {
      for (final x in _store.state.dailySpend) {
        if (x.id == widget.editId) _editing = x;
      }
      if (_editing != null) {
        _expression = formatNumber(_editing!.amount).replaceAll(',', '');
        _category = _editing!.category;
        _date = _editing!.date;
        _note.text = _editing!.note;
      }
    } else if (_store.draft case final draft?
        when draft.isIncome == widget.income && draft.editingId == null) {
      _expression = draft.expression;
      _category = categories.any((c) => c.id == draft.category) ? draft.category : _category;
      _date = draft.date ?? _date;
      _note.text = draft.note;
      _restoredDraft = draft.isDirty;
    }
    _initialSignature = _signature;
    _note.addListener(_persistDraft);
  }

  @override
  void dispose() {
    _note.dispose();
    _keypadFocus.dispose();
    super.dispose();
  }

  String get _signature => '$_expression|$_category|$_date|${_note.text}';

  void _persistDraft() {
    if (_isEdit || widget.editId != null) return;
    _store.setDraft(
      EntryDraft(
        expression: _expression,
        category: _category,
        date: _date,
        note: _note.text,
        isIncome: widget.income,
      ),
    );
  }

  void _onKey(String key) {
    setState(() {
      _expression = applyKey(_expression, key);
      _error = null;
    });
    _persistDraft();
  }

  double? get _value {
    if (_expression.isEmpty) return null;
    final complete = isIncompleteExpression(_expression)
        ? _expression.substring(0, _expression.length - 1)
        : _expression;
    return complete.isEmpty ? null : evaluateAmount(complete);
  }

  bool get _hasOperator =>
      RegExp('[$plus$minus$times$divide]').hasMatch(_expression.replaceFirst(RegExp('^-'), ''));

  void _save() {
    final amount = _value;
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Enter an amount greater than zero.');
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final AppState before;
    final String message;
    if (widget.income) {
      before = _store.recordIncome(amount: amount, date: _date, note: _note.text);
      message = 'Income of ${formatMoney(amount)} recorded';
    } else {
      before = _store.saveSpend(
        id: _editing?.id,
        amount: amount,
        category: _category,
        date: _date,
        note: _note.text,
      );
      message = _isEdit ? 'Expense updated' : 'Expense of ${formatMoney(amount)} added';
    }
    if (!_isEdit) _store.setDraft(null);
    final safe = _store.hasCycle ? ' · ${formatMoney(_store.allowanceToday.safe)} safe today' : '';
    _close();
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text('$message$safe'),
        duration: const Duration(seconds: 6),
        action: SnackBarAction(label: 'Undo', onPressed: () => _store.restore(before)),
      ),
    );
  }

  void _delete() {
    final entry = _editing!;
    final messenger = ScaffoldMessenger.of(context);
    final before = _store.deleteSpend(entry.id);
    _close();
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text('Expense of ${formatMoney(entry.amount)} deleted'),
        duration: const Duration(seconds: 6),
        action: SnackBarAction(label: 'Undo', onPressed: () => _store.restore(before)),
      ),
    );
  }

  void _close() => context.canPop() ? context.pop() : context.go('/home');

  void _clearDraft() {
    setState(() {
      _expression = '';
      _note.clear();
      _date = _store.today;
      _restoredDraft = false;
    });
    _store.setDraft(null);
  }

  Future<void> _onBack() async {
    if (_isEdit && _signature != _initialSignature) {
      final discard = await confirmAction(
        context,
        title: 'Discard changes?',
        message: 'Your changes to this expense haven’t been saved.',
        confirmLabel: 'Discard',
        cancelLabel: 'Keep editing',
      );
      if (!discard || !mounted) return;
    }
    _close();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final c = context.colors;
    final cycle = store.state.cycle;
    final title = widget.income ? 'Record income' : (_isEdit ? 'Edit expense' : 'Add expense');
    final value = _value;
    final firstDate = widget.income && cycle != null ? cycle.start : '2000-01-01';
    final dirtyEdit = _isEdit && _signature != _initialSignature;
    final wide = context.isWide;

    if (widget.editId != null && _editing == null) {
      return PageFrame(
        title: 'Expense not found',
        children: [Text('It may have been deleted.', style: Styles.body.copyWith(color: c.muted))],
      );
    }

    return PopScope(
      canPop: !dirtyEdit,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Focus(
                focusNode: _keypadFocus,
                autofocus: true,
                onKeyEvent: (node, event) {
                  final key = keyForEvent(event);
                  if (key == null) return KeyEventResult.ignored;
                  _onKey(key);
                  return KeyEventResult.handled;
                },
                child: CustomScrollView(
                  slivers: [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      // Desktop: a form of comfortable height, centred in the
                      // pane, rather than stretched down a tall window.
                      child: Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxHeight: wide ? 680 : double.infinity),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(Space.l, Space.xs, Space.l, Space.l),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    BackLink(label: 'Cancel', onPressed: _onBack),
                                    const Spacer(),
                                    if (_isEdit)
                                      IconButton(
                                        tooltip: 'Delete expense',
                                        color: c.danger,
                                        onPressed: _delete,
                                        icon: const Icon(Icons.delete_outline_rounded),
                                      ),
                                  ],
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: Space.s),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: wide && ToolbarTitle.of(context) == title
                                            ? const SizedBox.shrink()
                                            : Semantics(
                                                header: true,
                                                child: Text(title, style: Styles.headline),
                                              ),
                                      ),
                                      if (_restoredDraft)
                                        ActionChip(
                                          avatar: const Icon(Icons.close_rounded, size: 16),
                                          label: const Text('Clear draft'),
                                          onPressed: _clearDraft,
                                        ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  child: Center(
                                    child: _AmountDisplay(
                                      value: value,
                                      expression: _hasOperator ? _expression : null,
                                      error: _error,
                                      color: widget.income ? c.text : null,
                                    ),
                                  ),
                                ),
                                if (!widget.income) ...[
                                  _CategoryChips(
                                    categories: store.state.categories,
                                    selected: _category,
                                    onSelected: (id) {
                                      setState(() => _category = id);
                                      _persistDraft();
                                    },
                                  ),
                                  const SizedBox(height: Space.s),
                                ],
                                Row(
                                  children: [
                                    _DateChip(
                                      date: _date,
                                      today: store.today,
                                      firstDate: firstDate,
                                      onChanged: (d) {
                                        setState(() => _date = d);
                                        _persistDraft();
                                      },
                                    ),
                                    const SizedBox(width: Space.s),
                                    Expanded(
                                      child: TextField(
                                        controller: _note,
                                        maxLength: 120,
                                        textCapitalization: TextCapitalization.sentences,
                                        style: Styles.body,
                                        decoration: InputDecoration(
                                          isDense: true,
                                          counterText: '',
                                          hintText: widget.income
                                              ? 'Where it came from (optional)'
                                              : 'Note (optional)',
                                          contentPadding: const EdgeInsets.symmetric(
                                            horizontal: Space.l,
                                            vertical: 13,
                                          ),
                                        ),
                                        onSubmitted: (_) => _keypadFocus.requestFocus(),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: Space.m),
                                SizedBox(
                                  height: (MediaQuery.sizeOf(context).height * 0.42).clamp(236.0, 352.0),
                                  child: AmountKeypad(onKey: _onKey),
                                ),
                                const SizedBox(height: Space.m),
                                FilledButton(
                                  onPressed: _save,
                                  child: Text(
                                    widget.income
                                        ? 'Record income'
                                        : (_isEdit ? 'Save changes' : 'Add expense'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AmountDisplay extends StatelessWidget {
  const _AmountDisplay({required this.value, required this.expression, required this.error, this.color});
  final double? value;
  final String? expression;
  final String? error;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      liveRegion: true,
      label: 'Amount ${formatMoney(value ?? 0)}${expression != null ? ', from $expression' : ''}',
      excludeSemantics: true,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.4,
        child: Column(
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 20),
              child: expression == null
                  ? null
                  : Text('$expression =', style: Styles.small.copyWith(color: c.muted), maxLines: 1),
            ),
            SizedBox(
              height: 60,
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    formatMoney(value ?? 0),
                    style: Styles.display.copyWith(color: value == null ? c.muted : (color ?? c.text)),
                  ),
                ),
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 18),
              child: error == null ? null : Text(error!, style: Styles.small.copyWith(color: c.danger)),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryChips extends StatelessWidget {
  const _CategoryChips({required this.categories, required this.selected, required this.onSelected});
  final List<Category> categories;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      height: 48,
      child: ShaderMask(
        shaderCallback: (rect) => const LinearGradient(
          colors: [Colors.black, Colors.black, Colors.transparent],
          stops: [0, 0.9, 1],
        ).createShader(rect),
        blendMode: BlendMode.dstIn,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.only(right: Space.xl),
          children: [
            for (final cat in categories) ...[
              ChoiceChip(
                showCheckmark: false,
                avatar: Icon(iconForCategory(cat), size: 18, color: cat.id == selected ? c.onAccent : c.text),
                label: Text(cat.name),
                labelStyle: Styles.label.copyWith(color: cat.id == selected ? c.onAccent : c.text),
                selected: cat.id == selected,
                onSelected: (_) => onSelected(cat.id),
              ),
              const SizedBox(width: Space.s),
            ],
            ActionChip(
              avatar: const Icon(Icons.tune_rounded, size: 18),
              label: const Text('Manage'),
              onPressed: () => context.push('/settings/categories'),
            ),
          ],
        ),
      ),
    );
  }
}

class _DateChip extends StatelessWidget {
  const _DateChip({
    required this.date,
    required this.today,
    required this.firstDate,
    required this.onChanged,
  });
  final String date;
  final String today;
  final String firstDate;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: 'Date, ${formatLongDate(date)}. Change date',
      excludeSemantics: true,
      child: Material(
        color: c.surface,
        shape: StadiumBorder(side: BorderSide(color: c.separator)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () async {
            DateTime asLocal(String d) => DateTime.parse(d);
            final picked = await showDatePicker(
              context: context,
              initialDate: asLocal(date),
              firstDate: asLocal(firstDate),
              lastDate: asLocal(today),
              currentDate: asLocal(today),
              helpText: 'Date',
            );
            if (picked != null) {
              onChanged(
                '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}'
                '-${picked.day.toString().padLeft(2, '0')}',
              );
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.l, vertical: 13),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.event_rounded, size: 18, color: c.text),
                const SizedBox(width: 6),
                Text(formatRelativeDate(date, today), style: Styles.label),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
