import 'package:flutter/material.dart';

import '../../shared/models/transaction_type.dart';
import '../theme/app_colors.dart';
import '../utils/category_visuals.dart';

class CategoryAvatar extends StatelessWidget {
  const CategoryAvatar({
    super.key,
    required this.icon,
    required this.color,
    required this.type,
    this.size = 44,
  });

  final String? icon;
  final String? color;
  final TransactionType type;
  final double size;

  @override
  Widget build(BuildContext context) {
    final accent = CategoryVisuals.colorFor(color, type);
    return Container(
      height: size,
      width: size,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(size * 0.32),
        border: Border.all(color: accent.withValues(alpha: 0.25)),
      ),
      alignment: Alignment.center,
      child: Icon(
        CategoryVisuals.iconFor(icon, type),
        size: size * 0.48,
        color: accent,
      ),
    );
  }
}

class AppIconBadge extends StatelessWidget {
  const AppIconBadge({
    super.key,
    required this.icon,
    this.color = AppColors.primary,
    this.size = 42,
  });

  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: size,
      width: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      alignment: Alignment.center,
      child: Icon(icon, color: color, size: size * 0.48),
    );
  }
}
