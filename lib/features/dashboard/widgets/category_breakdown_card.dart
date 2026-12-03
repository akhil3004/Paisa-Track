import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/category_visuals.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/category_avatar.dart';
import '../../../core/widgets/section_header.dart';
import '../../../shared/models/transaction_type.dart';
import '../models/dashboard_data.dart';

class CategoryBreakdownCard extends StatelessWidget {
  const CategoryBreakdownCard({
    super.key,
    required this.categories,
    required this.totalExpensePaise,
    this.maxItems = 5,
  });

  final List<CategorySpending> categories;
  final int totalExpensePaise;
  final int maxItems;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final visible = categories.take(maxItems).toList(growable: false);
    final remaining = categories.length - visible.length;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(
            title: 'Spending by category',
            subtitle: 'Where your money went',
          ),
          const SizedBox(height: AppSpacing.lg),
          for (var index = 0; index < visible.length; index++) ...[
            _CategoryRow(
              spending: visible[index],
              totalExpensePaise: totalExpensePaise,
            ),
            if (index < visible.length - 1)
              const SizedBox(height: AppSpacing.lg),
          ],
          if (remaining > 0) ...[
            const SizedBox(height: AppSpacing.lg),
            Text(
              '+ $remaining more ${remaining == 1 ? 'category' : 'categories'}',
              style: textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({required this.spending, required this.totalExpensePaise});

  final CategorySpending spending;
  final int totalExpensePaise;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final accent = CategoryVisuals.colorFor(
      spending.color,
      TransactionType.expense,
    );
    final share = spending.shareOf(totalExpensePaise);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CategoryAvatar(
          icon: spending.icon,
          color: spending.color,
          type: TransactionType.expense,
          size: 40,
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      spending.categoryName,
                      style: textTheme.titleSmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    AppMoney.format(spending.amountPaise, showPaise: false),
                    style: textTheme.titleSmall?.copyWith(
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: share.clamp(0, 1),
                  minHeight: 5,
                  backgroundColor: AppColors.backgroundSecondary,
                  valueColor: AlwaysStoppedAnimation<Color>(accent),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                '${(share * 100).toStringAsFixed(share < 0.1 ? 1 : 0)}% of expenses'
                '  ·  ${spending.transactionCount} ${spending.transactionCount == 1 ? 'entry' : 'entries'}',
                style: textTheme.labelSmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
