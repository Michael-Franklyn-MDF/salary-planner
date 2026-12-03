import 'package:material_ui/material_ui.dart';

import '../../domain/dates.dart';
import '../../domain/format.dart';
import '../../domain/ids.dart';
import '../../domain/models.dart';
import '../../ui/store_scope.dart';
import '../../ui/theme/tokens.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/fields.dart';

String kindNoun(DueKind kind) => switch (kind) {
  DueKind.recurring => 'recurring expense',
  DueKind.oneOff => 'one-off expense',
  DueKind.debt => 'debt repayment',
};

String ordinal(int n) {
  if (n >= 11 && n <= 13) return '${n}th';
  return switch (n % 10) {
    1 => '${n}st',
    2 => '${n}nd',
    3 => '${n}rd',
    _ => '${n}th',
  };
}

String describeDay(DayOfMonth? day) => switch (day) {
  null => 'No day set',
  DayOfMonth(isLast: true) => 'Last day of each month',
  DayOfMonth(:final day) => 'The ${ordinal(day!)} of each month',
};

/// Add or edit a plan item in a bottom sheet.
Future<void> showPlanItemSheet(BuildContext context, {required DueKind kind, PlanItem? item}) =>
    showObolSheet<void>(
      context,
      title: '${item == null ? 'Add' : 'Edit'} ${kindNoun(kind)}',
      eyebrow: 'Your plan',
      builder: (_) => _PlanItemForm(kind: kind, item: item, hostContext: context),
    );

class _PlanItemForm extends StatefulWidget {
  const _PlanItemForm({required this.kind, required this.item, required this.hostContext});
  final DueKind kind;
  final PlanItem? item;
  final BuildContext hostContext;

  @override
  State<_PlanItemForm> createState() => _PlanItemFormState();
}

class _PlanItemFormState extends State<_PlanItemForm> {
  late final _name = TextEditingController(text: widget.item?.name ?? '');
  late final _amount = TextEditingController(
    text: widget.item == null ? '' : formatNumber(widget.item!.amount).replaceAll(',', ''),
  );
  late final _note = TextEditingController(text: widget.item?.note ?? '');
  late DayOfMonth? _day = switch (widget.item) {
    RecurringExpense(:final dayOfMonth) || Debt(:final dayOfMonth) => dayOfMonth,
    _ => null,
  };
  late String? _date = switch (widget.item) {
    OneOffCost(:final date) => date,
    _ => null,
  };
  late String? _endDate = switch (widget.item) {
    Debt(:final endDate) => endDate,
    _ => null,
  };
  bool _submitted = false;

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  String? get _nameError => _submitted && _name.text.trim().isEmpty ? 'Add a name.' : null;

  String? get _amountError {
    if (!_submitted) return null;
    final v = parseMoney(_amount.text);
    return v == null || v <= 0 ? 'Enter an amount greater than zero.' : null;
  }

  String? get _dateError =>
      _submitted && widget.kind == DueKind.oneOff && _date == null ? 'Choose a due date.' : null;

  void _save() {
    setState(() => _submitted = true);
    if (_nameError != null || _amountError != null || _dateError != null) return;
    final store = context.storeRead;
    final id = widget.item?.id ?? newId();
    final name = _name.text.trim();
    final amount = parseMoney(_amount.text)!;
    final note = _note.text.trim();
    final item = switch (widget.kind) {
      DueKind.recurring => RecurringExpense(id: id, name: name, amount: amount, dayOfMonth: _day, note: note),
      DueKind.oneOff => OneOffCost(id: id, name: name, amount: amount, date: _date, note: note),
      DueKind.debt => Debt(
        id: id,
        name: name,
        amount: amount,
        dayOfMonth: _day,
        endDate: _endDate,
        note: note,
      ),
    };
    store.savePlanItem(item);
    Navigator.pop(context);
    showMessage(widget.hostContext, widget.item == null ? '$name added to your plan' : '$name updated');
  }

  Future<void> _delete() async {
    final item = widget.item!;
    final ok = await confirmAction(
      context,
      title: 'Delete ${item.name}?',
      message: 'It will no longer be set aside or shown on your calendar.',
      confirmLabel: 'Delete',
    );
    if (!ok || !mounted || !widget.hostContext.mounted) return;
    final before = context.storeRead.deletePlanItem(item);
    Navigator.pop(context);
    showMessage(
      widget.hostContext,
      '${item.name} deleted',
      onUndo: () => widget.hostContext.storeRead.restore(before),
    );
  }

  @override
  Widget build(BuildContext context) {
    final today = context.store.today;
    final monthly = widget.kind != DueKind.oneOff;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextInput(
          label: 'Name',
          controller: _name,
          hint: switch (widget.kind) {
            DueKind.recurring => 'Rent, internet, school bus…',
            DueKind.oneOff => 'Car service, wedding gift…',
            DueKind.debt => 'Loan, credit card, SACCO…',
          },
          autofocus: widget.item == null,
          errorText: _nameError,
        ),
        const SizedBox(height: Space.l),
        MoneyField(
          label: monthly ? 'Amount each month' : 'Amount',
          controller: _amount,
          errorText: _amountError,
          onChanged: (_) {
            if (_submitted) setState(() {});
          },
        ),
        const SizedBox(height: Space.l),
        if (monthly)
          FieldLabel(
            'Due day',
            helper: 'In shorter months, a day past the end falls on the last day.',
            child: DropdownButtonFormField<String>(
              initialValue: _day?.toString() ?? '',
              isExpanded: true,
              menuMaxHeight: 360,
              borderRadius: BorderRadius.circular(context.softRadius),
              items: [
                const DropdownMenuItem(value: '', child: Text('Not set (won’t be set aside)')),
                for (var d = 1; d <= 31; d++) DropdownMenuItem(value: '$d', child: Text(ordinal(d))),
                const DropdownMenuItem(value: 'last', child: Text('Last day of the month')),
              ],
              onChanged: (v) => setState(
                () => _day = switch (v) {
                  null || '' => null,
                  'last' => const DayOfMonth.last(),
                  _ => DayOfMonth.day(int.parse(v)),
                },
              ),
            ),
          )
        else
          DateField(
            label: 'Due date',
            value: _date,
            today: today,
            firstDate: addDays(today, -366 * 2),
            lastDate: addDays(today, 366 * 5),
            errorText: _dateError,
            onChanged: (v) => setState(() => _date = v),
          ),
        if (widget.kind == DueKind.debt) ...[
          const SizedBox(height: Space.l),
          DateField(
            label: 'Last payment (optional)',
            value: _endDate,
            today: today,
            placeholder: 'Until paid off',
            firstDate: addDays(today, -366 * 2),
            lastDate: addDays(today, 366 * 30),
            allowClear: true,
            helper: 'Repayments stop showing after this date.',
            onChanged: (v) => setState(() => _endDate = v),
          ),
        ],
        const SizedBox(height: Space.l),
        TextInput(label: 'Note (optional)', controller: _note, maxLength: 200),
        const SizedBox(height: Space.xl),
        FilledButton(onPressed: _save, child: Text(widget.item == null ? 'Add to plan' : 'Save changes')),
        if (widget.item != null) ...[
          const SizedBox(height: Space.s),
          DangerButton(onPressed: _delete, child: const Text('Delete')),
        ],
      ],
    );
  }
}
