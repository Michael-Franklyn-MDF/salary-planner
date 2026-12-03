import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/calc.dart';
import '../../domain/calendar.dart';
import '../../domain/dates.dart';
import '../../domain/format.dart';
import '../../domain/models.dart';
import '../../ui/store_scope.dart';
import '../../ui/theme/tokens.dart';
import '../../ui/widgets/common.dart';
import '../bills/bill_sheet.dart';
import '../home/home_screen.dart';
import '../shell.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late String _selected = context.storeRead.today;
  late int _year = int.parse(_selected.substring(0, 4));
  late int _month = int.parse(_selected.substring(5, 7));

  void _shiftMonth(int delta) => setState(() {
    final d = DateTime.utc(_year, _month + delta);
    _year = d.year;
    _month = d.month;
  });

  void _goToday() => setState(() {
    _selected = context.storeRead.today;
    _year = int.parse(_selected.substring(0, 4));
    _month = int.parse(_selected.substring(5, 7));
  });

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final wide = context.isWide;
    final grid = _MonthGrid(
      year: _year,
      month: _month,
      selected: _selected,
      onSelect: (d) => setState(() => _selected = d),
      onShift: _shiftMonth,
      onToday: _goToday,
    );
    final agenda = _Agenda(date: _selected, state: store.state, today: store.today);

    return SafeArea(
      bottom: false,
      child: wide
          ? SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(40, 32, 40, 40),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1100),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const PageTitle(eyebrow: 'Your month', title: 'Calendar'),
                      const SizedBox(height: Space.xxl),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 5, child: grid),
                          const SizedBox(width: 40),
                          Expanded(flex: 4, child: agenda),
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
                    const PageTitle(eyebrow: 'Your month', title: 'Calendar'),
                    const SizedBox(height: Space.xl),
                    grid,
                    const SizedBox(height: Space.xl),
                    agenda,
                  ],
                ),
              ),
            ),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.year,
    required this.month,
    required this.selected,
    required this.onSelect,
    required this.onShift,
    required this.onToday,
  });

  final int year;
  final int month;
  final String selected;
  final ValueChanged<String> onSelect;
  final ValueChanged<int> onShift;
  final VoidCallback onToday;

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final state = store.state;
    final c = context.colors;
    final first = formatDateKey(year, month, 1);
    final last = lastDayOfMonth(year, month);
    final offset = mondayIndex(first);
    final count = daysInMonth(year, month);
    final due = dueItemsForRange(state, first, last);
    final spentDays = {for (final x in state.dailySpend) x.date};
    final payday = state.cycle?.nextPayday;
    final inThisMonth = store.today.startsWith(first.substring(0, 7));

    return Container(
      padding: const EdgeInsets.all(Space.m),
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(Radii.card)),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Previous month',
                onPressed: () => onShift(-1),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(formatMonthYear(first), textAlign: TextAlign.center, style: Styles.headline),
                ),
              ),
              if (!inThisMonth || selected != store.today)
                IconButton(tooltip: 'Go to today', onPressed: onToday, icon: const Icon(Icons.today_rounded)),
              IconButton(
                tooltip: 'Next month',
                onPressed: () => onShift(1),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          const SizedBox(height: Space.s),
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: ExcludeSemantics(
                    child: Text(
                      weekdayShort(i).substring(0, 2),
                      textAlign: TextAlign.center,
                      style: Styles.small.copyWith(color: c.muted),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: Space.s),
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: GridView.count(
              crossAxisCount: 7,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 4,
              childAspectRatio: 0.92,
              children: [
                for (var i = 0; i < offset; i++) const SizedBox.shrink(),
                for (var d = 1; d <= count; d++)
                  _DayCell(
                    date: formatDateKey(year, month, d),
                    selected: formatDateKey(year, month, d) == selected,
                    today: formatDateKey(year, month, d) == store.today,
                    payday: formatDateKey(year, month, d) == payday,
                    hasUnpaid: due.any(
                      (x) =>
                          x.date == formatDateKey(year, month, d) &&
                          !isPaid(state, x.kind, x.item.id, x.date),
                    ),
                    hasPaid: due.any(
                      (x) =>
                          x.date == formatDateKey(year, month, d) && isPaid(state, x.kind, x.item.id, x.date),
                    ),
                    hasSpend: spentDays.contains(formatDateKey(year, month, d)),
                    onTap: onSelect,
                  ),
              ],
            ),
          ),
          const SizedBox(height: Space.s),
          ExcludeSemantics(
            child: Wrap(
              spacing: Space.l,
              runSpacing: Space.xs,
              alignment: WrapAlignment.center,
              children: [
                _Legend(color: c.text, label: 'Bill due', square: true),
                _Legend(color: c.muted, label: 'Spending'),
                if (payday != null) _Legend(color: c.text, label: 'Payday', ring: true),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label, this.square = false, this.ring = false});
  final Color color;
  final String label;
  final bool square;
  final bool ring;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: ring ? 10 : 6,
        height: ring ? 10 : 6,
        decoration: BoxDecoration(
          color: ring ? null : color,
          border: ring ? Border.all(color: color, width: 1.5) : null,
          borderRadius: BorderRadius.circular(square ? 1.5 : 5),
        ),
      ),
      const SizedBox(width: 6),
      Text(label, style: Styles.small.copyWith(color: context.colors.muted)),
    ],
  );
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.date,
    required this.selected,
    required this.today,
    required this.payday,
    required this.hasUnpaid,
    required this.hasPaid,
    required this.hasSpend,
    required this.onTap,
  });

  final String date;
  final bool selected;
  final bool today;
  final bool payday;
  final bool hasUnpaid;
  final bool hasPaid;
  final bool hasSpend;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = selected ? c.onAccent : c.text;
    final day = int.parse(date.substring(8));
    final notes = [
      if (today) 'today',
      if (payday) 'payday',
      if (hasUnpaid) 'bill due',
      if (hasPaid && !hasUnpaid) 'bills paid',
      if (hasSpend) 'spending recorded',
    ];
    return Semantics(
      button: true,
      selected: selected,
      label: '${formatLongDate(date)}${notes.isEmpty ? '' : ', ${notes.join(', ')}'}',
      excludeSemantics: true,
      child: Material(
        color: selected ? c.accent : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.soft),
          side: today && !selected ? BorderSide(color: c.accent) : BorderSide.none,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(Radii.soft),
          onTap: () => onTap(date),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: payday
                      ? BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: fg, width: 1.5),
                        )
                      : null,
                  child: Text(
                    '$day',
                    style: Styles.bodyStrong.copyWith(
                      color: fg,
                      fontWeight: today ? FontWeight.w700 : FontWeight.w500,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                SizedBox(
                  height: 6,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (hasUnpaid) _dot(fg, square: true),
                      if (!hasUnpaid && hasPaid) _dot(fg.withValues(alpha: 0.45), square: true),
                      if (hasSpend) _dot(selected ? fg.withValues(alpha: 0.7) : c.muted),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _dot(Color color, {bool square = false}) => Container(
    width: 5,
    height: 5,
    margin: const EdgeInsets.symmetric(horizontal: 1.5),
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(square ? 1.5 : 3)),
  );
}

class _Agenda extends StatelessWidget {
  const _Agenda({required this.date, required this.state, required this.today});
  final String date;
  final AppState state;
  final String today;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final due = dueItemsForDate(state, date);
    final spends = state.dailySpend.where((x) => x.date == date).toList().reversed.toList();
    final spent = sumAmounts(spends.map((x) => x.amount));
    final isPayday = state.cycle?.nextPayday == date;
    final label = formatRelativeDate(date, today);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          liveRegion: true,
          child: Text(
            label == formatShortDate(date) ? formatLongDate(date) : '$label · ${formatLongDate(date)}',
            style: Styles.headline,
          ),
        ),
        if (isPayday) ...[
          const SizedBox(height: Space.s),
          ObolCard(
            soft: true,
            child: Row(
              children: [
                const IconTile(Icons.payments_rounded),
                const SizedBox(width: Space.m),
                Expanded(
                  child: Text(
                    'Payday · ${formatMoney(state.cycle!.expectedIncome)} expected',
                    style: Styles.bodyStrong,
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: Space.l),
        SectionHeader(
          'Due',
          trailing: due.isEmpty ? null : formatMoney(sumAmounts(due.map((x) => x.item.amount))),
        ),
        ListGroup(
          empty: Text('Nothing due on this day.', style: Styles.body.copyWith(color: c.muted)),
          children: [
            for (final x in due)
              BillRow(bill: x.toBill(), today: today, paid: isPaid(state, x.kind, x.item.id, x.date)),
          ],
        ),
        const SizedBox(height: Space.xl),
        SectionHeader('Spent', trailing: spends.isEmpty ? null : formatMoney(spent)),
        ListGroup(
          empty: Text(
            date.compareTo(today) > 0 ? 'This day is still ahead.' : 'No spending recorded.',
            style: Styles.body.copyWith(color: c.muted),
          ),
          children: [for (final x in spends) SpendRow(entry: x, state: state, today: today)],
        ),
        if (state.recurring.isEmpty && state.debts.isEmpty && state.oneOffs.isEmpty) ...[
          const SizedBox(height: Space.xl),
          EmptyState(
            title: 'No dated items yet',
            message: 'Add bills and repayments with a due day in Plan and they’ll appear on these dates.',
            action: OutlinedButton(onPressed: () => context.go('/plan'), child: const Text('Open Plan')),
          ),
        ],
      ],
    );
  }
}
