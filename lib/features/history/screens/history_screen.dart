import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../core/widgets/amount_display.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/category_avatar.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/month_selector.dart';
import '../../../shared/models/transaction_preview.dart';
import '../../../shared/models/transaction_type.dart';
import '../../categories/models/category.dart';
import '../../categories/providers/category_providers.dart';
import '../../dashboard/models/dashboard_data.dart';
import '../models/history_filter.dart';
import '../models/history_month_data.dart';
import '../providers/history_providers.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  static const _paymentMethods = <String>[
    'Cash',
    'UPI',
    'Card',
    'Bank Transfer',
    'Other',
  ];

  final _searchController = TextEditingController();
  Timer? _searchDebounce;
  bool _showFilters = false;

  @override
  void initState() {
    super.initState();
    _searchController.text = ref.read(historyFilterProvider).search;
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      ref.read(historyFilterProvider.notifier).setSearch(value);
    });
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    ref.read(historyFilterProvider.notifier).setSearch('');
  }

  void _resetFilters() {
    _searchDebounce?.cancel();
    _searchController.clear();
    ref.read(historyFilterProvider.notifier).reset();
  }

  Future<void> _refresh() async {
    ref.invalidate(historyDataProvider);
    try {
      await ref.read(historyDataProvider.future);
    } catch (_) {
      // Rendered by the provider's error state.
    }
  }

  Future<void> _pickCustomDate({required bool isStart}) async {
    final filter = ref.read(historyFilterProvider);
    final current = filter.anchor;
    final initial = isStart
        ? (filter.customStart != null
              ? AppDate.parseYmd(filter.customStart!)
              : current)
        : (filter.customEnd != null
              ? AppDate.parseYmd(filter.customEnd!)
              : current);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked == null || !mounted) return;
    final start = isStart
        ? picked
        : (filter.customStart != null
              ? AppDate.parseYmd(filter.customStart!)
              : picked);
    final end = isStart
        ? (filter.customEnd != null
              ? AppDate.parseYmd(filter.customEnd!)
              : picked)
        : picked;
    final safeStart = start.isAfter(end) ? end : start;
    final safeEnd = start.isAfter(end) ? start : end;
    ref.read(historyFilterProvider.notifier).setCustomRange(safeStart, safeEnd);
  }

  Future<void> _pickYear() async {
    final filter = ref.read(historyFilterProvider);
    final now = DateTime.now();
    final years = <int>[for (var year = now.year; year >= 2000; year--) year];
    if (!years.contains(filter.anchor.year)) {
      years.insert(0, filter.anchor.year);
      years.sort((a, b) => b.compareTo(a));
    }
    final selected = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Select year'),
        children: [
          SizedBox(
            width: 360,
            height: 320,
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: years.length,
              itemBuilder: (context, index) {
                final year = years[index];
                return ListTile(
                  title: Text('$year'),
                  trailing: year == filter.anchor.year
                      ? const Icon(
                          Icons.check_rounded,
                          color: AppColors.primary,
                        )
                      : null,
                  onTap: () => Navigator.of(context).pop(year),
                );
              },
            ),
          ),
        ],
      ),
    );
    if (selected == null || !mounted) return;
    ref.read(historyFilterProvider.notifier).setYear(selected);
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(historyFilterProvider);
    final history = ref.watch(historyDataProvider);

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: AppColors.primary,
        backgroundColor: AppColors.card,
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.lg,
            AppSpacing.xl,
            AppSpacing.xxl,
          ),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Transactions',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Every entry, organised by its transaction date.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  key: const Key('history_calendar_button'),
                  tooltip: 'Open calendar',
                  onPressed: () => context.push('/calendar'),
                  icon: const Icon(Icons.calendar_month_rounded),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            TextField(
              key: const Key('history_search_field'),
              controller: _searchController,
              onChanged: _onSearchChanged,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search title, notes, person, category',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: filter.search.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        onPressed: _clearSearch,
                        icon: const Icon(Icons.close_rounded),
                      ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('history_filter_toggle'),
                    onPressed: () {
                      setState(() => _showFilters = !_showFilters);
                    },
                    icon: Icon(
                      _showFilters
                          ? Icons.filter_list_off_rounded
                          : Icons.filter_list_rounded,
                    ),
                    label: Text(
                      filter.hasFilters ? 'Filters active' : 'Filters',
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Container(
                    height: 50,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    alignment: Alignment.centerLeft,
                    decoration: BoxDecoration(
                      color: AppColors.backgroundSecondary,
                      borderRadius: BorderRadius.circular(AppRadii.medium),
                      border: Border.all(color: AppColors.divider),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.date_range_rounded,
                          size: 18,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            filter.rangeLabel,
                            key: const Key('history_range_label'),
                            style: Theme.of(context).textTheme.labelMedium,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (_showFilters) ...[
              const SizedBox(height: AppSpacing.md),
              _HistoryFilterPanel(
                filter: filter,
                paymentMethods: _paymentMethods,
                onScopeChanged: (scope) {
                  ref.read(historyFilterProvider.notifier).setScope(scope);
                },
                onMonthChanged: (month) {
                  ref.read(historyFilterProvider.notifier).setMonth(month);
                },
                onPickYear: _pickYear,
                onPickStart: () => _pickCustomDate(isStart: true),
                onPickEnd: () => _pickCustomDate(isStart: false),
                onTypeChanged: (type) {
                  final controller = ref.read(historyFilterProvider.notifier);
                  controller.setType(type);
                  controller.setCategory(null);
                },
                onCategoryChanged: (categoryId) {
                  ref
                      .read(historyFilterProvider.notifier)
                      .setCategory(categoryId);
                },
                onPaymentChanged: (method) {
                  ref
                      .read(historyFilterProvider.notifier)
                      .setPaymentMethod(method);
                },
                onAmountsChanged: (min, max) {
                  ref
                      .read(historyFilterProvider.notifier)
                      .setAmountRange(min, max);
                },
                onReset: _resetFilters,
              ),
            ],
            const SizedBox(height: AppSpacing.xl),
            history.when(
              loading: () => const _HistoryLoading(),
              error: (error, stackTrace) => _HistoryError(
                onRetry: () => ref.invalidate(historyDataProvider),
              ),
              data: (data) => data.isEmpty
                  ? AppCard(
                      child: EmptyState(
                        title: filter.hasFilters
                            ? 'No matching transactions'
                            : 'No transactions in ${filter.rangeLabel}',
                        message: filter.hasFilters
                            ? 'Try widening the date range or clearing a filter.'
                            : 'Expenses and income for this period will appear here.',
                        icon: Icons.receipt_long_rounded,
                        actionLabel: filter.hasFilters ? 'Clear filters' : null,
                        onAction: filter.hasFilters ? _resetFilters : null,
                      ),
                    )
                  : _HistoryContent(
                      data: data,
                      filter: filter,
                      onLoadMore: () {
                        ref.read(historyFilterProvider.notifier).loadMore();
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryFilterPanel extends ConsumerWidget {
  const _HistoryFilterPanel({
    required this.filter,
    required this.paymentMethods,
    required this.onScopeChanged,
    required this.onMonthChanged,
    required this.onPickYear,
    required this.onPickStart,
    required this.onPickEnd,
    required this.onTypeChanged,
    required this.onCategoryChanged,
    required this.onPaymentChanged,
    required this.onAmountsChanged,
    required this.onReset,
  });

  final HistoryFilter filter;
  final List<String> paymentMethods;
  final ValueChanged<HistoryScope> onScopeChanged;
  final ValueChanged<DateTime> onMonthChanged;
  final VoidCallback onPickYear;
  final VoidCallback onPickStart;
  final VoidCallback onPickEnd;
  final ValueChanged<TransactionType?> onTypeChanged;
  final ValueChanged<String?> onCategoryChanged;
  final ValueChanged<String?> onPaymentChanged;
  final void Function(int? min, int? max) onAmountsChanged;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider);
    final visibleCategories = categories.maybeWhen(
      data: (items) {
        final type = filter.type;
        return type == null
            ? items
            : items.where((category) => category.type == type).toList();
      },
      orElse: () => const <Category>[],
    );
    final categoryValue =
        visibleCategories.any((category) => category.id == filter.categoryId)
        ? filter.categoryId
        : null;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Filter transactions',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              TextButton(
                key: const Key('history_reset_filters'),
                onPressed: onReset,
                child: const Text('Reset'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final scope in HistoryScope.values)
                ChoiceChip(
                  key: Key('history_scope_${scope.name}'),
                  label: Text(scope.label),
                  selected: filter.scope == scope,
                  onSelected: (_) => onScopeChanged(scope),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (filter.scope == HistoryScope.month)
            MonthSelector(month: filter.anchor, onChanged: onMonthChanged),
          if (filter.scope == HistoryScope.year)
            OutlinedButton.icon(
              key: const Key('history_select_year'),
              onPressed: onPickYear,
              icon: const Icon(Icons.event_rounded),
              label: Text('Year ${filter.anchor.year}'),
            ),
          if (filter.scope == HistoryScope.custom)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: const Key('history_start_date'),
                    onPressed: onPickStart,
                    child: Text(
                      filter.customStart == null
                          ? 'Start date'
                          : AppDate.formatForDisplay(filter.customStart!),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: OutlinedButton(
                    key: const Key('history_end_date'),
                    onPressed: onPickEnd,
                    child: Text(
                      filter.customEnd == null
                          ? 'End date'
                          : AppDate.formatForDisplay(filter.customEnd!),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
          const SizedBox(height: AppSpacing.lg),
          DropdownButtonFormField<TransactionType?>(
            key: const Key('history_type_filter'),
            initialValue: filter.type,
            decoration: const InputDecoration(labelText: 'Transaction type'),
            items: [
              const DropdownMenuItem<TransactionType?>(
                value: null,
                child: Text('All types'),
              ),
              for (final type in TransactionType.values)
                DropdownMenuItem<TransactionType?>(
                  value: type,
                  child: Text(type.label),
                ),
            ],
            onChanged: onTypeChanged,
          ),
          const SizedBox(height: AppSpacing.md),
          DropdownButtonFormField<String?>(
            key: const Key('history_category_filter'),
            initialValue: categoryValue,
            decoration: const InputDecoration(labelText: 'Category'),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('All categories'),
              ),
              for (final category in visibleCategories)
                DropdownMenuItem<String?>(
                  value: category.id,
                  child: Text(
                    filter.type == null
                        ? '${category.name} (${category.type.label})'
                        : category.name,
                  ),
                ),
            ],
            onChanged: onCategoryChanged,
          ),
          const SizedBox(height: AppSpacing.md),
          DropdownButtonFormField<String?>(
            key: const Key('history_payment_filter'),
            initialValue: paymentMethods.contains(filter.paymentMethod)
                ? filter.paymentMethod
                : null,
            decoration: const InputDecoration(labelText: 'Payment method'),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('All methods'),
              ),
              for (final method in paymentMethods)
                DropdownMenuItem<String?>(value: method, child: Text(method)),
            ],
            onChanged: onPaymentChanged,
          ),
          const SizedBox(height: AppSpacing.md),
          _AmountRangeFields(
            minPaise: filter.minAmountPaise,
            maxPaise: filter.maxAmountPaise,
            onApply: onAmountsChanged,
          ),
        ],
      ),
    );
  }
}

class _AmountRangeFields extends StatefulWidget {
  const _AmountRangeFields({
    required this.minPaise,
    required this.maxPaise,
    required this.onApply,
  });

  final int? minPaise;
  final int? maxPaise;
  final void Function(int? min, int? max) onApply;

  @override
  State<_AmountRangeFields> createState() => _AmountRangeFieldsState();
}

class _AmountRangeFieldsState extends State<_AmountRangeFields> {
  late final TextEditingController _minController;
  late final TextEditingController _maxController;

  @override
  void initState() {
    super.initState();
    _minController = TextEditingController(
      text: widget.minPaise == null
          ? ''
          : AppMoney.formatForInput(widget.minPaise!),
    );
    _maxController = TextEditingController(
      text: widget.maxPaise == null
          ? ''
          : AppMoney.formatForInput(widget.maxPaise!),
    );
  }

  @override
  void dispose() {
    _minController.dispose();
    _maxController.dispose();
    super.dispose();
  }

  void _apply() {
    final minRaw = _minController.text.trim();
    final maxRaw = _maxController.text.trim();
    final min = minRaw.isEmpty ? null : AppMoney.tryParseToPaise(minRaw);
    final max = maxRaw.isEmpty ? null : AppMoney.tryParseToPaise(maxRaw);
    if ((minRaw.isNotEmpty && min == null) ||
        (maxRaw.isNotEmpty && max == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter valid positive amounts.')),
      );
      return;
    }
    if (min != null && max != null && min > max) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Minimum amount cannot exceed maximum amount.'),
        ),
      );
      return;
    }
    widget.onApply(min, max);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: TextField(
            key: const Key('history_min_amount'),
            controller: _minController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Minimum'),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: TextField(
            key: const Key('history_max_amount'),
            controller: _maxController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Maximum'),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        IconButton.filledTonal(
          key: const Key('history_apply_amounts'),
          tooltip: 'Apply amount range',
          onPressed: _apply,
          icon: const Icon(Icons.check_rounded),
        ),
      ],
    );
  }
}

