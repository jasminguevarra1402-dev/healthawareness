import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

/// A single notification / teacher-post list tile used in
/// [NotificationPage] and the student dashboard's messages section.
class NotificationTile extends StatelessWidget {
  final String message;
  final String? badge;        // e.g. "Quote" | "Reminder" | "Tips"
  final String? dateLabel;
  final bool isRead;
  final VoidCallback? onTap;

  const NotificationTile({
    super.key,
    required this.message,
    this.badge,
    this.dateLabel,
    this.isRead = true,
    this.onTap,
  });

  Color get _badgeBg {
    switch (badge?.toLowerCase()) {
      case 'reminder':
        return AppColors.vanillaCream;
      case 'quote':
      case 'tips':
        return AppColors.softPurple;
      default:
        return AppColors.softTeal;
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isRead ? AppColors.surface : AppColors.softPurple.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
          boxShadow: const [
            BoxShadow(
              blurRadius: 6,
              color: AppColors.cardShadow,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!isRead)
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.only(top: 5, right: 8),
                decoration: const BoxDecoration(
                  color: AppColors.accent,
                  shape: BoxShape.circle,
                ),
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (badge != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: _badgeBg,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        badge!,
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.darkPrimary,
                        ),
                      ),
                    ),
                  Text(
                    message,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13,
                      color: AppColors.darkPrimary,
                      fontWeight:
                          isRead ? FontWeight.w400 : FontWeight.w500,
                    ),
                  ),
                  if (dateLabel != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      dateLabel!,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
