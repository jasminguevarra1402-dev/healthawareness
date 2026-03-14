import 'package:flutter/material.dart';
import '../../presentation/controllers/bottom_nav_controller.dart';
import '../constants/app_colors.dart';

/// Reusable top app bar widget. Designed as a PreferredSizeWidget so it can
/// be used directly as an `appBar` in a `Scaffold` or passed into `BaseScaffold`.
class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final bool showBack;
  final VoidCallback? onBack;
  final BottomNavController? controller;
  final bool showNotification;
  final VoidCallback? onNotification;
  final int notificationCount;
  final Widget? trailing;

  const AppTopBar({
    super.key,
    required this.title,
    this.showBack = true,
    this.onBack,
    this.showNotification = true,
    this.onNotification,
    this.controller,
    this.notificationCount = 0,
    this.trailing,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 8);

  @override
  Widget build(BuildContext context) {
    final notificationWidget = Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          icon: const Icon(
            Icons.notifications_outlined,
            color: AppColors.textPrimary,
          ),
          onPressed:
              onNotification ??
              () => Navigator.of(context).pushNamed('/notifications'),
        ),
        if (notificationCount > 0)
          Positioned(
            right: 6,
            top: 6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: AppColors.danger,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.surface, width: 1.5),
              ),
              constraints: const BoxConstraints(minWidth: 16),
              child: Text(
                notificationCount > 99 ? '99+' : '$notificationCount',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
      ],
    );

    return SafeArea(
      bottom: false,
      child: Container(
        height: preferredSize.height,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(bottom: BorderSide(color: AppColors.border)),
        ),
        child: Row(
          children: [
            if (showBack)
              IconButton(
                icon: const Icon(
                  Icons.arrow_back_ios_new_rounded,
                  size: 20,
                  color: AppColors.textPrimary,
                ),
                onPressed:
                    onBack ??
                    () {
                      if (controller != null) {
                        controller!.setIndex(0);
                      } else {
                        Navigator.of(context).maybePop();
                      }
                    },
              )
            else
              const SizedBox(width: 48),
            Expanded(
              child: Center(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'Pacifico',
                    fontSize: 20,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ),
            if (trailing != null && showNotification)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  notificationWidget,
                  SizedBox(width: 48, child: Center(child: trailing!)),
                ],
              )
            else if (trailing != null)
              SizedBox(width: 48, child: Center(child: trailing!))
            else if (showNotification)
              notificationWidget
            else
              const SizedBox(width: 48),
          ],
        ),
      ),
    );
  }
}
