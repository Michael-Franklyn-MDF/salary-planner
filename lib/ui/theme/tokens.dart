import 'package:material_ui/material_ui.dart';

/// Obol colour roles (from the Figma build), light and dark.
@immutable
class ObolColors extends ThemeExtension<ObolColors> {
  const ObolColors({
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.text,
    required this.muted,
    required this.separator,
    required this.accent,
    required this.onAccent,
    required this.danger,
    required this.dock,
    required this.onDock,
    required this.active,
    required this.onActive,
  });

  static const light = ObolColors(
    bg: Color(0xFFF2F5F7),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFE4EAF0),
    text: Color(0xFF102C46),
    muted: Color(0xFF52657A),
    separator: Color(0xFFD9E1E8),
    accent: Color(0xFF102C46),
    onAccent: Color(0xFFFFFFFF),
    danger: Color(0xFFB42525),
    dock: Color(0xFF102C46),
    onDock: Color(0xFFFFFFFF),
    active: Color(0xFFF2F5F7),
    onActive: Color(0xFF102C46),
  );

  static const dark = ObolColors(
    bg: Color(0xFF0B1926),
    surface: Color(0xFF152B3E),
    surface2: Color(0xFF1D3750),
    text: Color(0xFFF2F5F7),
    muted: Color(0xFFADBECC),
    separator: Color(0xFF2B455B),
    accent: Color(0xFFC2D8E9),
    onAccent: Color(0xFF0B1926),
    danger: Color(0xFFFFB4AB),
    dock: Color(0xFF1D3750),
    onDock: Color(0xFFC2D8E9),
    active: Color(0xFFC2D8E9),
    onActive: Color(0xFF0B1926),
  );

  final Color bg;
  final Color surface;
  final Color surface2;
  final Color text;
  final Color muted;
  final Color separator;
  final Color accent;
  final Color onAccent;
  final Color danger;
  final Color dock;
  final Color onDock;
  final Color active;
  final Color onActive;

  @override
  ObolColors copyWith() => this;

  @override
  ObolColors lerp(ObolColors? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return ObolColors(
      bg: l(bg, other.bg),
      surface: l(surface, other.surface),
      surface2: l(surface2, other.surface2),
      text: l(text, other.text),
      muted: l(muted, other.muted),
      separator: l(separator, other.separator),
      accent: l(accent, other.accent),
      onAccent: l(onAccent, other.onAccent),
      danger: l(danger, other.danger),
      dock: l(dock, other.dock),
      onDock: l(onDock, other.onDock),
      active: l(active, other.active),
      onActive: l(onActive, other.onActive),
    );
  }
}

/// The title the desktop toolbar is showing, so a page can leave out a
/// heading that would only repeat it. Absent on phones.
class ToolbarTitle extends InheritedWidget {
  const ToolbarTitle({super.key, required this.title, required super.child});
  final String title;

  static String? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ToolbarTitle>()?.title;

  @override
  bool updateShouldNotify(ToolbarTitle oldWidget) => title != oldWidget.title;
}

/// Spacing (4px grid), radii and sizes.
abstract final class Space {
  static const xs = 4.0;
  static const s = 8.0;
  static const m = 12.0;
  static const l = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;

  /// Readable column width on phones and tablets.
  static const content = 560.0;

  /// Wide layouts switch to a navigation rail and two panes from here.
  static const wide = 840.0;
}

abstract final class Radii {
  static const card = 20.0;
  static const soft = 16.0;
  static const pill = 999.0;

  /// Desktop (wide) corners, closer to macOS controls and grouped lists.
  static const desktopCard = 12.0;
  static const desktopSoft = 10.0;
  static const desktopControl = 8.0;
}

const motionFast = Duration(milliseconds: 150);
const motionBase = Duration(milliseconds: 250);

TextStyle inter(double size, FontWeight weight, {double height = 1.4, double letterSpacing = 0}) => TextStyle(
  fontFamily: 'Inter',
  fontSize: size,
  fontWeight: weight,
  fontVariations: [FontVariation.weight(weight.value.toDouble())],
  height: height,
  letterSpacing: letterSpacing,
);

TextStyle lora(double size, {double letterSpacing = 0}) => TextStyle(
  fontFamily: 'Lora',
  fontSize: size,
  fontWeight: FontWeight.w400,
  fontVariations: const [FontVariation.weight(400)],
  height: 1.2,
  letterSpacing: letterSpacing,
  fontFeatures: const [FontFeature.tabularFigures(), FontFeature.liningFigures()],
);

/// Named text styles. Money uses Lora with tabular figures.
abstract final class Styles {
  static final display = lora(44, letterSpacing: -1.3);
  static final displaySmall = lora(28, letterSpacing: -0.7);
  static final title = inter(28, FontWeight.w600, height: 1.28, letterSpacing: -0.8);
  static final headline = inter(17, FontWeight.w600, height: 1.35);
  static final body = inter(15, FontWeight.w400, height: 1.45);
  static final bodyStrong = inter(15, FontWeight.w600, height: 1.4);
  static final small = inter(13, FontWeight.w400, height: 1.4);
  static final label = inter(13, FontWeight.w600, height: 1.35);
  static final eyebrow = inter(12, FontWeight.w600, height: 1.3, letterSpacing: 0.6);
  static final key = inter(26, FontWeight.w400, height: 1.1);
}

extension ObolTheme on BuildContext {
  ObolColors get colors => Theme.of(this).extension<ObolColors>()!;
  bool get reduceMotion => MediaQuery.maybeDisableAnimationsOf(this) ?? false;
  bool get isWide => MediaQuery.sizeOf(this).width >= Space.wide;

  /// Card and tile corners: softer on phones, tighter Mac-style on desktop.
  double get cardRadius => isWide ? Radii.desktopCard : Radii.card;
  double get softRadius => isWide ? Radii.desktopSoft : Radii.soft;
}
