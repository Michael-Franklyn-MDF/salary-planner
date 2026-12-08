/// Loading and saving app data. Same keys as the web app.
///
/// Rules: load always runs before any save; the raw stored text is copied to
/// a backup key once, before the first migration; if loading fails, nothing is
/// ever written, so the original data stays intact.
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/cycle.dart';
import '../domain/migrate.dart';
import '../domain/models.dart';

const storageKey = 'salary-planner-v1';
const preMigrationBackupKey = 'salary-planner-v1-pre-v3-backup';

/// Minimal key-value store so storage can be tested without plugins.
abstract interface class KeyValueStore {
  String? read(String key);
  Future<void> write(String key, String value);
  Future<void> remove(String key);
}

final class SharedPrefsStore implements KeyValueStore {
  SharedPrefsStore(this._prefs);
  final SharedPreferences _prefs;

  static Future<SharedPrefsStore> open() async => SharedPrefsStore(await SharedPreferences.getInstance());

  @override
  String? read(String key) => _prefs.getString(key);

  @override
  Future<void> write(String key, String value) async {
    if (!await _prefs.setString(key, value)) throw StateError('Device storage refused the write.');
  }

  @override
  Future<void> remove(String key) async {
    await _prefs.remove(key);
  }
}

final class MemoryStore implements KeyValueStore {
  MemoryStore([Map<String, String>? values]) : values = values ?? {};
  final Map<String, String> values;

  /// When true, writes throw (simulates full storage).
  bool failWrites = false;

  @override
  String? read(String key) => values[key];

  @override
  Future<void> write(String key, String value) async {
    if (failWrites) throw StateError('Storage is full.');
    values[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    values.remove(key);
  }
}

sealed class LoadResult {
  const LoadResult();
}

final class Loaded extends LoadResult {
  const Loaded(this.state);
  final AppState state;
}

final class LoadFailed extends LoadResult {
  const LoadFailed(this.message, this.raw);
  final String message;

  /// The stored text, offered to the user as a download.
  final String? raw;
}

String describeError(Object error) => switch (error) {
  CycleException(:final message) => message,
  UnsupportedSchemaException(:final message) => message,
  FormatException() => 'Saved data is not valid JSON.',
  _ => '$error',
};

Future<LoadResult> loadState(KeyValueStore store) async {
  final String? raw;
  try {
    raw = store.read(storageKey);
  } catch (e) {
    return LoadFailed(describeError(e), null);
  }
  if (raw == null) return const Loaded(AppState());

  // The safety copy is best-effort: a full disk must not stop valid data
  // from loading.
  try {
    if (store.read(preMigrationBackupKey) == null) {
      await store.write(preMigrationBackupKey, raw);
    }
  } catch (_) {}

  try {
    final parsed = jsonDecode(raw);
    if (parsed is! Map) throw const FormatException('Saved data must contain a JSON object');
    return Loaded(migrateState(parsed));
  } catch (e) {
    return LoadFailed(describeError(e), raw);
  }
}

/// Returns null on success, or a message describing the failure.
Future<String?> saveState(KeyValueStore store, AppState state) async {
  try {
    await store.write(storageKey, jsonEncode(state.toJson()));
    return null;
  } catch (e) {
    return describeError(e);
  }
}
