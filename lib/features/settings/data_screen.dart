import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/backup.dart';
import '../../data/backup_io.dart';
import '../../ui/store_scope.dart';
import '../../ui/theme/tokens.dart';
import '../../ui/widgets/common.dart';

/// Export a backup of all data (download on web, share sheet on phones).
Future<void> exportBackupFlow(BuildContext context) async {
  final store = context.storeRead;
  try {
    await saveTextFile(context, backupFileName(store.today), exportBackup(store.state));
  } catch (e) {
    if (context.mounted) showMessage(context, 'The backup could not be exported: $e');
  }
}

/// Pick a backup file, confirm, and replace the current data (with Undo).
/// Returns true if data was restored.
Future<bool> importBackupFlow(BuildContext context) async {
  final store = context.storeRead;
  final String? text;
  try {
    text = await pickTextFile();
  } catch (e) {
    if (context.mounted) showMessage(context, 'The file could not be opened: $e');
    return false;
  }
  if (text == null || !context.mounted) return false;

  final restored = (() {
    try {
      return importBackup(text!);
    } on InvalidBackupException catch (e) {
      showMessage(context, e.message);
      return null;
    }
  })();
  if (restored == null) return false;

  if (store.state.hasAnyData) {
    final ok = await confirmAction(
      context,
      title: 'Replace your current data?',
      message: 'Everything on this device will be replaced by the backup. You can undo this right after.',
      confirmLabel: 'Replace',
    );
    if (!ok || !context.mounted) return false;
  }
  final before = store.replaceAll(restored);
  showMessage(context, 'Backup restored', onUndo: () => store.replaceAll(before));
  return true;
}

class DataScreen extends StatelessWidget {
  const DataScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return PageFrame(
      title: 'Your data',
      eyebrow: 'Settings',
      children: [
        Text(
          'Your plan is stored only on this device. Nothing is sent anywhere. Export a backup now and then, '
          'and before changing phones.',
          style: Styles.body.copyWith(color: c.muted),
        ),
        const SizedBox(height: Space.xl),
        ListGroup(
          children: [
            Builder(
              builder: (rowContext) => RowTile(
                icon: Icons.ios_share_rounded,
                title: 'Export a backup',
                detail: 'A JSON file you can keep in Files, Drive or email.',
                onTap: () => exportBackupFlow(rowContext),
              ),
            ),
            RowTile(
              icon: Icons.restore_rounded,
              title: 'Restore from a backup',
              detail: 'Works with backups from this app and the earlier Salary Planner.',
              onTap: () => importBackupFlow(context),
            ),
          ],
        ),
        const SizedBox(height: Space.xxl),
        SectionHeader('Start over'),
        ListGroup(
          children: [
            RowTile(
              icon: Icons.delete_forever_rounded,
              title: 'Clear all data',
              detail: 'Removes your pay cycle, plan and activity from this device.',
              onTap: () async {
                final store = context.storeRead;
                final ok = await confirmAction(
                  context,
                  title: 'Clear all data?',
                  message: 'Export a backup first if you might need it. You can undo right after clearing.',
                  confirmLabel: 'Clear all data',
                );
                if (!ok || !context.mounted) return;
                final before = store.clearAll();
                final messenger = ScaffoldMessenger.of(context);
                context.go('/welcome');
                messenger.showSnackBar(
                  SnackBar(
                    content: const Text('All data cleared'),
                    duration: const Duration(seconds: 8),
                    action: SnackBarAction(label: 'Undo', onPressed: () => store.replaceAll(before)),
                  ),
                );
              },
            ),
          ],
        ),
      ],
    );
  }
}
