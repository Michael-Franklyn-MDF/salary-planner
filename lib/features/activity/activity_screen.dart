import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/calc.dart';
import '../../domain/format.dart';
import '../../domain/models.dart';
import '../../ui/store_scope.dart';
import '../../ui/theme/tokens.dart';
import '../../ui/widgets/common.dart';
import '../home/home_screen.dart';

/// Everything spent and received, newest first, grouped by day.
class ActivityScreen extends StatelessWidget {
  const ActivityScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final state = store.state;
    final received = state.cycle?.received ?? const <ReceivedIncome>[];
    final days = <String>{for (final x in state.dailySpend) x.date, for (final x in received) x.date}.toList()
      ..sort((a, b) => b.compareTo(a));

    return PageFrame(
      title: 'Activity',
      eyebrow: 'Your money',
      actions: [FilledButton(onPressed: () => context.push('/entry'), child: const Text('Add expense'))],
      children: [
        if (days.isEmpty)
          EmptyState(
            title: 'No activity yet',
            message: 'Expenses you add and income you record will show here, grouped by day.',
            action: OutlinedButton(
              onPressed: () => context.push('/entry?kind=income'),
              child: const Text('Record income'),
            ),
          ),
        for (final day in days) ...[
          _DayGroup(day: day, state: state, received: received.where((x) => x.date == day).toList()),
          const SizedBox(height: Space.xl),
        ],
      ],
    );
  }
}

class _DayGroup extends StatelessWidget {
  const _DayGroup({required this.day, required this.state, required this.received});
  final String day;
  final AppState state;
  final List<ReceivedIncome> received;

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final spends = state.dailySpend.where((x) => x.date == day).toList().reversed.toList();
    final total = sumAmounts(spends.map((x) => x.amount));
    final label = formatRelativeDate(day, store.today);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          label == formatShortDate(day) ? formatLongDate(day) : '$label · ${formatShortDate(day)}',
          trailing: spends.isEmpty ? null : 'Spent ${formatMoney(total)}',
        ),
        ListGroup(
          children: [
            for (final x in received)
              RowTile(
                icon: Icons.south_west_rounded,
                title: x.note.isNotEmpty ? x.note : 'Income received',
                detail: 'Income',
                amount: x.amount,
                amountPrefix: '+ ',
                onTap: () => _showIncome(context, x),
              ),
            for (final x in spends) SpendRow(entry: x, state: state, today: store.today),
          ],
        ),
      ],
    );
  }

  void _showIncome(BuildContext context, ReceivedIncome x) => showObolSheet<void>(
    context,
    title: x.note.isNotEmpty ? x.note : 'Income received',
    eyebrow: 'Income · ${formatLongDate(x.date)}',
    builder: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MoneyText(x.amount),
        const SizedBox(height: Space.s),
        Text('Added to your money until payday.', style: Styles.body.copyWith(color: sheet.colors.muted)),
        const SizedBox(height: Space.xl),
        DangerButton(
          onPressed: () {
            final before = sheet.storeRead.deleteIncome(x.id);
            Navigator.pop(sheet);
            showMessage(context, 'Income deleted', onUndo: () => context.storeRead.restore(before));
          },
          child: const Text('Delete income'),
        ),
      ],
    ),
  );
}
