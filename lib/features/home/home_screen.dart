import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/cycle.dart';
import '../../domain/format.dart';
import '../../domain/models.dart';
import '../../ui/store_scope.dart';
import '../../ui/theme/tokens.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/icons.dart';
import '../bills/bill_sheet.dart';
import '../shell.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final a = store.allowanceToday;
    final name = store.state.cycle?.name ?? '';
    final wide = context.isWide;

    final header = PageTitle(
      eyebrow: formatLongDate(store.today),
      title: name.isEmpty ? 'Hello' : 'Hello, $name',
      trailing: wide
          ? null
          : IconButton.filledTonal(
              tooltip: 'Settings',
              style: IconButton.styleFrom(backgroundColor: context.colors.surface2),
              onPressed: () => context.push('/settings'),
              icon: const Icon(Icons.person_outline_rounded),
            ),
    );

    final summary = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: a.expired
          ? [const _PaydayCard(), const SizedBox(height: Space.l), _LeftoverCard(a: a)]
          : [_AllowanceCard(a: a), const SizedBox(height: Space.l), _FreeLine(a: a)],
    );
    final upcoming = _ComingUp(a: a, today: store.today);
    final todayList = _Today(state: store.state, today: store.today, spent: a.spentToday);

    return SafeArea(
      bottom: false,
      child: wide
          ? SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(Space.xxl, Space.xl, Space.xxl, 40),
              child: Align(
                alignment: AlignmentDirectional.topStart,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1100),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      header,
                      const SizedBox(height: Space.xxl),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              children: [
                                summary,
                                const SizedBox(height: Space.xxl),
                                upcoming,
                              ],
                            ),
                          ),
                          const SizedBox(width: 40),
                          Expanded(child: todayList),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: Space.content),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(Space.xl, Space.xl, Space.xl, dockClearance),
                  children: [
                    header,
                    const SizedBox(height: Space.xl),
                    summary,
                    const SizedBox(height: Space.xxl),
                    upcoming,
                    const SizedBox(height: Space.xxl),
                    todayList,
                  ],
                ),
              ),
            ),
    );
  }
}

class _PaydayCard extends StatelessWidget {
  const _PaydayCard();

  @override
  Widget build(BuildContext context) => ObolCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('It’s payday', style: Styles.headline),
        const SizedBox(height: Space.xs),
        Text(
          'Confirm what you were paid to start your next cycle. Until then, these numbers are from the cycle that just ended.',
          style: Styles.body.copyWith(color: context.colors.muted),
        ),
        const SizedBox(height: Space.l),
        FilledButton(onPressed: () => context.push('/payday'), child: const Text('Start next cycle')),
      ],
    ),
  );
}

/// On payday, before the next cycle starts: what is left, without a daily
/// figure (it would be the whole balance as one day's allowance).
class _LeftoverCard extends StatelessWidget {
  const _LeftoverCard({required this.a});
  final Allowance a;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ObolCard(
      soft: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Left from this cycle', style: Styles.label),
          const SizedBox(height: Space.s),
          MoneyText(a.balance, style: Styles.displaySmall, color: a.balance < 0 ? c.danger : c.text),
          if (a.bills.isNotEmpty)
            Text(
              '${plural(a.bills.length, 'unpaid bill')} (${formatMoney(a.reserved)}) will carry over.',
              style: Styles.small.copyWith(color: c.muted),
            ),
        ],
      ),
    );
  }
}

class _AllowanceCard extends StatelessWidget {
  const _AllowanceCard({required this.a});
  final Allowance a;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final negative = a.safe < 0;
    final message = !negative
        ? null
        : a.free < 0
        ? 'Your bills are more than the money you have until payday. Review your plan or balance.'
        : 'You’re ${formatMoney(-a.safe)} over today’s allowance. Tomorrow’s amount will adjust.';
    return Semantics(
      button: true,
      label:
          'Safe to spend today, ${formatMoney(a.safe)}, of ${formatMoney(a.daily)} daily allowance. '
          '${plural(a.days, 'day')} to payday. Show the calculation.',
      excludeSemantics: true,
      child: ObolCard(
        soft: true,
        onTap: () => showBreakdownSheet(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text('Safe to spend today', style: Styles.label)),
                Icon(Icons.info_outline_rounded, size: 18, color: c.muted),
              ],
            ),
            const SizedBox(height: Space.s),
            MoneyText(a.safe, color: negative ? c.danger : c.text),
            Text('of ${formatMoney(a.daily)} daily allowance', style: Styles.small.copyWith(color: c.muted)),
            const SizedBox(height: Space.m),
            ProgressBar(value: a.daily > 0 ? a.safe / a.daily : 0),
            const SizedBox(height: Space.m),
            Text(
              'Spent ${formatMoney(a.spentToday)} today · ${plural(a.days, 'day')} to payday',
              style: Styles.small.copyWith(color: c.muted),
            ),
            if (message != null) ...[
              const SizedBox(height: Space.s),
              Text(
                message,
                style: Styles.small.copyWith(color: c.danger, fontWeight: FontWeight.w600),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FreeLine extends StatelessWidget {
  const _FreeLine({required this.a});
  final Allowance a;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Free until payday, after bills', style: Styles.small.copyWith(color: c.muted)),
        MoneyText(a.free, style: Styles.displaySmall, color: a.free < 0 ? c.danger : c.text),
        TextButton.icon(
          style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4)),
          onPressed: () => context.push('/entry?kind=income'),
          icon: const Icon(Icons.south_west_rounded, size: 18),
          label: const Text('Record income received'),
        ),
      ],
    );
  }
}