class _HistoryContent extends StatelessWidget {
  const _HistoryContent({
    required this.data,
    required this.filter,
    required this.onLoadMore,
  });

  final HistoryMonthData data;
  final HistoryFilter filter;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _MonthSummaryBar(summary: data.summary),
        const SizedBox(height: AppSpacing.sm),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          child: Text(
            '${data.matchedCount} ${data.matchedCount == 1 ? 'transaction' : 'transactions'}',
            key: const Key('history_result_count'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        for (var index = 0; index < data.groups.length; index++) ...[
          _DayGroupCard(group: data.groups[index]),
          if (index < data.groups.length - 1)
            const SizedBox(height: AppSpacing.lg),
        ],
        if (data.hasMore) ...[
          const SizedBox(height: AppSpacing.lg),
          OutlinedButton(
            key: const Key('history_load_more'),
            onPressed: onLoadMore,
            child: const Text('Load more'),
          ),
        ],
      ],
    );
  }
}

class _MonthSummaryBar extends StatelessWidget {
  const _MonthSummaryBar({required this.summary});

  final MonthlySummary summary;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.lg,
      ),
      child: Row(
        children: [
          Expanded(
            child: _SummaryTile(
              label: 'Income',
              amountPaise: summary.incomePaise,
              type: TransactionType.income,
            ),
          ),
          Container(
            width: 1,
            height: 34,
            color: AppColors.divider,
            margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          ),
          Expanded(
            child: _SummaryTile(
              label: 'Expenses',
              amountPaise: summary.expensePaise,
              type: TransactionType.expense,
            ),
          ),
          Container(
            width: 1,
            height: 34,
            color: AppColors.divider,
            margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          ),
          Expanded(
            child: _SummaryTile(
              label: 'Net',
              amountPaise: summary.netPaise,
              type: summary.netPaise < 0
                  ? TransactionType.expense
                  : TransactionType.income,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({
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

class _DayGroupCard extends StatelessWidget {
  const _DayGroupCard({required this.group});

  final DailyTransactionGroup group;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(
            left: AppSpacing.xs,
            right: AppSpacing.xs,
            bottom: AppSpacing.sm,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  AppDate.formatForDisplay(group.date),
                  style: textTheme.titleSmall,
                ),
              ),
              if (group.incomePaise > 0)
                Padding(
                  padding: const EdgeInsets.only(left: AppSpacing.sm),
                  child: AmountDisplay(
                    amountPaise: group.incomePaise,
                    type: TransactionType.income,
                    showSign: true,
                    showPaise: false,
                    style: textTheme.labelSmall,
                  ),
                ),
              if (group.expensePaise > 0)
                Padding(
                  padding: const EdgeInsets.only(left: AppSpacing.sm),
                  child: AmountDisplay(
                    amountPaise: group.expensePaise,
                    type: TransactionType.expense,
                    showSign: true,
                    showPaise: false,
                    style: textTheme.labelSmall,
                  ),
                ),
            ],
          ),
        ),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (
                var index = 0;
                index < group.transactions.length;
                index++
              ) ...[
                _TransactionTile(transaction: group.transactions[index]),
                if (index < group.transactions.length - 1)
                  const Divider(
                    height: 1,
                    indent: AppSpacing.xl,
                    endIndent: AppSpacing.xl,
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _TransactionTile extends StatelessWidget {
  const _TransactionTile({required this.transaction});

  final TransactionPreview transaction;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final details = <String>[
      transaction.categoryName,
      if (transaction.personName != null &&
          transaction.personName!.trim().isNotEmpty)
        transaction.personName!.trim(),
      if (transaction.paymentMethod != null &&
          transaction.paymentMethod!.trim().isNotEmpty)
        transaction.paymentMethod!.trim(),
    ];

    return ListTile(
      onTap: () => context.push('/transaction/${transaction.id}'),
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
        details.join('  |  '),
        style: textTheme.bodySmall,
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

class _HistoryLoading extends StatelessWidget {
  const _HistoryLoading();

  @override
  Widget build(BuildContext context) {
    return const AppCard(
      child: SizedBox(
        height: 140,
        child: Center(child: CircularProgressIndicator(strokeWidth: 2.5)),
      ),
    );
  }
}

class _HistoryError extends StatelessWidget {
  const _HistoryError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: EmptyState(
        title: 'Could not load transactions',
        message: 'Your saved records are safe. Please try loading them again.',
        icon: Icons.warning_amber_rounded,
        actionLabel: 'Try again',
        onAction: onRetry,
      ),
    );
  }
}
