import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/category_visuals.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/category_avatar.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/month_selector.dart';
import '../../../core/widgets/section_header.dart';
import '../../../shared/models/transaction_type.dart';
import '../../../shared/providers/app_providers.dart';
import '../../categories/models/category.dart';
import '../../categories/providers/category_providers.dart';
import '../models/budget.dart';
import '../providers/budget_providers.dart';

class BudgetsScreen extends ConsumerWidget {
  const BudgetsScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(budgetMonthProvider);
    try {
      await ref.read(budgetMonthProvider.future);
    } catch (_) {
      // Error state is rendered by the provider listener.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = ref.watch(selectedMonthProvider);
    final budgetData = ref.watch(budgetMonthProvider);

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
            Text('Budgets', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 2),
            Text(
              'Plan overall and category spending limits.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.xl),
            MonthSelector(
              month: month,
              onChanged: (selected) {
                ref.read(selectedMonthProvider.notifier).setMonth(selected);
              },
            ),
            const SizedBox(height: AppSpacing.xl),
            budgetData.when(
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
                  title: 'Unable to load budgets',
                  message:
                      'Your saved records are safe. Please try loading again.',
                  icon: Icons.account_balance_wallet_rounded,
                  actionLabel: 'Retry',
                  onAction: () => ref.invalidate(budgetMonthProvider),
                ),
              ),
              data: (data) => _BudgetContent(
                data: data,
                onEditOverall: () => _editOverallBudget(context, ref, data),
                onAddCategory: () => _addCategoryBudget(context, ref, data),
                onEditCategory: (progress) =>
                    _editCategoryBudget(context, ref, data, progress),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editOverallBudget(
    BuildContext context,
    WidgetRef ref,
    BudgetMonthData data,
  ) async {
    final amount = await _askAmount(
      context,
      title: 'Monthly budget',
      label: 'Budget for ${AppDate.formatMonthYearDate(data.month)}',
      initialPaise: data.overallBudget?.amountPaise,
      allowDelete: data.overallBudget != null,
    );
    if (amount == null || !context.mounted) return;
    final monthKey = AppDate.monthKeyFromDate(data.month);
    try {
      if (amount == 0) {
        final id = data.overallBudget?.id;
        if (id != null) {
          await ref.read(budgetRepositoryProvider).delete(id);
        }
      } else {
        await ref.read(budgetRepositoryProvider).saveOverall(monthKey, amount);
      }
      ref.read(financialDataRevisionProvider.notifier).markChanged();
      if (!context.mounted) return;
      _toast(context, amount == 0 ? 'Monthly budget removed.' : 'Budget saved.');
    } catch (_) {
      if (!context.mounted) return;
      _toast(context, 'Could not save this budget. Please try again.',
          isError: true);
    }
  }

  Future<void> _addCategoryBudget(
    BuildContext context,
    WidgetRef ref,
    BudgetMonthData data,
  ) async {
    final categories = await ref.read(categoriesProvider.future);
    final budgeted = data.categoryBudgets
        .map((item) => item.budget.categoryId)
        .whereType<String>()
        .toSet();
    final available = categories
        .where((category) =>
            category.type == TransactionType.expense &&
            !budgeted.contains(category.id))
        .toList(growable: false);
    if (available.isEmpty || !context.mounted) {
      if (context.mounted) {
        _toast(context, 'Every expense category already has a budget.');
      }
      return;
    }

    final category = await showModalBottomSheet<Category>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => _CategoryPickerSheet(categories: available),
    );
    if (category == null || !context.mounted) return;

    final amount = await _askAmount(
      context,
      title: '${category.name} budget',
      label: 'Monthly limit',
      initialPaise: null,
    );
    if (amount == null || amount == 0 || !context.mounted) return;
    try {
      await ref.read(budgetRepositoryProvider).saveCategory(
            AppDate.monthKeyFromDate(data.month),
            category.id,
            amount,
          );
      ref.read(financialDataRevisionProvider.notifier).markChanged();
      if (!context.mounted) return;
      _toast(context, '${category.name} budget saved.');
    } catch (_) {
      if (!context.mounted) return;
      _toast(context, 'Could not save this budget. Please try again.',
          isError: true);
    }
  }

  Future<void> _editCategoryBudget(
    BuildContext context,
    WidgetRef ref,
    BudgetMonthData data,
    CategoryBudgetProgress progress,
  ) async {
    final amount = await _askAmount(
      context,
      title: '${progress.categoryName} budget',
      label: 'Monthly limit',
      initialPaise: progress.budget.amountPaise,
      allowDelete: true,
    );
    if (amount == null || !context.mounted) return;
    try {
      if (amount == 0) {
        await ref.read(budgetRepositoryProvider).delete(progress.budget.id);
      } else {
        await ref.read(budgetRepositoryProvider).saveCategory(
              AppDate.monthKeyFromDate(data.month),
              progress.budget.categoryId!,
              amount,
            );
      }
      ref.read(financialDataRevisionProvider.notifier).markChanged();
      if (!context.mounted) return;
      _toast(context, amount == 0 ? 'Budget removed.' : 'Budget saved.');
    } catch (_) {
      if (!context.mounted) return;
      _toast(context, 'Could not save this budget. Please try again.',
          isError: true);
    }
  }

  /// Returns the entered paise, 0 when the user chooses to remove, or null on
  /// cancel.
  Future<int?> _askAmount(
    BuildContext context, {
    required String title,
    required String label,
    required int? initialPaise,
    bool allowDelete = false,
  }) {
    final controller = TextEditingController(
      text: initialPaise == null ? '' : AppMoney.formatForInput(initialPaise),
    );
    String? error;

    return showDialog<int>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setState) {
            return AlertDialog(
              title: Text(title),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    key: const Key('budget_amount_field'),
                    controller: controller,
                    autofocus: true,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: label,
                      prefixText: '${AppMoney.symbol} ',
                      errorText: error,
                    ),
                  ),
                  if (allowDelete) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Enter 0 to remove this budget.',
                      style: Theme.of(dialogContext).textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  key: const Key('budget_save_button'),
                  onPressed: () {
                    final parsed =
                        AppMoney.tryParseToPaise(controller.text);
                    if (parsed == null &&
                        controller.text.trim() != '0' &&
                        controller.text.trim().isNotEmpty) {
                      setState(() {
                        error = 'Enter a valid amount';
                      });
                      return;
                    }
                    if (parsed == null) {
                      // Explicit zero (remove) is allowed only when the user
                      // typed 0; empty input cancels.
                      if (controller.text.trim() == '0') {
                        Navigator.of(dialogContext).pop(0);
                        return;
                      }
                      setState(() => error = 'Enter an amount');
                      return;
                    }
                    Navigator.of(dialogContext).pop(parsed);
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    ).whenComplete(controller.dispose);
  }

