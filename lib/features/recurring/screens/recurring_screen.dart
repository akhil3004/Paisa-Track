import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/amount_display.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/section_header.dart';
import '../../../shared/providers/app_providers.dart';
import '../models/recurring_rule.dart';
import '../providers/recurring_providers.dart';

class RecurringScreen extends ConsumerWidget {
  const RecurringScreen({super.key});

  Future<int> _runGeneration(WidgetRef ref) async {
    final repository = ref.read(recurringRepositoryProvider);
    final created = await repository.generateDue();
    ref.read(recurringRevisionProvider.notifier).markChanged();
    if (created > 0) {
      ref.read(financialDataRevisionProvider.notifier).markChanged();
    }
    return created;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rules = ref.watch(recurringRulesProvider);
    // Keep due entries generated whenever the screen is open.
    ref.watch(recurringGenerationProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Recurring transactions')),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primary,
          backgroundColor: AppColors.card,
          onRefresh: () async {
            await _runGeneration(ref);
            ref.invalidate(recurringRulesProvider);
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.lg,
              AppSpacing.xl,
              AppSpacing.xxl,
            ),
            children: [
              Text(
                'Rent, EMI, salary and subscriptions that record themselves.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.lg),
              rules.when(
                loading: () => const AppCard(
                  child: SizedBox(
                    height: 140,
                    child: Center(
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    ),
                  ),
                ),
                error: (error, stackTrace) => AppCard(
                  child: EmptyState(
                    title: 'Could not load recurring rules',
                    message: 'Your saved records are safe. Try again.',
                    icon: Icons.warning_amber_rounded,
                    actionLabel: 'Retry',
                    onAction: () => ref.invalidate(recurringRulesProvider),
                  ),
                ),
                data: (items) => items.isEmpty
                    ? AppCard(
                        child: EmptyState(
                          title: 'No recurring transactions',
                          message:
                              'Set up rent, EMI, gym, salary or subscriptions once and '
                              'PaisaTrack records them for you.',
                          icon: Icons.repeat_rounded,
                          actionLabel: 'Add recurring rule',
                          onAction: () => context.push('/recurring/new'),
                        ),
                      )
                    : _RuleList(
                        rules: items,
                        onChanged: () {
                          ref
                              .read(recurringRevisionProvider.notifier)
                              .markChanged();
                          ref
                              .read(financialDataRevisionProvider.notifier)
                              .markChanged();
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Add recurring rule',
        onPressed: () => context.push('/recurring/new'),
        child: const Icon(Icons.add_rounded),
      ),
    );
  }
}

class _RuleList extends ConsumerWidget {
  const _RuleList({required this.rules, required this.onChanged});

  final List<RecurringRule> rules;
  final VoidCallback onChanged;

  Future<void> _toggle(
    BuildContext context,
    WidgetRef ref,
    RecurringRule rule,
  ) async {
    try {
      await ref
          .read(recurringRepositoryProvider)
          .setActive(rule.id, !rule.isActive);
      onChanged();
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not update this rule. Please try again.'),
          backgroundColor: AppColors.expense,
        ),
      );
    }
  }

  Future<void> _skip(
    BuildContext context,
    WidgetRef ref,
    RecurringRule rule,
  ) async {
    try {
      await ref.read(recurringRepositoryProvider).skipNext(rule.id);
      onChanged();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Skipped. Next occurrence: ${AppDate.formatForDisplay(rule.nextDueDate)}.',
          ),
        ),
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not skip this rule. Please try again.'),
          backgroundColor: AppColors.expense,
        ),
      );
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    RecurringRule rule,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete recurring rule?'),
        content: const Text(
          'Future occurrences will stop being created. Transactions already '
          'generated from this rule are kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.expense,
              foregroundColor: AppColors.onPrimary,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await ref.read(recurringRepositoryProvider).delete(rule.id);
      onChanged();
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not delete this rule. Please try again.'),
          backgroundColor: AppColors.expense,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final activeCount = rules.where((rule) => rule.isActive).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: '$activeCount of ${rules.length} active',
          subtitle: 'Due entries are generated automatically on app start',
        ),
        const SizedBox(height: AppSpacing.md),
        for (final rule in rules) ...[
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      height: 36,
                      width: 36,
                      decoration: BoxDecoration(
                        color: (rule.type.isExpense
                                ? AppColors.expense
                                : AppColors.income)
                            .withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(AppRadii.small),
                      ),
                      child: Icon(
                        rule.type.isExpense
                            ? Icons.arrow_upward_rounded
                            : Icons.arrow_downward_rounded,
                        size: 18,
                        color: rule.type.isExpense
                            ? AppColors.expense
                            : AppColors.income,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            rule.title,
                            key: Key('recurring_title_${rule.id}'),
                            style: textTheme.titleSmall,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${rule.frequency.label} · starts ${AppDate.formatForDisplay(rule.startDate)}',
                            style: textTheme.bodySmall,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    AmountDisplay(
                      amountPaise: rule.amountPaise,
                      type: rule.type,
                      showSign: true,
                      showPaise: false,
                      style: textTheme.titleSmall,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: (rule.isActive
                                ? AppColors.income
                                : AppColors.textSecondary)
                            .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        rule.isActive ? 'Active' : 'Paused',
                        style: textTheme.labelSmall?.copyWith(
                          color: rule.isActive
                              ? AppColors.income
                              : AppColors.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        rule.isActive
                            ? 'Next: ${AppDate.formatForDisplay(rule.nextDueDate)}'
                            : rule.hasEnded
                            ? 'Schedule ended'
                            : 'Paused',
                        style: textTheme.labelSmall,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    PopupMenuButton<String>(
                      key: Key('recurring_menu_${rule.id}'),
                      tooltip: 'Rule actions',
                      icon: const Icon(Icons.more_vert_rounded, size: 20),
                      onSelected: (value) async {
                        switch (value) {
                          case 'edit':
                            context.push('/recurring/${rule.id}');
                          case 'toggle':
                            await _toggle(context, ref, rule);
                          case 'skip':
                            await _skip(context, ref, rule);
                          case 'delete':
                            await _confirmDelete(context, ref, rule);
                        }
                      },
                      itemBuilder: (menuContext) => [
                        const PopupMenuItem(
                          value: 'edit',
                          child: Text('Edit'),
                        ),
                        PopupMenuItem(
                          value: 'toggle',
                          child: Text(rule.isActive ? 'Pause' : 'Resume'),
                        ),
                        if (rule.isActive)
                          const PopupMenuItem(
                            value: 'skip',
                            child: Text('Skip next occurrence'),
                          ),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text(
                            'Delete',
                            style: TextStyle(color: AppColors.expense),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
      ],
    );
  }
}
