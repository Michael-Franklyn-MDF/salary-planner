import 'package:material_ui/material_ui.dart';

import '../../domain/format.dart';
import '../../domain/models.dart';
import '../../ui/store_scope.dart';
import '../../ui/theme/tokens.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/icons.dart';

class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final state = store.state;
    return PageFrame(
      title: 'Categories',
      eyebrow: 'Settings',
      actions: [
        OutlinedButton.icon(
          onPressed: () async {
            final name = await _askName(context, title: 'New category');
            if (name != null) store.addCategory(name);
          },
          icon: const Icon(Icons.add_rounded),
          label: const Text('Add category'),
        ),
      ],
      children: [
        Text(
          'Deleting a category moves its expenses to Other.',
          style: Styles.body.copyWith(color: context.colors.muted),
        ),
        const SizedBox(height: Space.l),
        ListGroup(
          children: [
            for (final cat in state.categories)
              RowTile(
                icon: iconForCategory(cat),
                title: cat.name,
                detail: plural(state.dailySpend.where((x) => x.category == cat.id).length, 'expense'),
                onTap: () => _edit(context, cat),
              ),
          ],
        ),
      ],
    );
  }

  Future<void> _edit(BuildContext context, Category cat) async {
    final store = context.storeRead;
    final action = await showObolSheet<String>(
      context,
      title: cat.name,
      eyebrow: 'Category',
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton(onPressed: () => Navigator.pop(sheet, 'rename'), child: const Text('Rename')),
          const SizedBox(height: Space.s),
          if (cat.id == otherCategoryId)
            Text('Other can’t be deleted.', style: Styles.small.copyWith(color: sheet.colors.muted))
          else
            DangerButton(onPressed: () => Navigator.pop(sheet, 'delete'), child: const Text('Delete')),
        ],
      ),
    );
    if (!context.mounted) return;
    if (action == 'rename') {
      final name = await _askName(context, title: 'Rename category', initial: cat.name);
      if (name != null) store.renameCategory(cat.id, name);
    } else if (action == 'delete') {
      final before = store.deleteCategory(cat.id);
      showMessage(context, '${cat.name} deleted', onUndo: () => store.restore(before));
    }
  }

  Future<String?> _askName(BuildContext context, {required String title, String initial = ''}) async {
    final controller = TextEditingController(text: initial);
    final result = await showDialog<String>(
      context: context,
      builder: (dialog) {
        void submit() {
          if (controller.text.trim().isNotEmpty) Navigator.pop(dialog, controller.text.trim());
        }

        return AlertDialog(
          title: Text(title),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLength: 30,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'Name', counterText: ''),
            onSubmitted: (_) => submit(),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Cancel')),
            TextButton(onPressed: submit, child: const Text('Save')),
          ],
        );
      },
    );
    controller.dispose();
    return result;
  }
}
