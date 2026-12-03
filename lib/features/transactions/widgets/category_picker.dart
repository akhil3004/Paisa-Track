import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/category_visuals.dart';
import '../../categories/models/category.dart';

class CategoryPicker extends StatelessWidget {
  const CategoryPicker({
    super.key,
    required this.categories,
    required this.selectedId,
    required this.onSelected,
  });

  final List<Category> categories;
  final String? selectedId;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        for (final category in categories)
          _CategoryChip(
            category: category,
            selected: category.id == selectedId,
            labelStyle: textTheme.labelMedium,
            onTap: () => onSelected(category.id),
          ),
      ],
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.category,
    required this.selected,
    required this.labelStyle,
    required this.onTap,
  });

  final Category category;
  final bool selected;
  final TextStyle? labelStyle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = CategoryVisuals.colorFor(category.color, category.type);
    return ChoiceChip(
      key: ValueKey('transaction_category_${category.id}'),
      selected: selected,
      showCheckmark: false,
      onSelected: (_) => onTap(),
      avatar: Icon(
        CategoryVisuals.iconFor(category.icon, category.type),
        size: 17,
        color: selected ? accent : AppColors.textSecondary,
      ),
      label: Text(category.name),
      labelStyle: labelStyle?.copyWith(
        color: selected ? accent : AppColors.textSecondary,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
      ),
      backgroundColor: AppColors.backgroundSecondary,
      selectedColor: accent.withValues(alpha: 0.18),
      side: BorderSide(
        color: selected ? accent.withValues(alpha: 0.65) : AppColors.divider,
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(999)),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      visualDensity: VisualDensity.compact,
    );
  }
}
