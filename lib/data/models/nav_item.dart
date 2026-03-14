import 'package:flutter/material.dart';

class NavItem {
  final String title;
  final IconData icon;
  final IconData? activeIcon;
  final String route;

  const NavItem({
    required this.title,
    required this.icon,
    this.activeIcon,
    this.route = '',
  });
}