  void _toast(BuildContext context, String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? AppColors.expense : null,
        ),
      );
  }
}

class _BudgetContent extends StatelessWidget {
  const _BudgetContent({
    required this.data,
    required this.onEditOverall,
    required this.onAddCategory,
    required this.onEditCategory,
  });

  final BudgetMonthData data;
  final VoidCallback onEditOverall;
  final VoidCallback onAddCategory;
  final ValueChanged<CategoryBudgetProgress> onEditCategory;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final monthLabel = AppDate.formatMonthYearDate(data.month);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (data.overallBudget == null)
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Monthly budget', style: textTheme.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'No overall budget set for $monthLabel.',
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.lg),
                FilledButton.icon(
                  key: const Key('budget_set_overall'),
                  onPressed: onEditOverall,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Set monthly budget'),
                ),
              ],
            ),
          )
        else
          _OverallBudgetCard(data: data, onEdit: onEditOverall),
        const SizedBox(height: AppSpacing.lg),
        SectionHeader(
          title: 'Category budgets',
          subtitle: 'Limits per expense category for $monthLabel',
          trailing: TextButton.icon(
            key: const Key('budget_add_category'),
            onPressed: onAddCategory,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Add'),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (data.categoryBudgets.isEmpty)
          AppCard(
            child: EmptyState(
              title: 'No category budgets',
              message:
                  'Set limits for categories like Food or Travel to track overspending.',
              icon: Icons.category_outlined,
              actionLabel: 'Add category budget',
              onAction: onAddCategory,
            ),
          )
        else
          for (final progress in data.categoryBudgets) ...[
            _CategoryBudgetCard(progress: progress, onEdit: () => onEditCategory(progress)),
            const SizedBox(height: AppSpacing.md),
          ],
      ],
    );
  }
}

