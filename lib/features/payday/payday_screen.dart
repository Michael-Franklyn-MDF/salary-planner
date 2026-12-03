import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/cycle.dart';
import '../../domain/format.dart';
import '../../domain/money.dart';
import '../../ui/store_scope.dart';
import '../../ui/theme/tokens.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/fields.dart';

/// Payday: confirm the income received and start the next cycle.
class PaydayScreen extends StatefulWidget {
  const PaydayScreen({super.key});

  @override
  State<PaydayScreen> createState() => _PaydayScreenState();
}

class _PaydayScreenState extends State<PaydayScreen> {
  late final _received = TextEditingController(
    text: formatNumber(context.storeRead.state.cycle?.expectedIncome ?? 0).replaceAll(',', ''),
  );
  String? _error;

  @override
  void dispose() {
    _received.dispose();
    super.dispose();
  }

  void _confirm() {
    final amount = parseMoney(_received.text);
    if (amount == null || amount < 0) {
      setState(() => _error = 'Enter the income you actually received (0 is fine).');
      return;
    }
    final store = context.storeRead;
    try {
      final before = store.startNextCycle(amount);
      final messenger = ScaffoldMessenger.of(context);
      context.go('/home');
      messenger.showSnackBar(
        SnackBar(
          content: Text('New cycle started · ${formatMoney(store.allowanceToday.safe)} safe today'),
          duration: const Duration(seconds: 6),
          action: SnackBarAction(label: 'Undo', onPressed: () => store.restore(before)),
        ),
      );
    } on CycleException catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final cycle = store.state.cycle!;
    final a = store.allowanceToday;
    final c = context.colors;
    final received = parseMoney(_received.text) ?? 0;
    var next = nextPayday(cycle.nextPayday, cycle.frequency);
    while (next.compareTo(store.today) <= 0) {
      next = nextPayday(next, cycle.frequency);
    }
    final early = !a.expired;

    return PageFrame(
      eyebrow: 'New pay cycle',
      title: early ? 'Start your next cycle early?' : 'It’s payday',
      actions: [
        FilledButton(onPressed: _confirm, child: const Text('Start next cycle')),
        TextButton(onPressed: () => context.pop(), child: const Text('Not yet')),
      ],
      children: [
        if (early)
          Text(
            'Payday is set for ${formatLongDate(cycle.nextPayday)}. Start now if you were paid early.',
            style: Styles.body.copyWith(color: c.muted),
          ),
        if (early) const SizedBox(height: Space.l),
        MoneyField(
          label: 'Income you received',
          controller: _received,
          autofocus: true,
          errorText: _error,
          helper: 'Your usual pay is ${formatMoney(cycle.expectedIncome)}. Enter what actually arrived.',
          onChanged: (_) => setState(() => _error = null),
        ),
        const SizedBox(height: Space.xl),
        SectionHeader('Your next cycle'),
        ObolCard(
          child: Column(
            children: [
              ValueLine('Left from this cycle', a.balance),
              ValueLine('+ Income received', received),
              Divider(color: c.separator),
              ValueLine(
                '= Money until ${formatShortDate(next)}',
                roundMoney(a.balance + received),
                strong: true,
              ),
              if (a.bills.isNotEmpty)
                ValueLine(
                  'Unpaid bills carried over (${a.bills.length})',
                  a.bills.fold(0.0, (n, b) => n + b.amount),
                ),
            ],
          ),
        ),
        const SizedBox(height: Space.m),
        Text(
          'Next payday: ${formatLongDate(next)} (${cycle.frequency.label.toLowerCase()}). '
          'You can change it afterwards in Settings → Pay cycle.',
          style: Styles.small.copyWith(color: c.muted),
        ),
      ],
    );
  }
}
