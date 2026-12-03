import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/app_store.dart';
import 'data/prefs.dart';
import 'data/storage.dart';
import 'features/recovery_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await SharedPrefsStore.open();
  final theme = loadThemePreference(store);
  switch (await loadState(store)) {
    case Loaded(:final state):
      runApp(
        ObolApp(
          store: AppStore(store: store, initial: state, theme: theme),
        ),
      );
    case LoadFailed(:final message, :final raw):
      runApp(RecoveryApp(store: store, message: message, raw: raw, onRecovered: main));
  }
}
