import 'package:material_ui/material_ui.dart';

import '../../domain/format.dart';
import '../../domain/models.dart';
import '../../ui/store_scope.dart';
import '../../ui/theme/tokens.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/icons.dart';
import '../plan/plan_item_sheet.dart';

/// Details of one bill occurrence, with Mark paid / Mark unpaid and Edit.
Future<void> showBillSheet(BuildContext context, Bill bill) => showObolSheet<void>(
  context,
  title: bill.name,
  eyebrow: '${labelForKind(bill.kind)} bill',
  builder: (sheetContext) => _BillDetails(bill: bill, hostContext: context),
);

class _BillDetails extends StatelessWidget {
  const _BillDetails({required this.bill, required this.hostContext});
  final Bill bill;
  final BuildContext hostContext;

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final c = context.colors;
    final paid = store.isPaidBill(bill);
    final overdue = !paid && bill.date.compareTo(store.today) < 0;
    final item = _findItem(store.state, bill);
    final cycle = store.state.cycle;
    final reserved =
        cycle != null && cycle.reserveBills && store.allowanceToday.bills.any((b) => b.key == bill.key);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MoneyText(bill.amount, style: Styles.display),
        const SizedBox(height: Space.l),
        ListGroup(
          children: [
            RowTile(
              icon: Icons.event_rounded,
              title: 'Due',
              detail: '${formatLongDate(bill.date)} · ${formatRelativeDate(bill.date, store.today)}',
            ),
            RowTile(
              icon: paid
                  ? Icons.check_circle_rounded
                  : (overdue ? Icons.error_outline_rounded : Icons.schedule_rounded),
              title: paid ? 'Paid' : (overdue ? 'Overdue' : 'Not paid yet'),
              detail: paid
                  ? 'Recorded as paid.'
                  : reserved
                  ? 'Set aside from your money until payday.'
                  : 'Not set aside from your allowance.',
            ),
            if (item != null && item.note.isNotEmpty)
              RowTile(icon: Icons.notes_rounded, title: 'Note', detail: item.note),
          ],
        ),
        const SizedBox(height: Space.xl),
        if (paid)
          OutlinedButton(
            onPressed: () {
              store.unmarkPaid(bill);
              Navigator.pop(context);
              showMessage(hostContext, '${bill.name} marked as not paid');
            },
            child: const Text('Mark as not paid'),
          )
        else
          FilledButton(
            onPressed: () {
              final before = store.markPaid(bill);
              Navigator.pop(context);
              showMessage(
                hostContext,
                '${bill.name} paid · ${formatMoney(store.allowanceToday.safe)} safe today',
                onUndo: () => store.restore(before),
              );
            },
            child: const Text('Mark as paid'),
          ),
        if (item != null) ...[
          const SizedBox(height: Space.s),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              showPlanItemSheet(hostContext, kind: item.kind, item: item);
            },
            child: Text(
              'Edit ${labelForKind(bill.kind).toLowerCase()} item',
              style: Styles.label.copyWith(color: c.text),
            ),
          ),
        ],
      ],
    );
  }
}

PlanItem? _findItem(AppState state, Bill bill) {
  final Iterable<PlanItem> items = switch (bill.kind) {
    DueKind.recurring => state.recurring,
    DueKind.oneOff => state.oneOffs,
    DueKind.debt => state.debts,
  };
  for (final x in items) {
    if (x.id == bill.id) return x;
  }
  return null;
}

/// A bill row for lists.
class BillRow extends StatelessWidget {
  const BillRow({super.key, required this.bill, required this.today, this.paid = false});
  final Bill bill;
  final String today;
  final bool paid;

  @override
  Widget build(BuildContext context) {
    final overdue = !paid && bill.date.compareTo(today) < 0;
    return RowTile(
      icon: iconForName(bill.name),
      title: bill.name,
      detail: [
        formatRelativeDate(bill.date, today),
        labelForKind(bill.kind),
        if (paid) 'Paid',
        if (overdue) 'Overdue',
      ].join(' · '),
      amount: bill.amount,
      strike: paid,
      amountColor: overdue ? context.colors.danger : null,
      onTap: () => showBillSheet(context, bill),
    );
  }
}
