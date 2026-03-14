import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

/// Circular avatar that shows an image if available, or initials as fallback.
///
/// Usage:
/// ```dart
/// ProfileAvatar(name: 'Justin Reyes', radius: 24)
/// ProfileAvatar(imageUrl: 'https://...', radius: 32)
/// ```
class ProfileAvatar extends StatelessWidget {
  final String? name;
  final String? imageUrl;
  final double radius;
  final Color backgroundColor;
  final Color textColor;
  final VoidCallback? onTap;

  const ProfileAvatar({
    super.key,
    this.name,
    this.imageUrl,
    this.radius = 24,
    this.backgroundColor = AppColors.softPurple,
    this.textColor = AppColors.darkPrimary,
    this.onTap,
  });

  String get _initials {
    if (name == null || name!.trim().isEmpty) return '?';
    final parts = name!.trim().split(RegExp(r'\s+'));
    if (parts.length == 1) {
      return parts[0][0].toUpperCase();
    }
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final Widget avatar = CircleAvatar(
      radius: radius,
      backgroundColor: backgroundColor,
      backgroundImage: (imageUrl != null && imageUrl!.isNotEmpty)
          ? NetworkImage(imageUrl!)
          : null,
      child: (imageUrl == null || imageUrl!.isEmpty)
          ? Text(
              _initials,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w700,
                fontSize: radius * 0.55,
                color: textColor,
              ),
            )
          : null,
    );

    if (onTap != null) {
      return GestureDetector(onTap: onTap, child: avatar);
    }
    return avatar;
  }
}
