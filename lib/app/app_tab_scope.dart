import 'package:flutter/widgets.dart';

class AppTabScope extends InheritedWidget {
  const AppTabScope({
    super.key,
    required this.selectTab,
    required super.child,
  });

  final ValueChanged<int> selectTab;

  static AppTabScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<AppTabScope>();
  }

  @override
  bool updateShouldNotify(AppTabScope oldWidget) =>
      oldWidget.selectTab != selectTab;
}

class AppTabs {
  const AppTabs._();

  static const chat = 0;
  static const voice = 1;
  static const tasks = 2;
  static const settings = 3;
}
