import 'package:flutter/material.dart';

/// The selected bottom tab, shared so pushed screens can switch tabs too.
final mainTab = ValueNotifier<int>(0);

/// The route that holds the tabs. It is not always the first route: after
/// login it sits on top of the welcome screen.
Route<dynamic>? mainRoute;

/// Shows tab [index], closing any screens opened above the tabs.
void openTab(BuildContext context, int index) {
  mainTab.value = index;
  final route = mainRoute;
  if (route != null && route.isActive) {
    Navigator.of(context).popUntil((r) => identical(r, route));
  }
}
