import 'package:flutter/material.dart';

import '../../shared/models/transaction_type.dart';
import '../theme/app_colors.dart';
import 'amount_display.dart';
import 'app_card.dart';

class MonthTotalsCard extends StatelessWidget {
  const MonthTotalsCard({
    super.key,
    required this.incomePaise,
    required this.expensePaise,
    this.padding = const EdgeInsets.symmetric(
      horizontal: AppSpacing.lg,
      vertical: AppSpacing.lg,
    ),
  });

  final int incomePaise;
  final int expensePaise;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final net = incomePaise - expensePaise;
    return AppCard(
      padding: padding,
      child: Row(
        children: [
          Expanded(
            child: _Metric(
              label: 'Income',
              amountPaise: incomePaise,
              type: TransactionType.income,
            ),
          ),
          const _MetricDivider(),
          Expanded(
            child: _Metric(
              label: 'Expenses',
              amountPaise: expensePaise,
              type: TransactionType.expense,
            ),
          ),
          const _MetricDivider(),
          Expanded(
            child: _Metric(
              label: 'Net',
              amountPaise: net,
              type: net < 0 ? TransactionType.expense : TransactionType.income,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricDivider extends StatelessWidget {
  const _MetricDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 34,
      color: AppColors.divider,
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.amountPaise,
    required this.type,
  });

  final String label;
  final int amountPaise;
  final TransactionType type;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: textTheme.labelSmall),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: AmountDisplay(
            amountPaise: amountPaise,
            type: type,
            showSign: true,
            showPaise: false,
            style: textTheme.titleSmall,
          ),
        ),
      ],
    );
  }
}
