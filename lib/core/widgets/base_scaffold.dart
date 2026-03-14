import 'package:flutter/material.dart';
import '../../presentation/controllers/bottom_nav_controller.dart';
import './app_bottom_nav.dart';

/// A small scaffold wrapper pages can use to include the shared bottom nav.
///
/// Usage:
/// final controller = BottomNavController(items: [...]);
/// return BaseScaffold(controller: controller, body: MyPageContent());
class BaseScaffold extends StatelessWidget {
  final Widget body;
  final BottomNavController? controller;
  final PreferredSizeWidget? appBar;
  final bool showBottomNav;

  const BaseScaffold({super.key, required this.body, this.controller, this.appBar, this.showBottomNav = true});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: appBar,
      body: body,
      bottomNavigationBar: (showBottomNav && controller != null) ? AppBottomNav(controller: controller!) : null,
    );
  }
}
