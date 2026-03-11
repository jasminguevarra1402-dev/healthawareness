import 'package:flutter/material.dart';
import '../../controllers/bottom_nav_controller.dart';
import '../../models/nav_item.dart';

/// Reusable bottom navigation widget (MVC: View)
class AppBottomNav extends StatelessWidget {
  final BottomNavController controller;
  final Color activeColor;
  final Color inactiveColor;
  final double iconSize;

  const AppBottomNav({
    super.key,
    required this.controller,
    this.activeColor = const Color(0xFF7A3F1A),
    this.inactiveColor = Colors.black54,
    this.iconSize = 22,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFEAEAEA), width: 1)),
        ),
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: ValueListenableBuilder<int>(
          valueListenable: controller.index,
          builder: (context, current, _) {
            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: List.generate(controller.items.length, (i) {
                final NavItem item = controller.items[i];
                final bool selected = i == current;
                return Expanded(
                  child: InkWell(
                    onTap: () => controller.setIndex(i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(item.icon, size: iconSize, color: selected ? activeColor : inactiveColor),
                          const SizedBox(height: 4),
                          Text(
                            item.title,
                            style: TextStyle(fontSize: 12, color: selected ? activeColor : inactiveColor),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            );
          },
        ),
      ),
    );
  }
}
