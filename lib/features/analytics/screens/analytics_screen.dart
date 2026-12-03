import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/category_visuals.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/section_header.dart';
import '../../../shared/models/transaction_type.dart';
import '../providers/analytics_providers.dart';
import '../repositories/analytics_repository.dart';

class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(analyticsDataProvider);
    try {
      await ref.read(analyticsDataProvider.future);
    } catch (_) {
      // Error state is rendered by the provider listener.
    }
  }

  Future<void> _pickCustomRange(BuildContext context, WidgetRef ref) async {
    final now = DateTime.now();
    final start = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(2000),
      lastDate: now,
      helpText: 'Range start',
    );
    if (start == null || !context.mounted) return;
    final end = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: start,
      lastDate: now,
      helpText: 'Range end',
    );
    if (end == null || !context.mounted) return;
    ref
        .read(analyticsSelectionProvider.notifier)
        .setCustomRange(AppDate.ymd(start), AppDate.ymd(end));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selection = ref.watch(analyticsSelectionProvider);
    final analytics = ref.watch(analyticsDataProvider);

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
            Text('Insights', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 2),
            Text(
              'Spending patterns across your records.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.xl),
            _PresetChips(
              selection: selection,
              onPresetSelected: (preset) =>
                  ref.read(analyticsSelectionProvider.notifier).setPreset(preset),
              onPickCustom: () => _pickCustomRange(context, ref),
            ),
            const SizedBox(height: AppSpacing.xl),
            analytics.when(
              loading: () => const AppCard(
                child: SizedBox(
                  height: 160,
                  child: Center(
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  ),
                ),
              ),
              error: (error, stackTrace) => AppCard(
                child: EmptyState(
                  title: 'Unable to load insights',
                  message: 'Your saved records are safe. Please try again.',
                  icon: Icons.insights_rounded,
                  actionLabel: 'Retry',
                  onAction: () => ref.invalidate(analyticsDataProvider),
                ),
              ),
              data: (data) {
                if (!data.hasTransactions) {
                  return AppCard(
                    child: EmptyState(
                      title: 'No data for ${data.range.label}',
                      message:
                          'Add transactions in this period to see charts and trends.',
                      icon: Icons.query_stats_rounded,
                    ),
                  );
                }
                return _AnalyticsContent(data: data);
              },
            ),
          ],
        ),
      ),
    );
  }
}

extension on AnalyticsData {
  bool get hasTransactions => summary.transactionCount > 0;
}

class _PresetChips extends StatelessWidget {
  const _PresetChips({
    required this.selection,
    required this.onPresetSelected,
    required this.onPickCustom,
  });

  final AnalyticsSelection selection;
  final ValueChanged<AnalyticsPreset> onPresetSelected;
  final VoidCallback onPickCustom;

  @override
  Widget build(BuildContext context) {
    final isCustom = selection.customStart != null;
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        for (final preset in AnalyticsPreset.values)
          ChoiceChip(
            key: Key('analytics_preset_${preset.name}'),
            label: Text(preset.label),
            selected: !isCustom && selection.preset == preset,
            showCheckmark: false,
            onSelected: (_) => onPresetSelected(preset),
            labelStyle: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: !isCustom && selection.preset == preset
                  ? AppColors.primary
                  : AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
            backgroundColor: AppColors.backgroundSecondary,
            selectedColor: AppColors.primary.withValues(alpha: 0.16),
            side: BorderSide(
              color: !isCustom && selection.preset == preset
                  ? AppColors.primary.withValues(alpha: 0.6)
                  : AppColors.divider,
            ),
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(999)),
            ),
            visualDensity: VisualDensity.compact,
          ),
        ActionChip(
          key: const Key('analytics_custom_range'),
          avatar: const Icon(Icons.date_range_rounded, size: 16),
          label: Text(
            isCustom
                ? '${selection.customStart} → ${selection.customEnd}'
                : 'Custom range',
          ),
          onPressed: onPickCustom,
          labelStyle: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: isCustom ? AppColors.primary : AppColors.textSecondary,
          ),
          backgroundColor: AppColors.backgroundSecondary,
          side: BorderSide(
            color: isCustom
                ? AppColors.primary.withValues(alpha: 0.6)
                : AppColors.divider,
          ),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(999)),
          ),
          visualDensity: VisualDensity.compact,
        ),
      ],
    );
  }
}

class _AnalyticsContent extends StatelessWidget {
  const _AnalyticsContent({required this.data});

