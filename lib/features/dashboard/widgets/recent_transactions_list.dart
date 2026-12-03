import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../core/widgets/amount_display.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/category_avatar.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/section_header.dart';
import '../../../shared/models/transaction_preview.dart';

class RecentTransactionsList extends StatelessWidget {
  const RecentTransactionsList({
    super.key,
    required this.transactions,
    this.onViewAll,
    this.onTapTransaction,
  });

  final List<TransactionPreview> transactions;
  final VoidCallback? onViewAll;
  final ValueChanged<TransactionPreview>? onTapTransaction;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.xl,
              AppSpacing.xl,
              AppSpacing.md,
            ),
            child: SectionHeader(
              title: 'Recent transactions',
              subtitle: 'Latest entries for this month',
              trailing: onViewAll == null
                  ? null
                  : TextButton(
                      onPressed: onViewAll,
                      child: const Text('View all'),
                    ),
            ),
          ),
          if (transactions.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.md,
                AppSpacing.xl,
                AppSpacing.xl,
              ),
              child: EmptyState(
                title: 'No transactions yet',
                message:
                    'Add an expense or income for any date to see it here.',
                icon: Icons.receipt_long_rounded,
              ),
            )
          else ...[
            for (var index = 0; index < transactions.length; index++) ...[
              _RecentTransactionTile(
                transaction: transactions[index],
                onTap: onTapTransaction == null
                    ? null
                    : () => onTapTransaction!(transactions[index]),
              ),
              if (index < transactions.length - 1)
                const Divider(
                  height: 1,
                  indent: AppSpacing.xl,
                  endIndent: AppSpacing.xl,
                ),
            ],
            const SizedBox(height: AppSpacing.sm),
          ],
        ],
      ),
    );
  }
}

class _RecentTransactionTile extends StatelessWidget {
  const _RecentTransactionTile({required this.transaction, this.onTap});

  final TransactionPreview transaction;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xl,
        vertical: AppSpacing.sm,
      ),
      leading: CategoryAvatar(
        icon: transaction.categoryIcon,
        color: transaction.categoryColor,
        type: transaction.type,
      ),
      title: Text(
        transaction.title,
        style: textTheme.titleSmall,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        [
          transaction.categoryName,
          if (transaction.personName != null &&
              transaction.personName!.trim().isNotEmpty)
            '• ${transaction.personName!.trim()}',
          '• ${AppDate.formatForDisplay(transaction.transactionDate)}',
        ].join(' '),
        style: textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
        overflow: TextOverflow.ellipsis,
      ),
      trailing: AmountDisplay(
        amountPaise: transaction.amountPaise,
        type: transaction.type,
        showSign: true,
      ),
    );
  }
}
