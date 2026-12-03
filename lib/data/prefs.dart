import 'dart:convert';

import 'storage.dart';

/// Kept apart from app data so a theme choice never touches the budget.
const prefsKey = 'salary-planner-prefs';

enum ThemePreference { system, light, dark }

ThemePreference loadThemePreference(KeyValueStore store) {
  try {
    final raw = store.read(prefsKey);
    if (raw == null) return ThemePreference.system;
    final parsed = jsonDecode(raw);
    if (parsed is! Map) return ThemePreference.system;
    return ThemePreference.values.asNameMap()[parsed['theme']] ?? ThemePreference.system;
  } catch (_) {
    return ThemePreference.system;
  }
}

Future<void> saveThemePreference(KeyValueStore store, ThemePreference theme) =>
    store.write(prefsKey, jsonEncode({'theme': theme.name}));