class _ComingUp extends StatelessWidget {
  const _ComingUp({required this.a, required this.today});
  final Allowance a;
  final String today;

  @override
  Widget build(BuildContext context) {
    final shown = a.bills.take(3).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          'Coming up',
          trailing: a.bills.isEmpty
              ? 'Nothing due before payday'
              : '${formatMoney(a.reserved)} ${a.reserved > 0 ? 'set aside' : 'due'}',
        ),
        ListGroup(
          empty: Text(
            'No bills before payday. Add rent, loans and other commitments in Plan so they’re set aside first.',
            style: Styles.body.copyWith(color: context.colors.muted),
          ),
          children: [for (final b in shown) BillRow(bill: b, today: today)],
        ),
        if (a.bills.length > shown.length)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () => context.go('/calendar'),
              child: Text('See all ${a.bills.length} bills in Calendar'),
            ),
          ),
      ],
    );
  }
}

class _Today extends StatelessWidget {
  const _Today({required this.state, required this.today, required this.spent});
  final AppState state;
  final String today;
  final double spent;

  @override
  Widget build(BuildContext context) {
    final entries = state.dailySpend.where((x) => x.date == today).toList().reversed.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader('Today', trailing: 'Spent ${formatMoney(spent)}'),
        if (entries.isEmpty)
          EmptyState(
            title: 'Nothing spent yet today',
            message: 'Record purchases as you go and your allowance stays accurate.',
            action: OutlinedButton(
              onPressed: () => context.push('/entry'),
              child: const Text('Add an expense'),
            ),
          )
        else
          ListGroup(
            children: [for (final x in entries) SpendRow(entry: x, state: state, today: today)],
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            onPressed: () => context.push('/activity'),
            child: const Text('View all activity'),
          ),
        ),
      ],
    );
  }
}

class SpendRow extends StatelessWidget {
  const SpendRow({
    super.key,
    required this.entry,
    required this.state,
    required this.today,
    this.showDate = false,
  });
  final DailySpend entry;
  final AppState state;
  final String today;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final category = state.categoryFor(entry.category);
    return RowTile(
      icon: iconForCategory(category),
      title: entry.note.isNotEmpty ? entry.note : category.name,
      detail: [if (showDate) formatRelativeDate(entry.date, today), category.name].join(' · '),
      amount: entry.amount,
      onTap: () => context.push('/entry?id=${Uri.encodeQueryComponent(entry.id)}'),
    );
  }
}

/// How "safe to spend today" is worked out.
Future<void> showBreakdownSheet(BuildContext context) => showObolSheet<void>(
  context,
  title: 'How today’s amount is worked out',
  eyebrow: 'Your allowance',
  builder: (sheetContext) {
    final store = sheetContext.store;
    final a = store.allowanceToday;
    final cycle = store.state.cycle!;
    final c = sheetContext.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ValueLine('Money until payday', a.balance),
        ValueLine(cycle.reserveBills ? '− Bills set aside' : '− Bills (already excluded)', a.reserved),
        Divider(color: c.separator),
        ValueLine('= Free until payday', a.free, strong: true),
        ValueLine('÷ ${plural(a.days, 'day')} to ${formatShortDate(cycle.nextPayday)}', a.daily),
        ValueLine('− Spent today', a.spentToday),
        Divider(color: c.separator),
        ValueLine('= Safe to spend today', a.safe, strong: true, color: a.safe < 0 ? c.danger : null),
        const SizedBox(height: Space.l),
        Text(
          'This is a pay-cycle balance, not your bank balance. Each morning the daily amount is worked out again '
          'from what’s left, so money you don’t spend rolls into the days ahead.',
          style: Styles.small.copyWith(color: c.muted),
        ),
        const SizedBox(height: Space.xl),
        OutlinedButton(
          onPressed: () {
            Navigator.pop(sheetContext);
            context.push('/settings/cycle');
          },
          child: const Text('Edit payday or balance'),
        ),
      ],
    );
  },
);
