// Renders the Obol app icon at every size the platforms need.
// Run: flutter test tool/render_icons_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const navy = Color(0xFF102C46);
const paper = Color(0xFFF2F5F7);
const mist = Color(0xFFC2D8E9);

/// A coin (an obol) on navy: light face, navy inner ring and a short bar,
/// like a day's mark. [scale] is the coin size relative to the canvas.
void paintIcon(
  Canvas canvas,
  double size, {
  required bool background,
  double scale = 1,
  bool rounded = false,
}) {
  final rect = Offset.zero & Size(size, size);
  if (background) {
    final paint = Paint()..color = navy;
    if (rounded) {
      canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(size * 0.22)), paint);
    } else {
      canvas.drawRect(rect, paint);
    }
  }
  final c = rect.center;
  final r = size * 0.30 * scale;
  canvas.drawCircle(c, r, Paint()..color = paper);
  canvas.drawCircle(
    c,
    r * 0.68,
    Paint()
      ..color = navy
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.13,
  );
  canvas.drawCircle(c, r * 0.48, Paint()..color = mist);
}

Future<void> write(
  String path,
  int px, {
  bool background = true,
  double scale = 1,
  bool rounded = false,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  paintIcon(canvas, px.toDouble(), background: background, scale: scale, rounded: rounded);
  final image = await recorder.endRecording().toImage(px, px);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(bytes!.buffer.asUint8List());
}

void main() {
  test('icons', () async {
    // Web
    await write('web/favicon.png', 32, rounded: true);
    await write('web/icons/Icon-192.png', 192, rounded: true);
    await write('web/icons/Icon-512.png', 512, rounded: true);
    await write('web/icons/Icon-maskable-192.png', 192, scale: 0.85);
    await write('web/icons/Icon-maskable-512.png', 512, scale: 0.85);
    // Android legacy launcher (48dp) and adaptive foreground (108dp, coin in the 66dp safe zone).
    const densities = {'mdpi': 1.0, 'hdpi': 1.5, 'xhdpi': 2.0, 'xxhdpi': 3.0, 'xxxhdpi': 4.0};
    for (final MapEntry(key: d, value: f) in densities.entries) {
      await write('android/app/src/main/res/mipmap-$d/ic_launcher.png', (48 * f).round(), rounded: true);
      await write(
        'android/app/src/main/res/mipmap-$d/ic_launcher_foreground.png',
        (108 * f).round(),
        background: false,
        scale: 0.62,
      );
    }
    // iOS (no transparency: full-bleed background; iOS applies its own mask).
    const ios = {
      '20x20@1x': 20,
      '20x20@2x': 40,
      '20x20@3x': 60,
      '29x29@1x': 29,
      '29x29@2x': 58,
      '29x29@3x': 87,
      '40x40@1x': 40,
      '40x40@2x': 80,
      '40x40@3x': 120,
      '60x60@2x': 120,
      '60x60@3x': 180,
      '76x76@1x': 76,
      '76x76@2x': 152,
      '83.5x83.5@2x': 167,
      '1024x1024@1x': 1024,
    };
    for (final MapEntry(key: name, value: px) in ios.entries) {
      await write('ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-$name.png', px);
    }
  });
}
