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
import '../../ui/widgets/icons.dart';
import '../plan/plan_item_sheet.dart';

/// First-run setup: payday → balance → bills → first number.
class SetupFlow extends StatefulWidget {
  const SetupFlow({super.key});

  @override
  State<SetupFlow> createState() => _SetupFlowState();
}

class _SetupFlowState extends State<SetupFlow> {
  int _step = 0;
  String? _payday;
  Frequency? _frequency = Frequency.monthly;
  late final _expected = TextEditingController(
    text: context.storeRead.state.income > 0
        ? formatNumber(context.storeRead.state.income).replaceAll(',', '')
        : '',
  );
  final _balance = TextEditingController();
  final _name = TextEditingController();
  bool _reserve = true;
  bool _tried = false;

  static const _steps = 4;

  @override
  void dispose() {
    _expected.dispose();
    _balance.dispose();
    _name.dispose();
    super.dispose();
  }

  CycleSetup? get _setup {
    final expected = parseMoney(_expected.text);
    final balance = parseMoney(_balance.text);
    if (_payday == null || _frequency == null || expected == null || balance == null) return null;
    return CycleSetup(
      nextPayday: _payday!,
      frequency: _frequency!,
      expectedIncome: expected,
      balance: balance,
      reserveBills: _reserve,
    );
  }

  bool get _stepValid => switch (_step) {
    0 => _payday != null && _frequency != null && (parseMoney(_expected.text) ?? -1) >= 0,
    1 => (parseMoney(_balance.text) ?? -1) >= 0,
    _ => true,
  };

  void _next() {
    setState(() => _tried = true);
    if (!_stepValid) return;
    if (_step < _steps - 1) {
      setState(() {
        _step++;
        _tried = false;
      });
      return;
    }
    final store = context.storeRead;
    store.saveCycle(_setup!);
    if (_name.text.trim().isNotEmpty) store.setName(_name.text);
    context.go('/home');
  }

  void _back() {
    if (_step == 0) {
      context.canPop() ? context.pop() : context.go('/welcome');
    } else {
      setState(() => _step--);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final today = store.today;
    final (title, children) = switch (_step) {
      0 => ('When do you get paid next?', _paydayStep(today)),
      1 => ('What do you have until then?', _balanceStep()),
      2 => ('Your bills before payday', _billsStep(today)),
      _ => ('Your first number', _previewStep(today)),
    };
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: PageFrame(
        title: title,
        eyebrow: 'Step ${_step + 1} of $_steps',
        onBack: _back,
        actions: [
          FilledButton(onPressed: _next, child: Text(_step == _steps - 1 ? 'Start using Obol' : 'Continue')),
        ],
        children: [
          Semantics(
            label: 'Step ${_step + 1} of $_steps',
            child: ProgressBar(value: (_step + 1) / _steps),
          ),
          const SizedBox(height: Space.xl),
          ...children,
        ],
      ),
    );
  }

