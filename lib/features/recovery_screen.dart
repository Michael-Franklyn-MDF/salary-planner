import 'package:material_ui/material_ui.dart';

import '../data/backup_io.dart';
import '../data/storage.dart';
import '../domain/dates.dart';
import '../ui/theme/app_theme.dart';
import '../ui/theme/tokens.dart';
import '../ui/widgets/common.dart';

/// Shown instead of the app when saved data can't be read. Nothing is written
/// unless the user chooses to start fresh, and even then the original text is
/// kept under a separate key first.
class RecoveryApp extends StatelessWidget {
  const RecoveryApp({
    super.key,
    required this.store,
    required this.message,
    required this.raw,
    required this.onRecovered,
  });

  final KeyValueStore store;
  final String message;
  final String? raw;
  final Future<void> Function() onRecovered;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Obol',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(Brightness.light),
    darkTheme: buildTheme(Brightness.dark),
    home: _RecoveryScreen(app: this),
  );
}

class _RecoveryScreen extends StatelessWidget {
  const _RecoveryScreen({required this.app});
  final RecoveryApp app;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return PageFrame(
      showBack: false,
      eyebrow: 'Data recovery',
      title: 'Your saved data couldn’t be opened',
      actions: [
        if (app.raw != null)
          Builder(
            builder: (button) => FilledButton(
              onPressed: () => saveTextFile(button, 'obol-raw-data-${today()}.json', app.raw!),
              child: const Text('Export raw data'),
            ),
          ),
        OutlinedButton(onPressed: app.onRecovered, child: const Text('Try again')),
        DangerButton(
          onPressed: () async {
            final ok = await confirmAction(
              context,
              title: 'Start fresh?',
              message:
                  'The app will open empty. Your unreadable data is kept on this device under a separate name, '
                  'and you can restore a backup afterwards.',
              confirmLabel: 'Start fresh',
            );
            if (!ok) return;
            if (app.raw != null) {
              await app.store.write(
                '$storageKey-unreadable-${DateTime.now().millisecondsSinceEpoch}',
                app.raw!,
              );
            }
            await app.store.remove(storageKey);
            await app.onRecovered();
          },
          child: const Text('Start fresh'),
        ),
      ],
      children: [
        Text(
          'Nothing has been changed or deleted. Export the raw data and keep it safe, then try again. '
          'If it still fails, you can start fresh and restore a backup.',
          style: Styles.body.copyWith(color: c.muted),
        ),
        const SizedBox(height: Space.l),
        ObolCard(
          soft: true,
          child: Text('Details: ${app.message}', style: Styles.small.copyWith(color: c.muted)),
        ),
      ],
    );
  }
}
