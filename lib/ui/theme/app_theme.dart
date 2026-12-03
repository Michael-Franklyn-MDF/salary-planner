import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// The app theme. [desktop] gives the denser, Mac-style controls used on
/// wide screens: 36px buttons with small corners, tighter fields and lists.
ThemeData buildTheme(Brightness brightness, {bool desktop = false}) {
  final c = brightness == Brightness.light ? ObolColors.light : ObolColors.dark;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: c.accent,
    onPrimary: c.onAccent,
    secondary: c.accent,
    onSecondary: c.onAccent,
    error: c.danger,
    onError: c.bg,
    surface: c.bg,
    onSurface: c.text,
    onSurfaceVariant: c.muted,
    surfaceContainerLowest: c.surface,
    surfaceContainerLow: c.surface,
    surfaceContainer: c.surface,
    surfaceContainerHigh: c.surface,
    surfaceContainerHighest: c.surface2,
    outline: c.separator,
    outlineVariant: c.separator,
    inverseSurface: c.dock,
    onInverseSurface: c.onDock,
  );

  final textTheme = TextTheme(
    displayLarge: Styles.display,
    displaySmall: Styles.displaySmall,
    headlineMedium: Styles.title,
    titleLarge: Styles.headline,
    titleMedium: Styles.bodyStrong,
    titleSmall: Styles.label,
    bodyLarge: Styles.body,
    bodyMedium: Styles.body,
    bodySmall: Styles.small,
    labelLarge: Styles.bodyStrong,
    labelMedium: Styles.label,
    labelSmall: Styles.eyebrow,
  ).apply(bodyColor: c.text, displayColor: c.text);

  final OutlinedBorder pill = desktop
      ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.desktopControl))
      : const StadiumBorder();
  final minButton = desktop ? const Size(64, 36) : const Size(64, 52);
  final buttonText = desktop ? Styles.label : Styles.bodyStrong;
  final buttonPadding = desktop
      ? const EdgeInsets.symmetric(horizontal: Space.l, vertical: Space.s)
      : const EdgeInsets.symmetric(horizontal: Space.l, vertical: 14);
  final field = desktop ? Radii.desktopControl : Radii.soft;
  final card = desktop ? Radii.desktopCard : Radii.card;

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.bg,
    canvasColor: c.bg,
    fontFamily: 'Inter',
    textTheme: textTheme,
    extensions: [c],
    splashFactory: InkSparkle.constantTurbulenceSeedSplashFactory,
    visualDensity: desktop ? VisualDensity.compact : VisualDensity.standard,
    materialTapTargetSize: desktop ? MaterialTapTargetSize.shrinkWrap : MaterialTapTargetSize.padded,
    dividerTheme: DividerThemeData(color: c.separator, thickness: 1, space: 1),
    appBarTheme: AppBarTheme(
      backgroundColor: c.bg,
      foregroundColor: c.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: Styles.headline.copyWith(color: c.text),
      systemOverlayStyle: brightness == Brightness.light
          ? SystemUiOverlayStyle.dark.copyWith(statusBarColor: c.bg)
          : SystemUiOverlayStyle.light.copyWith(statusBarColor: c.bg),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: c.accent,
        foregroundColor: c.onAccent,
        disabledBackgroundColor: c.accent.withValues(alpha: 0.35),
        disabledForegroundColor: c.onAccent.withValues(alpha: 0.9),
        minimumSize: minButton,
        shape: pill,
        textStyle: buttonText,
        padding: buttonPadding,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: c.surface,
        foregroundColor: c.text,
        minimumSize: minButton,
        shape: pill,
        side: BorderSide(color: c.separator),
        textStyle: buttonText,
        padding: buttonPadding,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.text,
        minimumSize: desktop ? const Size(32, 32) : const Size(48, 48),
        textStyle: Styles.label,
        shape: pill,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: c.text,
        minimumSize: desktop ? const Size(32, 32) : const Size(48, 48),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surface,
      contentPadding: desktop
          ? const EdgeInsets.symmetric(horizontal: Space.m, vertical: 11)
          : const EdgeInsets.symmetric(horizontal: Space.l, vertical: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(field),
        borderSide: BorderSide(color: c.separator),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(field),
        borderSide: BorderSide(color: c.separator),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(field),
        borderSide: BorderSide(color: c.accent, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(field),
        borderSide: BorderSide(color: c.danger),
      ),
      labelStyle: Styles.body.copyWith(color: c.muted),
      floatingLabelStyle: Styles.label.copyWith(color: c.text),
      hintStyle: Styles.body.copyWith(color: c.muted),
      helperStyle: Styles.small.copyWith(color: c.muted),
      errorStyle: Styles.small.copyWith(color: c.danger),
      prefixStyle: Styles.body.copyWith(color: c.muted),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: c.surface,
      selectedColor: c.accent,
      side: BorderSide(color: c.separator),
      shape: pill,
      labelStyle: Styles.label.copyWith(color: c.text),
      secondaryLabelStyle: Styles.label.copyWith(color: c.onAccent),
      checkmarkColor: c.onAccent,
      padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: Space.s),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.accent : c.surface2,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.onAccent : c.text,
        ),
        side: WidgetStatePropertyAll(BorderSide(color: c.surface2)),
        minimumSize: WidgetStatePropertyAll(desktop ? const Size(48, 32) : const Size(48, 44)),
        textStyle: WidgetStatePropertyAll(Styles.label),
        visualDensity: desktop ? VisualDensity.compact : VisualDensity.standard,
        tapTargetSize: desktop ? MaterialTapTargetSize.shrinkWrap : null,
        shape: desktop
            ? WidgetStatePropertyAll(
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.desktopControl)),
              )
            : null,
        padding: desktop ? const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: Space.l)) : null,
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? c.onAccent : c.muted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? c.accent : c.surface2,
      ),
      trackOutlineColor: WidgetStatePropertyAll(c.separator),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.bg,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: c.separator,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(card))),
      constraints: const BoxConstraints(maxWidth: Space.content),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(card)),
      titleTextStyle: Styles.headline.copyWith(color: c.text),
      contentTextStyle: Styles.body.copyWith(color: c.muted),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.dock,
      contentTextStyle: Styles.body.copyWith(color: c.onDock),
      actionTextColor: c.onDock,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(desktop ? Radii.desktopSoft : Radii.soft),
      ),
      width: 480,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: c.accent, linearTrackColor: c.surface),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      headerBackgroundColor: c.accent,
      headerForegroundColor: c.onAccent,
    ),
    listTileTheme: ListTileThemeData(
      iconColor: c.text,
      textColor: c.text,
      minVerticalPadding: desktop ? Space.s : Space.m,
      dense: desktop,
      titleTextStyle: Styles.bodyStrong.copyWith(color: c.text),
      subtitleTextStyle: Styles.small.copyWith(color: c.muted),
    ),
  );
}
