import 'package:flutter/material.dart';
import '../../data/models/nav_item.dart';

/// Controller for the bottom navigation bar (MVC: Controller)
///
/// - Holds the current index as a [ValueNotifier] so views can listen.
/// - Knows the list of [NavItem] (Model) and exposes navigation helper.
class BottomNavController {
  final ValueNotifier<int> index = ValueNotifier<int>(0);
  final List<NavItem> items;

  BottomNavController({required this.items, int initialIndex = 0}) {
    index.value = initialIndex.clamp(0, items.length - 1);
  }

  void setIndex(int i) {
    if (i < 0 || i >= items.length) return;
    index.value = i;
  }

  /// Optionally navigate using named routes. This keeps navigation logic
  /// centralised in the controller (MVC pattern).
  void navigate(BuildContext context, int i) {
    setIndex(i);
    final route = items[i].route;
    if (route.isNotEmpty) {
      Navigator.of(context).pushReplacementNamed(route);
    }
  }

  void dispose() => index.dispose();
}
