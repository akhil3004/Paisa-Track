import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/widgets/amount_display.dart';
import '../../../core/widgets/app_card.dart';
import '../../../shared/models/transaction_type.dart';
import '../models/dashboard_data.dart';

class DashboardSummaryCard extends StatelessWidget {
  const DashboardSummaryCard({super.key, required this.data});

  final DashboardData data;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final balanceColor = data.currentBalancePaise < 0
        ? AppColors.expense
        : AppColors.textPrimary;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                height: 34,
                width: 34,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(AppRadii.small),
                ),
                child: const Icon(
                  Icons.account_balance_wallet_rounded,
                  size: 18,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  'Current balance',
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: AppColors.income.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Offline',
                  style: textTheme.labelSmall?.copyWith(
                    color: AppColors.income,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            AppMoney.format(data.currentBalancePaise, showPaise: false),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.displaySmall?.copyWith(
              color: balanceColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            data.openingBalancePaise == 0
                ? 'Opening balance not set'
                : 'Includes opening balance of ${AppMoney.format(data.openingBalancePaise, showPaise: false)}',
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
            child: Divider(),
          ),
          Row(
            children: [
              Expanded(
                child: _SummaryMetric(
                  label: 'Income',
                  amountPaise: data.summary.incomePaise,
                  type: TransactionType.income,
                  showSign: true,
                ),
              ),
              Container(
                height: 38,
                width: 1,
                color: AppColors.divider,
                margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              ),
              Expanded(
                child: _SummaryMetric(
                  label: 'Expenses',
                  amountPaise: data.summary.expensePaise,
                  type: TransactionType.expense,
                  showSign: true,
                ),
              ),
              Container(
                height: 38,
                width: 1,
                color: AppColors.divider,
                margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              ),
              Expanded(
                child: _SummaryMetric(
                  label: 'Net',
                  amountPaise: data.summary.netPaise,
                  type: data.summary.netPaise < 0
                      ? TransactionType.expense
                      : TransactionType.income,
                  showSign: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({
    required this.label,
    required this.amountPaise,
    required this.type,
    required this.showSign,
  });

  final String label;
  final int amountPaise;
  final TransactionType type;
  final bool showSign;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: textTheme.labelSmall?.copyWith(color: AppColors.textSecondary),
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: AmountDisplay(
            amountPaise: amountPaise,
            type: type,
            showSign: showSign,
            showPaise: false,
            style: textTheme.titleSmall,
          ),
        ),
      ],
    );
  }
}
