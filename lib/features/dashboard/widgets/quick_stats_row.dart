import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/widgets/app_card.dart';
import '../models/dashboard_data.dart';

class QuickStatsRow extends StatelessWidget {
  const QuickStatsRow({super.key, required this.data});

  final DashboardData data;

  @override
  Widget build(BuildContext context) {
    final highest = data.highestSpendingCategory;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _QuickStatCard(
              icon: Icons.leaderboard_rounded,
              accent: AppColors.expense,
              label: 'Top category',
              value: highest?.categoryName ?? '—',
              detail: highest == null
                  ? 'No expenses yet'
                  : AppMoney.format(highest.amountPaise, showPaise: false),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: _QuickStatCard(
              icon: Icons.today_rounded,
              accent: AppColors.primary,
              label: 'Daily average',
              value: AppMoney.format(data.dailyAveragePaise, showPaise: false),
              detail: data.daysConsidered == 0
                  ? 'Not started'
                  : '${data.daysConsidered} ${data.daysConsidered == 1 ? 'day' : 'days'} considered',
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickStatCard extends StatelessWidget {
  const _QuickStatCard({
    required this.icon,
    required this.accent,
    required this.label,
    required this.value,
    required this.detail,
  });

  final IconData icon;
  final Color accent;
  final String label;
  final String value;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: textTheme.labelSmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            value,
            style: textTheme.titleMedium,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            detail,
            style: textTheme.labelSmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
