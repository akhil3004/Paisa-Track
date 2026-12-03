import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/month_selector.dart';
import '../../../shared/providers/app_providers.dart';
import '../models/dashboard_data.dart';
import '../providers/dashboard_providers.dart';
import '../widgets/budget_progress_card.dart';
import '../widgets/category_breakdown_card.dart';
import '../widgets/dashboard_summary_card.dart';
import '../widgets/quick_stats_row.dart';
import '../widgets/recent_transactions_list.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(dashboardDataProvider);
    try {
      await ref.read(dashboardDataProvider.future);
    } catch (_) {
      // The error state is rendered by the provider listener.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = ref.watch(selectedMonthProvider);
    final dashboard = ref.watch(dashboardDataProvider);

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: AppColors.primary,
        backgroundColor: AppColors.card,
        onRefresh: () => _refresh(ref),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.lg,
            AppSpacing.xl,
            AppSpacing.xxl,
          ),
          children: [
            const _DashboardHeader(),
            const SizedBox(height: AppSpacing.xl),
            MonthSelector(
              month: month,
              onChanged: (selected) {
                ref.read(selectedMonthProvider.notifier).setMonth(selected);
              },
            ),
            const SizedBox(height: AppSpacing.xl),
            dashboard.when(
              loading: () => const _DashboardLoading(),
              error: (error, stackTrace) => _DashboardError(
                onRetry: () => ref.invalidate(dashboardDataProvider),
              ),
              data: (data) => _DashboardContent(data: data, month: month),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashboardHeader extends StatelessWidget {
  const _DashboardHeader();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        Container(
          height: 46,
          width: 46,
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(AppRadii.medium),
            border: Border.all(
              color: AppColors.primary.withValues(alpha: 0.25),
            ),
          ),
          child: const Icon(
            Icons.currency_rupee_rounded,
            color: AppColors.primary,
            size: 23,
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('PaisaTrack', style: textTheme.headlineSmall),
              const SizedBox(height: 1),
              Text(
                'Your money, clearly.',
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        Tooltip(
          message: 'All data stays on this device',
          child: Container(
            height: 36,
            width: 36,
            decoration: BoxDecoration(
              color: AppColors.backgroundSecondary,
              borderRadius: BorderRadius.circular(AppRadii.small),
              border: Border.all(color: AppColors.divider),
            ),
            child: const Icon(
              Icons.lock_outline_rounded,
              size: 18,
              color: AppColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}

class _DashboardContent extends StatelessWidget {
  const _DashboardContent({required this.data, required this.month});

  final DashboardData data;
  final DateTime month;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DashboardSummaryCard(data: data),
        const SizedBox(height: AppSpacing.lg),
        BudgetProgressCard(data: data),
        const SizedBox(height: AppSpacing.lg),
        if (!data.hasTransactions)
          AppCard(
            child: EmptyState(
              title: 'No activity in ${AppDate.formatMonthYearDate(month)}',
              message: 'Income and expenses recorded for this month will appear here.',
              icon: Icons.insights_rounded,
            ),
          )
        else ...[
          QuickStatsRow(data: data),
          const SizedBox(height: AppSpacing.lg),
          if (data.categorySpending.isNotEmpty) ...[
            CategoryBreakdownCard(
              categories: data.categorySpending,
              totalExpensePaise: data.summary.expensePaise,
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
          RecentTransactionsList(
            transactions: data.recentTransactions,
            onViewAll: () => context.go('/transactions'),
            onTapTransaction: (transaction) =>
                context.push('/transaction/${transaction.id}'),
          ),
        ],
      ],
    );
  }
}

class _DashboardLoading extends StatelessWidget {
  const _DashboardLoading();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        AppCard(
          child: SizedBox(
            height: 160,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(strokeWidth: 2.5),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Loading your finances…',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        const AppCard(
          child: SizedBox(
            height: 64,
            child: Center(child: LinearProgressIndicator(minHeight: 6)),
          ),
        ),
      ],
    );
  }
}

class _DashboardError extends StatelessWidget {
  const _DashboardError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: EmptyState(
        title: 'Could not load your dashboard',
        message: 'Your saved records have not been changed. Please try loading again.',
        icon: Icons.warning_amber_rounded,
        actionLabel: 'Try again',
        onAction: onRetry,
      ),
    );
  }
}