  List<Widget> _paydayStep(String today) {
    final c = context.colors;
    return [
      DateField(
        label: 'Next payday',
        value: _payday,
        today: today,
        firstDate: addDays(today, 1),
        lastDate: addDays(today, 120),
        errorText: _tried && _payday == null ? 'Choose a date after today.' : null,
        onChanged: (v) => setState(() => _payday = v),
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
      MoneyField(
        label: 'Usual take-home pay',
        controller: _expected,
        helper: 'Used as the starting suggestion each payday. You confirm the real amount then.',
        errorText: _tried && parseMoney(_expected.text) == null ? 'Enter your usual pay (0 is fine).' : null,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: Space.l),
      TextInput(
        label: 'Your first name (optional)',
        controller: _name,
        capitalization: TextCapitalization.words,
        maxLength: 40,
        hint: 'For the greeting on Home',
      ),
      const SizedBox(height: Space.s),
      Text('Everything here can be changed later in Settings.', style: Styles.small.copyWith(color: c.muted)),
    ];
  }

  List<Widget> _balanceStep() {
    final c = context.colors;
    return [
      MoneyField(
        label: 'Money you have until payday',
        controller: _balance,
        autofocus: true,
        helper: 'What’s in your account, M-PESA and wallet now that’s meant to last until payday.',
        errorText: _tried && parseMoney(_balance.text) == null ? 'Enter an amount (0 is fine).' : null,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: Space.xl),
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
          subtitle: Text(
            _reserve ? 'Bills due before payday are set aside first, then the rest is spread over the days.' : 'Turn this off if you’ve already moved bill money elsewhere. Bills are still listed, but not set aside.',
          ),
        ),
      ),
    ];
  }

  List<Widget> _billsStep(String today) {
    final store = context.store;
    final state = store.state;
    final c = context.colors;
    final setup = _setup;
    final preview = setup == null ? null : allowance(configureCycle(state, setup, today), today);
    final items = <PlanItem>[...state.recurring, ...state.debts, ...state.oneOffs];
    return [
      Text(
        'Add anything that has to be paid before your next payday, like rent, internet, school fees or loan repayments.',
        style: Styles.body.copyWith(color: c.muted),
      ),
      const SizedBox(height: Space.l),
      if (preview != null && preview.bills.isNotEmpty) ...[
        SectionHeader(
          'Due before payday',
          trailing: formatMoney(preview.bills.fold(0.0, (n, b) => n + b.amount)),
        ),
        ListGroup(
          children: [
            for (final b in preview.bills)
              RowTile(
                icon: iconForName(b.name),
                title: b.name,
                detail: formatShortDate(b.date),
                amount: b.amount,
              ),
          ],
        ),
        const SizedBox(height: Space.xl),
      ],
      if (items.isNotEmpty) ...[
        SectionHeader('Your plan', trailing: plural(items.length, 'item')),
        ListGroup(
          children: [
            for (final item in items)
              RowTile(
                icon: iconForName(item.name),
                title: item.name.isEmpty ? 'Unnamed' : item.name,
                detail: switch (item) {
                  RecurringExpense(:final dayOfMonth) => describeDay(dayOfMonth),
                  Debt(:final dayOfMonth) => describeDay(dayOfMonth),
                  OneOffCost(:final date) => date == null ? 'No date set' : formatShortDate(date),
                },
                amount: item.amount,
                onTap: () => showPlanItemSheet(context, kind: item.kind, item: item),
              ),
          ],
        ),
        const SizedBox(height: Space.l),
      ],
      Wrap(
        spacing: Space.s,
        runSpacing: Space.s,
        children: [
          for (final kind in DueKind.values)
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: () => showPlanItemSheet(context, kind: kind),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(switch (kind) {
                DueKind.recurring => 'Monthly bill',
                DueKind.oneOff => 'One-off',
                DueKind.debt => 'Loan repayment',
              }),
            ),
        ],
      ),
      const SizedBox(height: Space.l),
      Text('No bills? That’s fine, just continue.', style: Styles.small.copyWith(color: c.muted)),
    ];
  }

  List<Widget> _previewStep(String today) {
    final c = context.colors;
    final setup = _setup!;
    final a = allowance(configureCycle(context.store.state, setup, today), today);
    return [
      ObolCard(
        soft: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Safe to spend today', style: Styles.label),
            const SizedBox(height: Space.s),
            MoneyText(a.safe, color: a.safe < 0 ? c.danger : c.text),
            Text(
              '${plural(a.days, 'day')} until ${formatLongDate(setup.nextPayday)}',
              style: Styles.small.copyWith(color: c.muted),
            ),
          ],
        ),
      ),
      const SizedBox(height: Space.l),
      ValueLine('Money until payday', a.balance),
      ValueLine(setup.reserveBills ? '− Bills set aside' : '− Bills (not set aside)', a.reserved),
      Divider(color: c.separator),
      ValueLine('= Free until payday', a.free, strong: true),
      ValueLine('÷ ${plural(a.days, 'day')}', a.daily, strong: true),
      const SizedBox(height: Space.l),
      if (a.free < 0)
        Text(
          'Your bills are more than the money you have until payday. You can still start, and the amount will show what to catch up on.',
          style: Styles.small.copyWith(color: c.danger),
        )
      else
        Text(
          'Each day you spend less than this, the difference rolls into the days ahead.',
          style: Styles.small.copyWith(color: c.muted),
        ),
    ];
  }
}
