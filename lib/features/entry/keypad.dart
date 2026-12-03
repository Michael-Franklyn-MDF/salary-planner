import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../ui/theme/tokens.dart';

const plus = '+';
const minus = '−';
const times = '×';
const divide = '÷';
const _operators = {plus, minus, times, divide};

/// Applies one key press to an amount expression such as `500+2×350`.
/// Allows at most 2 decimals per number and one operator in a row.
String applyKey(String expression, String key) {
  const maxLength = 32;
  if (key == '⌫') return expression.isEmpty ? expression : expression.substring(0, expression.length - 1);
  if (key == 'C') return '';
  if (expression.length >= maxLength) return expression;

  final lastNumber = RegExp(r'[0-9.]*$').firstMatch(expression)!.group(0)!;
  final last = expression.isEmpty ? '' : expression[expression.length - 1];

  if (_operators.contains(key)) {
    if (expression.isEmpty) return expression;
    if (_operators.contains(last)) return expression.substring(0, expression.length - 1) + key;
    if (last == '.') return '${expression.substring(0, expression.length - 1)}$key';
    return expression + key;
  }
  if (key == '.') {
    if (lastNumber.contains('.')) return expression;
    return expression + (lastNumber.isEmpty ? '0.' : '.');
  }
  // Digit.
  final dot = lastNumber.indexOf('.');
  if (dot >= 0 && lastNumber.length - dot > 2) return expression;
  if (lastNumber == '0') return expression.substring(0, expression.length - 1) + key;
  if (lastNumber.replaceAll('.', '').length >= 12) return expression;
  return expression + key;
}

String? keyForEvent(KeyEvent event) {
  if (event is! KeyDownEvent && event is! KeyRepeatEvent) return null;
  final k = event.logicalKey;
  if (k == LogicalKeyboardKey.backspace) return '⌫';
  if (k == LogicalKeyboardKey.escape) return null;
  final c = event.character;
  if (c == null) return null;
  if (RegExp(r'^[0-9]$').hasMatch(c)) return c;
  return switch (c) {
    '.' || ',' => '.',
    '+' => plus,
    '-' => minus,
    '*' || 'x' => times,
    '/' => divide,
    _ => null,
  };
}

/// Calculator keypad: an operator row and a 3×4 number grid. Rows share
/// the height they are given, so keys grow on tall screens and shrink (to a
/// usable minimum set by the parent) on small ones.
class AmountKeypad extends StatelessWidget {
  const AmountKeypad({super.key, required this.onKey, this.showOperators = true});
  final ValueChanged<String> onKey;
  final bool showOperators;

  static const _rows = [
    ['1', '2', '3'],
    ['4', '5', '6'],
    ['7', '8', '9'],
    ['.', '0', '⌫'],
  ];

  Widget _row(List<Widget> keys) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, key) in keys.indexed) ...[
        if (i > 0) const SizedBox(width: Space.s),
        Expanded(child: key),
      ],
    ],
  );

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.4,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showOperators) ...[
          Expanded(
            flex: 4,
            child: _row([
              for (final op in [plus, minus, times, divide])
                _Key(label: op, soft: true, onTap: () => onKey(op)),
            ]),
          ),
          const SizedBox(height: Space.s),
        ],
        for (final (r, row) in _rows.indexed) ...[
          if (r > 0) const SizedBox(height: Space.s),
          Expanded(
            flex: 5,
            child: _row([
              for (final k in row)
                _Key(label: k, onTap: () => onKey(k), onLongPress: k == '⌫' ? () => onKey('C') : null),
            ]),
          ),
        ],
      ],
    ),
  );
}

class _Key extends StatelessWidget {
  const _Key({required this.label, required this.onTap, this.onLongPress, this.soft = false});
  final String label;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool soft;

  String get _semantic => switch (label) {
    '⌫' => 'Delete. Long press to clear',
    '.' => 'Decimal point',
    plus => 'Plus',
    minus => 'Minus',
    times => 'Times',
    divide => 'Divided by',
    _ => label,
  };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: _semantic,
      excludeSemantics: true,
      child: Material(
        color: soft ? c.surface2 : c.surface,
        borderRadius: BorderRadius.circular(context.softRadius),
        child: InkWell(
          borderRadius: BorderRadius.circular(context.softRadius),
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          onLongPress: onLongPress,
          child: Center(
            child: label == '⌫'
                ? Icon(Icons.backspace_outlined, color: c.text)
                : Text(
                    label,
                    style: Styles.key.copyWith(fontSize: soft ? 22 : 26, color: c.text),
                  ),
          ),
        ),
      ),
    );
  }
}
