import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../ui/store_scope.dart';
import '../../ui/theme/tokens.dart';
import '../../ui/widgets/common.dart';
import '../settings/data_screen.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hasPlan = context.store.state.hasAnyData;
    return PageFrame(
      showBack: false,
      eyebrow: 'Welcome to Obol',
      title: 'Know what’s safe to spend today',
      actions: [
        FilledButton(onPressed: () => context.push('/setup'), child: const Text('Get started')),
        TextButton(
          onPressed: () async {
            final restored = await importBackupFlow(context);
            if (restored && context.mounted && context.storeRead.hasCycle) context.go('/home');
          },
          child: const Text('Restore a backup'),
        ),
      ],
      children: [
        Text(
          hasPlan
              ? 'Your existing plan is here. Add your payday and what you have until then, and Obol works out a daily amount.'
              : 'Obol turns your pay into a daily amount you can spend without worrying about bills. Setup takes about a minute.',
          style: Styles.body.copyWith(color: c.muted),
        ),
        const SizedBox(height: Space.xl),
        for (final (icon, title, text) in const [
          (
            Icons.event_available_rounded,
            'Bills first',
            'Rent, loans and other bills due before payday are set aside.',
          ),
          (
            Icons.looks_one_rounded,
            'One number a day',
            'What’s left is spread over the days until you’re paid again.',
          ),
          (Icons.autorenew_rounded, 'Unspent rolls over', 'Spend less today and tomorrow’s amount goes up.'),
          (
            Icons.lock_outline_rounded,
            'Private',
            'Everything stays on this device. No account, no tracking.',
          ),
        ]) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconTile(icon, size: 40),
              const SizedBox(width: Space.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: Styles.bodyStrong),
                    Text(text, style: Styles.small.copyWith(color: c.muted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.l),
        ],
      ],
    );
  }
}
