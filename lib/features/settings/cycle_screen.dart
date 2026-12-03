import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/cycle.dart';
import '../../domain/dates.dart';
import '../../domain/format.dart';
import '../../domain/models.dart';
import '../../ui/store_scope.dart';
import '../../ui/theme/tokens.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/fields.dart';

/// Edit payday, frequency, usual pay, today's balance and bill reserving
/// without restarting the cycle.
class CycleScreen extends StatefulWidget {
  const CycleScreen({super.key});

  @override
  State<CycleScreen> createState() => _CycleScreenState();
}

class _CycleScreenState extends State<CycleScreen> {
  late final PayCycle _cycle = context.storeRead.state.cycle!;
  late String _payday = _cycle.nextPayday;
  late Frequency _frequency = _cycle.frequency;
  late bool _reserve = _cycle.reserveBills;
  late final _expected = TextEditingController(text: formatNumber(_cycle.expectedIncome).replaceAll(',', ''));
  late final _balance = TextEditingController(
    text: formatNumber(context.storeRead.allowanceToday.balance).replaceAll(',', ''),
  );
  String? _error;

  @override
  void dispose() {
    _expected.dispose();
    _balance.dispose();
    super.dispose();
  }

  void _save() {
    final expected = parseMoney(_expected.text);
    final balance = parseMoney(_balance.text);
    if (expected == null || balance == null) {
      setState(() => _error = 'Enter both amounts.');
      return;
    }
    try {
      context.storeRead.saveCycle(
        CycleSetup(
          nextPayday: _payday,
          frequency: _frequency,
          expectedIncome: expected,
          balance: balance,
          reserveBills: _reserve,
        ),
      );
      showMessage(context, 'Pay cycle updated');
      context.pop();
    } on CycleException catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final c = context.colors;
    final today = store.today;
    return PageFrame(
      title: 'Pay cycle',
      eyebrow: 'Settings',
      actions: [
        FilledButton(onPressed: _save, child: const Text('Save')),
        TextButton(
          onPressed: () => context.push('/payday'),
          child: const Text('I’ve been paid: start next cycle'),
        ),
      ],
      children: [
        DateField(
          label: 'Next payday',
          value: _payday,
          today: today,
          firstDate: addDays(today, 1),
          lastDate: addDays(today, 120),
          onChanged: (v) => setState(() => _payday = v ?? _payday),
        ),
        const SizedBox(height: Space.xl),
        Text('How often are you paid?', style: Styles.label),
        const SizedBox(height: Space.s),
        ChoiceList<Frequency>(
          value: _frequency,
          options: [for (final f in Frequency.values) (f, f.label, null)],
          onChanged: (f) => setState(() => _frequency = f),
        ),
        const SizedBox(height: Space.l),
        MoneyField(label: 'Usual take-home pay', controller: _expected),
        const SizedBox(height: Space.l),
        MoneyField(
          label: 'Money until payday, right now',
          controller: _balance,
          helper: 'Correct this if it has drifted from what you actually have. Today’s spending is already included.',
          errorText: _error,
        ),
        const SizedBox(height: Space.l),
        Material(
          color: c.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(context.softRadius),
            side: BorderSide(color: c.separator),
          ),
          clipBehavior: Clip.antiAlias,
          child: SwitchListTile(
            value: _reserve,
            onChanged: (v) => setState(() => _reserve = v),
            title: Text('Bills come out of this money', style: Styles.bodyStrong),
            subtitle: const Text('Set bills due before payday aside before working out the daily amount.'),
          ),
        ),
        const SizedBox(height: Space.l),
        Text(
          'This cycle started on ${formatLongDate(_cycle.start)}.',
          style: Styles.small.copyWith(color: c.muted),
        ),
      ],
    );
  }
}
