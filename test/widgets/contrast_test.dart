import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:obol/ui/theme/tokens.dart';

double _luminance(Color c) {
  double channel(double v) => v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
}

double contrast(Color a, Color b) {
  final la = _luminance(a), lb = _luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  for (final (name, c) in [('light', ObolColors.light), ('dark', ObolColors.dark)]) {
    test('$name theme text pairs meet WCAG AA (4.5:1)', () {
      final pairs = {
        'text/bg': (c.text, c.bg),
        'text/surface': (c.text, c.surface),
        'text/surface2': (c.text, c.surface2),
        'muted/bg': (c.muted, c.bg),
        'muted/surface': (c.muted, c.surface),
        'muted/surface2': (c.muted, c.surface2),
        'onAccent/accent': (c.onAccent, c.accent),
        'danger/bg': (c.danger, c.bg),
        'danger/surface': (c.danger, c.surface),
        'danger/surface2': (c.danger, c.surface2),
        'bg/danger (danger button)': (c.bg, c.danger),
        'onDock/dock': (c.onDock, c.dock),
        'onActive/active': (c.onActive, c.active),
      };
      for (final MapEntry(:key, value: (fg, bg)) in pairs.entries) {
        expect(
          contrast(fg, bg),
          greaterThanOrEqualTo(4.5),
          reason: '$name $key = ${contrast(fg, bg).toStringAsFixed(2)}',
        );
      }
    });
  }
}
