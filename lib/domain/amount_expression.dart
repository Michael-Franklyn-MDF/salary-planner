import 'money.dart';

final _valid = RegExp(r'^\d*\.?\d+(?:[+*/-]\d*\.?\d+)*$');
final _token = RegExp(r'\d*\.?\d+|[+*/-]');

/// Evaluates a simple sum such as `500 + 2 × 350` without executing code.
/// Returns `null` for incomplete or invalid input, or a non-finite or huge result.
double? evaluateAmount(String value) {
  final clean = value
      .replaceAll('×', '*')
      .replaceAll('÷', '/')
      .replaceAll('−', '-')
      .replaceAll(RegExp(r'\s'), '');
  if (!_valid.hasMatch(clean)) return null;

  final parts = [for (final m in _token.allMatches(clean)) m.group(0)!];
  final terms = <double>[double.parse(parts[0])];
  final signs = <String>[];
  for (var i = 1; i < parts.length; i += 2) {
    final op = parts[i];
    final n = double.parse(parts[i + 1]);
    if (op == '*') {
      terms[terms.length - 1] = terms.last * n;
    } else if (op == '/') {
      terms[terms.length - 1] = terms.last / n;
    } else {
      signs.add(op);
      terms.add(n);
    }
  }
  var result = terms.first;
  for (var i = 1; i < terms.length; i++) {
    result = signs[i - 1] == '+' ? result + terms[i] : result - terms[i];
  }
  return result.isFinite && result.abs() <= 1e12 ? roundMoney(result) : null;
}

/// True when [value] ends with an operator (the sum is still being typed).
bool isIncompleteExpression(String value) => RegExp(r'[+\-−*/×÷]\s*$').hasMatch(value);
