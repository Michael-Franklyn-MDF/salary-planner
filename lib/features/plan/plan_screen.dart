import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/calc.dart';
import '../../domain/format.dart';
import '../../domain/models.dart';
import '../../ui/store_scope.dart';
import '../../ui/theme/tokens.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/icons.dart';
import '../shell.dart';
import 'plan_item_sheet.dart';

class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key});

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  DueKind _kind = DueKind.recurring;

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final state = store.state;
    final cycle = state.cycle;
    final c = context.colors;
    final List<PlanItem> items = switch (_kind) {
      DueKind.recurring => state.recurring,
      DueKind.oneOff => state.oneOffs,
      DueKind.debt => state.debts,
    };
    final total = sumAmounts(items.map((x) => x.amount));
    final undated = items.where(_isUndated).length;

    return SafeArea(
      bottom: false,
      child: Align(
        alignment: context.isWide ? AlignmentDirectional.topStart : AlignmentDirectional.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: Space.content + 80),
          child: ListView(
            padding: context.isWide
                ? const EdgeInsets.fromLTRB(Space.xxl, Space.xl, Space.xxl, 40)
                : const EdgeInsets.fromLTRB(Space.xl, Space.xl, Space.xl, dockClearance),
            children: [
              const PageTitle(eyebrow: 'Plan', title: 'A plan for your pay'),
              const SizedBox(height: Space.xl),
              if (cycle != null)
                ObolCard(
                  soft: true,
                  onTap: () => context.push('/settings/cycle'),
                  child: Row(
                    children: [
                      const IconTile(Icons.payments_rounded),
                      const SizedBox(width: Space.m),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Pay: ${formatMoney(cycle.expectedIncome)} · ${cycle.frequency.label}',
                              style: Styles.bodyStrong,
                            ),
                            Text(
                              'Next payday ${formatShortDate(cycle.nextPayday)}',
                              style: Styles.small.copyWith(color: c.muted),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: c.muted),
                    ],
                  ),
                ),
              const SizedBox(height: Space.xl),
              // Desktop: a compact switch at its own width, like a Mac
              // segmented control; phones keep it full width.
              Align(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: context.isWide ? null : 1,
                child: SizedBox(
                  width: context.isWide ? null : double.infinity,
                  child: SegmentedButton<DueKind>(
                    showSelectedIcon: false,
                    segments: [
                      for (final k in DueKind.values)
                        ButtonSegment(
                          value: k,
                          label: Text(
                            '${_tabLabel(k)} ${_count(state, k)}',
                            maxLines: 1,
                            overflow: TextOverflow.fade,
                          ),
                        ),
                    ],
                    selected: {_kind},
                    onSelectionChanged: (s) => setState(() => _kind = s.first),
                  ),
                ),
              ),
              const SizedBox(height: Space.l),
              Text(
                items.isEmpty
                    ? _emptyHint(_kind)
                    : '${plural(items.length, 'item')} · ${formatMoney(total)}${_kind == DueKind.oneOff ? ' in total' : ' a month'}',
                style: Styles.small.copyWith(color: c.muted),
              ),
              if (undated > 0) ...[
                const SizedBox(height: Space.xs),
                Text(
                  '${plural(undated, 'item')} without a due ${_kind == DueKind.oneOff ? 'date' : 'day'} '
                  '${undated == 1 ? 'isn’t' : 'aren’t'} set aside or shown on the calendar.',
                  style: Styles.small.copyWith(color: c.danger),
                ),
              ],
              const SizedBox(height: Space.m),
              if (items.isNotEmpty)
                ListGroup(
                  children: [
                    for (final item in items)
                      RowTile(
                        icon: iconForName(item.name),
                        title: item.name.isEmpty ? 'Unnamed' : item.name,
                        detail: _detail(item),
                        amount: item.amount,
                        onTap: () => showPlanItemSheet(context, kind: _kind, item: item),
                      ),
                  ],
                ),
              const SizedBox(height: Space.l),
              OutlinedButton.icon(
                onPressed: () => showPlanItemSheet(context, kind: _kind),
                icon: const Icon(Icons.add_rounded),
                label: Text('Add ${kindNoun(_kind)}'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _tabLabel(DueKind k) => switch (k) {
  DueKind.recurring => 'Recurring',
  DueKind.oneOff => 'One-off',
  DueKind.debt => 'Debts',
};

int _count(AppState s, DueKind k) => switch (k) {
  DueKind.recurring => s.recurring.length,
  DueKind.oneOff => s.oneOffs.length,
  DueKind.debt => s.debts.length,
};

String _emptyHint(DueKind k) => switch (k) {
  DueKind.recurring => 'Bills that repeat every month, like rent, internet or school fees.',
  DueKind.oneOff => 'Costs that happen once, like a car service or a wedding contribution.',
  DueKind.debt => 'Monthly repayments for loans, credit cards or SACCO advances.',
};

bool _isUndated(PlanItem item) => switch (item) {
  RecurringExpense(:final dayOfMonth) || Debt(:final dayOfMonth) => dayOfMonth == null,
  OneOffCost(:final date) => date == null,
};

String _detail(PlanItem item) {
  final parts = <String>[
    switch (item) {
      RecurringExpense(:final dayOfMonth) => dayOfMonth == null ? 'Add a due day' : describeDay(dayOfMonth),
      Debt(:final dayOfMonth, :final endDate) => [
        dayOfMonth == null ? 'Add a due day' : describeDay(dayOfMonth),
        if (endDate != null) 'until ${formatShortDate(endDate)}',
      ].join(' '),
      OneOffCost(:final date) => date == null ? 'Add a due date' : formatLongDate(date),
    },
    if (item.note.isNotEmpty) item.note,
  ];
  return parts.join(' · ');
}
