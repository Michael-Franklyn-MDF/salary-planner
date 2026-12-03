import 'models.dart';
import 'money.dart';

/// Monthly totals from the v2 app (income minus commitments minus spending).
final class Summary {
  const Summary({
    required this.recurringTotal,
    required this.oneOffTotal,
    required this.debtTotal,
    required this.outflow,
    required this.income,
    required this.remaining,
    required this.spentThisMonth,
    required this.remainingToSpend,
  });

  final double recurringTotal;
  final double oneOffTotal;
  final double debtTotal;
  final double outflow;
  final double income;
  final double remaining;
  final double spentThisMonth;
  final double remainingToSpend;

  Map<String, double> toJson() => {
    'recurringTotal': recurringTotal,
    'oneOffTotal': oneOffTotal,
    'debtTotal': debtTotal,
    'outflow': outflow,
    'income': income,
    'remaining': remaining,
    'spentThisMonth': spentThisMonth,
    'remainingToSpend': remainingToSpend,
  };
}

double sumAmounts(Iterable<double> amounts) =>
    roundMoney(amounts.fold(0.0, (total, a) => total + safeAmount(a)));

Summary calculateSummary(AppState state, String today) {
  final recurringTotal = sumAmounts(state.recurring.map((x) => x.amount));
  final oneOffTotal = sumAmounts(state.oneOffs.map((x) => x.amount));
  final debtTotal = sumAmounts(state.debts.map((x) => x.amount));
  final income = roundMoney(safeAmount(state.income));
  final outflow = roundMoney(recurringTotal + oneOffTotal + debtTotal);
  final month = today.substring(0, 7);
  final spentThisMonth = sumAmounts(
    state.dailySpend.where((e) => e.date.startsWith(month)).map((e) => e.amount),
  );
  final remaining = roundMoney(income - outflow);
  return Summary(
    recurringTotal: recurringTotal,
    oneOffTotal: oneOffTotal,
    debtTotal: debtTotal,
    outflow: outflow,
    income: income,
    remaining: remaining,
    spentThisMonth: spentThisMonth,
    remainingToSpend: roundMoney(remaining - spentThisMonth),
  );
}
