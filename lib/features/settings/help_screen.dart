import 'package:material_ui/material_ui.dart';

import '../../ui/theme/tokens.dart';
import '../../ui/widgets/common.dart';

const _faq = [
  (
    'How is “safe to spend today” worked out?',
    'Obol takes the money you have until payday, sets aside unpaid bills due before then, and spreads the rest '
        'evenly over the days left. Anything you spend today comes off today’s share.',
  ),
  (
    'What happens to money I don’t spend?',
    'It stays in your balance. Tomorrow the daily amount is worked out again from what’s left, so it goes up a little.',
  ),
  (
    'What happens on payday?',
    'Home shows “It’s payday”. Confirm what you actually received and a new cycle starts with your leftover money '
        'plus that income. Bills you haven’t marked as paid carry over.',
  ),
  (
    'When do I mark a bill as paid?',
    'When you pay it. That takes the money out of your balance and stops setting it aside, so your daily amount '
        'stays the same.',
  ),
  (
    'My balance doesn’t match my account.',
    'Go to Settings → Pay cycle and correct “Money until payday”. Your spending history stays as it is.',
  ),
  (
    'Where is my data?',
    'Only on this device. Export a backup in Settings → Your data before you change phones or clear your browser.',
  ),
];

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return PageFrame(
      title: 'Help',
      eyebrow: 'A little guidance',
      children: [
        for (final (q, a) in _faq) ...[
          ObolCard(
            padding: EdgeInsets.zero,
            child: Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                title: Text(q, style: Styles.bodyStrong),
                childrenPadding: const EdgeInsets.fromLTRB(Space.l, 0, Space.l, Space.l),
                expandedAlignment: Alignment.centerLeft,
                iconColor: c.text,
                collapsedIconColor: c.muted,
                children: [Text(a, style: Styles.body.copyWith(color: c.muted))],
              ),
            ),
          ),
          const SizedBox(height: Space.s),
        ],
      ],
    );
  }
}

class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key, required this.privacy});
  final bool privacy;

  static const _privacy = [
    (
      'Information you enter',
      'Obol uses the income, expenses, bills and pay-cycle details you enter to create your plan.',
    ),
    ('Storage', 'Your plan is stored only on this device. There is no account, sync or analytics.'),
    ('Your choices', 'Export a backup, restore it or clear your data in Settings → Your data.'),
    (
      'Before publication',
      'The responsible organisation, privacy contact and effective date still need to be confirmed.',
    ),
  ];

  static const _terms = [
    ('About Obol', 'Obol is a planning tool. Its estimates depend on the amounts and dates you enter.'),
    (
      'Your responsibility',
      'Keep your information up to date and check your actual balance before spending.',
    ),
    (
      'Estimates, not guarantees',
      'Safe-to-spend is a guide. It does not guarantee available funds or future income.',
    ),
    (
      'Before publication',
      'The operator, liability, governing law, support contact and effective date still need to be confirmed.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return PageFrame(
      title: privacy ? 'Privacy' : 'Terms of use',
      eyebrow: 'Legal',
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: Space.s),
            decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(10)),
            child: Text('DRAFT · NOT YET FINAL', style: Styles.eyebrow),
          ),
        ),
        const SizedBox(height: Space.l),
        for (final (title, text) in privacy ? _privacy : _terms) ...[
          ObolCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Styles.bodyStrong),
                const SizedBox(height: Space.xs),
                Text(text, style: Styles.body.copyWith(color: c.muted)),
              ],
            ),
          ),
          const SizedBox(height: Space.s),
        ],
      ],
    );
  }
}