  final AnalyticsData data;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final income = data.summary.incomePaise;
    final expense = data.summary.expensePaise;
    final net = income - expense;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(data.range.label, style: textTheme.titleMedium),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: _Stat(
                      label: 'Income',
                      value: AppMoney.format(income, showPaise: false),
                      color: AppColors.income,
                    ),
                  ),
                  Expanded(
                    child: _Stat(
                      label: 'Expenses',
                      value: AppMoney.format(expense, showPaise: false),
                      color: AppColors.expense,
                    ),
                  ),
                  Expanded(
                    child: _Stat(
                      label: 'Net',
                      value: AppMoney.format(net, showPaise: false),
                      color: net < 0 ? AppColors.expense : AppColors.income,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              const Divider(),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: _Stat(
                      label: 'Avg / day',
                      value: AppMoney.format(
                        data.averageDailyExpensePaise,
                        showPaise: false,
                      ),
                      color: AppColors.primary,
                    ),
                  ),
                  Expanded(
                    child: _Stat(
                      label: 'Days',
                      value: '${data.daysInRange}',
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Expanded(
                    child: _Stat(
                      label: 'Entries',
                      value: '${data.summary.transactionCount}',
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (data.highestSpendingCategory != null) ...[
          AppCard(
            child: Row(
              children: [
                const Icon(
                  Icons.leaderboard_rounded,
                  color: AppColors.expense,
                  size: 20,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Highest spending category', style: textTheme.labelMedium),
                      const SizedBox(height: 2),
                      Text(
                        '${data.highestSpendingCategory!.categoryName} · '
                        '${AppMoney.format(data.highestSpendingCategory!.amountPaise, showPaise: false)}',
                        style: textTheme.titleSmall,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        if (data.categorySlices.isNotEmpty) ...[
          _CategoryPieCard(data: data),
          const SizedBox(height: AppSpacing.lg),
        ],
        if (data.dailySpend.isNotEmpty) ...[
          _DailySpendCard(data: data),
          const SizedBox(height: AppSpacing.lg),
        ],
        _MonthlyComparisonCard(months: data.months),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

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
          child: Text(
            value,
            maxLines: 1,
            style: textTheme.titleSmall?.copyWith(
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

class _CategoryPieCard extends StatelessWidget {
  const _CategoryPieCard({required this.data});

  final AnalyticsData data;

  @override
  Widget build(BuildContext context) {
    final total = data.summary.expensePaise;
    // Keep the chart readable: top 5 slices plus an "Others" bucket.
    final visible = data.categorySlices.take(5).toList(growable: false);
    final rest = data.categorySlices.skip(5).toList(growable: false);
    final restTotal = rest.fold<int>(0, (sum, item) => sum + item.amountPaise);

    final sections = <PieChartSectionData>[
      for (final slice in visible)
        PieChartSectionData(
          value: slice.amountPaise.toDouble(),
          color: CategoryVisuals.colorFor(slice.color, TransactionType.expense),
          radius: 54,
          showTitle: false,
        ),
      if (restTotal > 0)
        PieChartSectionData(
          value: restTotal.toDouble(),
          color: AppColors.surfaceElevated,
          radius: 54,
          showTitle: false,
        ),
    ];

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(
            title: 'Spending by category',
            subtitle: 'Share of total expenses',
          ),
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            height: 180,
            child: Row(
              children: [
                Expanded(
                  child: PieChart(
                    PieChartData(
                      sections: sections,
                      centerSpaceRadius: 46,
                      centerSpaceColor: AppColors.backgroundSecondary,
                      sectionsSpace: 3,
                    ),
                    duration: Duration.zero,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                SizedBox(
                  width: 150,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (final slice in visible) ...[
                        _LegendRow(
                          color: CategoryVisuals.colorFor(
                            slice.color,
                            TransactionType.expense,
                          ),
                          label: slice.categoryName,
                          share: slice.shareOf(total),
                        ),
                        const SizedBox(height: 6),
                      ],
                      if (restTotal > 0)
                        _LegendRow(
                          color: AppColors.surfaceElevated,
                          label: 'Others (${rest.length})',
                          share: restTotal / (total == 0 ? 1 : total),
                        ),
                    ],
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

class _LegendRow extends StatelessWidget {
  const _LegendRow({
    required this.color,
    required this.label,
    this.share,
  });

  final Color color;
  final String label;
  final double? share;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            style: textTheme.labelSmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (share != null) ...[
          const SizedBox(width: 4),
          Text(
            '${(share! * 100).round()}%',
            style: textTheme.labelSmall?.copyWith(
              color: AppColors.textSecondary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ],
    );
  }
}

class _DailySpendCard extends StatelessWidget {
  const _DailySpendCard({required this.data});

  final AnalyticsData data;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final points = data.dailySpend;
    final maxY = points.fold<double>(
      0,
      (max, point) => point.expensePaise > max ? point.expensePaise.toDouble() : max,
    );

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(
            title: 'Daily spending',
            subtitle: 'Expenses on each active day',
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            height: 190,
            child: BarChart(
              BarChartData(
                maxY: maxY <= 0 ? 100 : maxY * 1.15,
                gridData: const FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: _gridLine,
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 54,
                      getTitlesWidget: (value, meta) => Text(
                        _compact(value),
                        style: textTheme.labelSmall,
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 26,
                      getTitlesWidget: (value, meta) {
                        final index = value.toInt();
                        if (index < 0 || index >= points.length) {
                          return const SizedBox.shrink();
                        }
                        // Show a sparse set of labels to avoid crowding.
                        final step = (points.length / 5).ceil().clamp(1, 30);
                        if (index % step != 0) return const SizedBox.shrink();
                        final day = int.tryParse(
                          points[index].date.substring(8),
                        );
                        return Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            day == null ? '' : '$day',
                            style: textTheme.labelSmall,
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: [
                  for (var i = 0; i < points.length; i++)
                    BarChartGroupData(
                      x: i,
                      barRods: [
                        BarChartRodData(
                          toY: points[i].expensePaise.toDouble(),
                          color: AppColors.expense,
                          width: points.length > 40 ? 3 : 8,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ],
                    ),
                ],
              ),
              duration: Duration.zero,
            ),
          ),
          if (data.highestDay != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              'Biggest day: ${AppDate.formatForDisplay(data.highestDay!.date)} · '
              '${AppMoney.format(data.highestDay!.expensePaise, showPaise: false)}',
              style: textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

FlLine _gridLine(double value) {
  return FlLine(
    color: AppColors.divider.withValues(alpha: 0.5),
    strokeWidth: 1,
  );
}

String _compact(double value) {
  final rupees = value / 100;
  if (rupees >= 100000) {
    return '${(rupees / 100000).toStringAsFixed(1)}L';
  }
  if (rupees >= 1000) {
    return '${(rupees / 1000).toStringAsFixed(rupees >= 10000 ? 0 : 1)}k';
  }
  return rupees.round().toString();
}

class _MonthlyComparisonCard extends StatelessWidget {
  const _MonthlyComparisonCard({required this.months});

  final List<MonthComparison> months;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final maxima = months.fold<double>(0, (max, month) {
      final value = month.incomePaise > month.expensePaise
          ? month.incomePaise
          : month.expensePaise;
      return value > max ? value.toDouble() : max;
    });

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(
            title: 'Monthly comparison',
            subtitle: 'Income versus expense, last 6 months',
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            height: 200,
            child: BarChart(
              BarChartData(
                maxY: maxima <= 0 ? 100 : maxima * 1.2,
                gridData: const FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: _gridLine,
                ),
                borderData: FlBorderData(show: false),
                barGroups: [
                  for (var i = 0; i < months.length; i++)
                    BarChartGroupData(
                      x: i,
                      barRods: [
                        BarChartRodData(
                          toY: months[i].incomePaise.toDouble(),
                          color: AppColors.income,
                          width: 9,
                          borderRadius: BorderRadius.circular(3),
                        ),
                        BarChartRodData(
                          toY: months[i].expensePaise.toDouble(),
                          color: AppColors.expense,
                          width: 9,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ],
                    ),
                ],
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 54,
                      getTitlesWidget: (value, meta) => Text(
                        _compact(value),
                        style: textTheme.labelSmall,
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 26,
                      getTitlesWidget: (value, meta) {
                        final index = value.toInt();
                        if (index < 0 || index >= months.length) {
                          return const SizedBox.shrink();
                        }
                        final key = months[index].monthKey;
                        return Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            AppDate.formatMonthYear(key).substring(0, 3),
                            style: textTheme.labelSmall,
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
              duration: Duration.zero,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              _LegendRow(color: AppColors.income, label: 'Income'),
              const SizedBox(width: AppSpacing.md),
              _LegendRow(color: AppColors.expense, label: 'Expenses'),
            ],
          ),
        ],
      ),
    );
  }
}
