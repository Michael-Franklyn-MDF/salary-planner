import 'package:material_ui/material_ui.dart';

import '../data/app_store.dart';

/// Makes the [AppStore] available below it and rebuilds dependants on change.
class StoreScope extends InheritedNotifier<AppStore> {
  const StoreScope({super.key, required AppStore store, required super.child}) : super(notifier: store);

  static AppStore watch(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;

  static AppStore read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}

extension StoreContext on BuildContext {
  /// The store; rebuilds this widget when data changes.
  AppStore get store => StoreScope.watch(this);

  /// The store without subscribing (for callbacks).
  AppStore get storeRead => StoreScope.read(this);
}