class _OverallBudgetCard extends StatelessWidget {
  const _OverallBudgetCard({required this.data, required this.onEdit});

  final BudgetMonthData data;
  final VoidCallback onEdit;

  Color _color(double utilization) {
    if (utilization >= 1) return AppColors.expense;
    if (utilization >= 0.75) return AppColors.warning;
    return AppColors.income;
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final overall = data.overallBudget!;
    final utilization = data.overallUtilization ?? 0;
    final remaining = data.overallRemainingPaise ?? 0;
    final color = _color(utilization);

    return AppCard(
      onTap: onEdit,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Monthly budget', style: textTheme.titleMedium),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  remaining < 0 ? 'Over budget' : 'On track',
                  style: textTheme.labelSmall?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              const Icon(Icons.edit_rounded, size: 16),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                AppMoney.format(data.totalExpensePaise, showPaise: false),
                style: textTheme.headlineSmall?.copyWith(color: color),
              ),
              const SizedBox(width: 4),
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  'of ${AppMoney.format(overall.amountPaise, showPaise: false)}',
                  style: textTheme.bodySmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: utilization.clamp(0, 1),
              minHeight: 8,
              backgroundColor: AppColors.backgroundSecondary,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            remaining >= 0
                ? '${AppMoney.format(remaining, showPaise: false)} remaining'
                : '${AppMoney.format(remaining.abs(), showPaise: false)} over budget',
            style: textTheme.bodySmall?.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}

class _CategoryBudgetCard extends StatelessWidget {
  const _CategoryBudgetCard({required this.progress, required this.onEdit});

  final CategoryBudgetProgress progress;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final color = CategoryVisuals.colorFor(
      progress.categoryColor,
      TransactionType.expense,
    );
    final utilization = progress.utilization;
    final barColor = progress.isOverBudget
        ? AppColors.expense
        : utilization >= 0.75
            ? AppColors.warning
            : color;

    return AppCard(
      onTap: onEdit,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CategoryAvatar(
            icon: progress.categoryIcon,
            color: progress.categoryColor,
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
                        progress.categoryName,
                        style: textTheme.titleSmall,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      AppMoney.format(progress.spentPaise, showPaise: false),
                      style: textTheme.titleSmall,
                    ),
                    Text(
                      ' / ${AppMoney.format(progress.limitPaise, showPaise: false)}',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: utilization.clamp(0, 1),
                    minHeight: 6,
                    backgroundColor: AppColors.backgroundSecondary,
                    valueColor: AlwaysStoppedAnimation<Color>(barColor),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  progress.isOverBudget
                      ? '${AppMoney.format(progress.spentPaise - progress.limitPaise, showPaise: false)} over limit'
                      : '${AppMoney.format(progress.remainingPaise, showPaise: false)} left',
                  style: textTheme.labelSmall?.copyWith(
                    color: progress.isOverBudget
                        ? AppColors.expense
                        : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryPickerSheet extends StatelessWidget {
  const _CategoryPickerSheet({required this.categories});

  final List<Category> categories;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SafeArea(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 460),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.lg,
            AppSpacing.xl,
            AppSpacing.xl,
          ),
          children: [
            Text('Choose a category', style: textTheme.titleLarge),
            const SizedBox(height: AppSpacing.md),
            for (final category in categories)
              ListTile(
                key: Key('budget_category_${category.id}'),
                contentPadding: EdgeInsets.zero,
                leading: CategoryAvatar(
                  icon: category.icon,
                  color: category.color,
                  type: category.type,
                  size: 40,
                ),
                title: Text(category.name),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).pop(category),
              ),
          ],
        ),
      ),
    );
  }
}
