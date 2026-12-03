import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/prefs.dart';
import '../../domain/format.dart';
import '../../ui/store_scope.dart';
import '../../ui/theme/tokens.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/fields.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final cycle = store.state.cycle;
    return PageFrame(
      title: 'Settings',
      eyebrow: 'Make it yours',
      children: [
        ListGroup(
          children: [
            if (cycle != null) ...[
              RowTile(
                icon: Icons.person_outline_rounded,
                title: 'Your name',
                detail: cycle.name.isEmpty ? 'Not set' : cycle.name,
                onTap: () => _editName(context),
              ),
              RowTile(
                icon: Icons.payments_outlined,
                title: 'Pay cycle',
                detail: '${cycle.frequency.label} · next payday ${formatShortDate(cycle.nextPayday)}',
                onTap: () => context.push('/settings/cycle'),
              ),
            ],
            RowTile(
              icon: Icons.category_outlined,
              title: 'Categories',
              detail: plural(store.state.categories.length, 'category', 'categories'),
              onTap: () => context.push('/settings/categories'),
            ),
          ],
        ),
        const SizedBox(height: Space.xl),
        const SectionHeader('Appearance'),
        _ThemePicker(value: store.theme, onChanged: store.setTheme),
        const SizedBox(height: Space.s),
        Text(
          'Text size and reduced motion follow your device’s accessibility settings.',
          style: Styles.small.copyWith(color: context.colors.muted),
        ),
        const SizedBox(height: Space.xl),
        ListGroup(
          children: [
            RowTile(
              icon: Icons.save_alt_rounded,
              title: 'Your data',
              detail: 'Backup, restore, clear',
              onTap: () => context.push('/settings/data'),
            ),
            RowTile(
              icon: Icons.help_outline_rounded,
              title: 'Help',
              detail: 'How the numbers work',
              onTap: () => context.push('/settings/help'),
            ),
            RowTile(
              icon: Icons.privacy_tip_outlined,
              title: 'Privacy',
              onTap: () => context.push('/settings/legal/privacy'),
            ),
            RowTile(
              icon: Icons.gavel_rounded,
              title: 'Terms of use',
              onTap: () => context.push('/settings/legal/terms'),
            ),
          ],
        ),
        const SizedBox(height: Space.xl),
        Center(
          child: Text('Obol · daily clarity', style: Styles.small.copyWith(color: context.colors.muted)),
        ),
      ],
    );
  }

  Future<void> _editName(BuildContext context) async {
    final store = context.storeRead;
    final controller = TextEditingController(text: store.state.cycle?.name ?? '');
    final name = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Your name'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 40,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(hintText: 'First name', counterText: ''),
          onSubmitted: (v) => Navigator.pop(dialog, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(dialog, controller.text), child: const Text('Save')),
        ],
      ),
    );
    controller.dispose();
    if (name != null) store.setName(name);
  }
}

class _ThemePicker extends StatelessWidget {
  const _ThemePicker({required this.value, required this.onChanged});
  final ThemePreference value;
  final ValueChanged<ThemePreference> onChanged;

  @override
  Widget build(BuildContext context) => ChoiceList<ThemePreference>(
    value: value,
    onChanged: onChanged,
    options: const [
      (ThemePreference.system, 'Match device', 'Follows your phone’s light or dark setting'),
      (ThemePreference.light, 'Light', null),
      (ThemePreference.dark, 'Dark', null),
    ],
  );
}
