import 'package:material_ui/material_ui.dart';

import '../../domain/models.dart';

/// Icons for categories and bills, matched by id or name.
IconData iconForCategory(Category category) => _match('${category.id} ${category.name}');

IconData iconForName(String name) => _match(name);

IconData iconForKind(DueKind kind) => switch (kind) {
  DueKind.recurring => Icons.autorenew_rounded,
  DueKind.oneOff => Icons.event_rounded,
  DueKind.debt => Icons.account_balance_rounded,
};

String labelForKind(DueKind kind) => switch (kind) {
  DueKind.recurring => 'Recurring',
  DueKind.oneOff => 'One-off',
  DueKind.debt => 'Debt',
};

IconData _match(String text) {
  final t = text.toLowerCase();
  bool has(String pattern) => RegExp(pattern).hasMatch(t);
  if (has('rent|house|home|landlord')) return Icons.home_rounded;
  if (has('internet|wifi|wi-fi|fibre|fiber')) return Icons.wifi_rounded;
  if (has('food|lunch|grocer|dinner|breakfast|restaurant|cafe')) return Icons.restaurant_rounded;
  if (has('transport|fare|matatu|uber|bolt|fuel|petrol|bus|taxi')) return Icons.directions_bus_rounded;
  if (has('airtime|phone|mobile|data bundle')) return Icons.smartphone_rounded;
  if (has('electric|power|kplc|token')) return Icons.bolt_rounded;
  if (has('water')) return Icons.water_drop_rounded;
  if (has('bill|utilit')) return Icons.receipt_long_rounded;
  if (has('shop|cloth')) return Icons.shopping_bag_rounded;
  if (has('entertain|movie|netflix|spotify|music|game')) return Icons.movie_rounded;
  if (has('school|fee|tuition|education')) return Icons.school_rounded;
  if (has('health|medic|hospital|pharm|insurance')) return Icons.health_and_safety_rounded;
  if (has('gym|fitness|sport')) return Icons.fitness_center_rounded;
  if (has('loan|debt|card|credit|sacco|repay')) return Icons.account_balance_rounded;
  if (has('save|saving|invest')) return Icons.savings_rounded;
  if (has('gift|church|tithe|donat')) return Icons.volunteer_activism_rounded;
  return Icons.payments_rounded;
}
