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

/// Calculator keypad: an operator row and a 3×4 number grid.
/// Key height adapts so the whole entry screen fits on small phones.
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

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      const gap = Space.s;
      final rows = showOperators ? 5 : 4;
      final available = constraints.maxHeight.isFinite ? constraints.maxHeight : 400;
      final keyHeight = ((available - gap * (rows - 1)) / rows).clamp(40.0, 60.0);
      return Column(
        mainAxisAlignment: MainAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showOperators) ...[
            Row(
              children: [
                for (final (i, op) in [plus, minus, times, divide].indexed) ...[
                  if (i > 0) const SizedBox(width: gap),
                  Expanded(
                    child: _Key(label: op, height: keyHeight - 6, soft: true, onTap: () => onKey(op)),
                  ),
                ],
              ],
            ),
            const SizedBox(height: gap),
          ],
          for (final (r, row) in _rows.indexed) ...[
            if (r > 0) const SizedBox(height: gap),
            Row(
              children: [
                for (final (i, k) in row.indexed) ...[
                  if (i > 0) const SizedBox(width: gap),
                  Expanded(
                    child: _Key(
                      label: k,
                      height: keyHeight,
                      onTap: () => onKey(k),
                      onLongPress: k == '⌫' ? () => onKey('C') : null,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      );
    },
  );
}

class _Key extends StatelessWidget {
  const _Key({
    required this.label,
    required this.height,
    required this.onTap,
    this.onLongPress,
    this.soft = false,
  });
  final String label;
  final double height;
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
        borderRadius: BorderRadius.circular(Radii.soft),
        child: InkWell(
          borderRadius: BorderRadius.circular(Radii.soft),
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          onLongPress: onLongPress,
          child: SizedBox(
            height: height,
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
      ),
    );
  }
}
