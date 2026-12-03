import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../core/widgets/amount_display.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/category_avatar.dart';
import '../../../shared/models/transaction_preview.dart';
import '../../../shared/models/transaction_type.dart';
import '../providers/calendar_providers.dart';

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  DateTime _visibleMonth = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    1,
  );
  DateTime? _selectedDate;

  @override
  void initState() {
    super.initState();
    _selectedDate = DateTime(
      DateTime.now().year,
      DateTime.now().month,
      DateTime.now().day,
    );
  }

  Future<void> _goToForm({DateTime? date, TransactionType? type}) async {
    final day = date ?? _selectedDate ?? DateTime.now();
    final dateStr = AppDate.ymd(day);
    final buffer = StringBuffer('/transaction/new?date=$dateStr');
    if (type != null) {
      buffer.write('&type=${type.dbValue}');
    }
    await context.push(buffer.toString());
  }

  @override
  Widget build(BuildContext context) {
    final calendar = ref.watch(calendarMonthProvider(_visibleMonth));
    final selectedDay = _selectedDate != null
        ? AppDate.ymd(_selectedDate!)
        : null;
    final dayDetails = selectedDay == null
        ? null
        : ref.watch(calendarDayProvider(selectedDay));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Calendar'),
        actions: [
          IconButton(
            tooltip: 'Add expense',
            onPressed: () => _goToForm(type: TransactionType.expense),
            icon: const Icon(Icons.remove_circle_outline_rounded),
          ),
          IconButton(
            tooltip: 'Add income',
            onPressed: () => _goToForm(type: TransactionType.income),
            icon: const Icon(Icons.add_circle_outline_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xl,
          AppSpacing.lg,
          AppSpacing.xl,
          AppSpacing.xxl,
        ),
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () {
                  setState(() {
                    _visibleMonth = DateTime(
                      _visibleMonth.year,
                      _visibleMonth.month - 1,
                      1,
                    );
                    if (_selectedDate != null) {
                      _selectedDate = DateTime(
                        _visibleMonth.year,
                        _visibleMonth.month,
                        1,
                      );
                    }
                  });
                },
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: Text(
                  DateFormat('MMMM yyyy').format(_visibleMonth),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton(
                onPressed: () {
                  setState(() {
                    _visibleMonth = DateTime(
                      _visibleMonth.year,
                      _visibleMonth.month + 1,
                      1,
                    );
                    if (_selectedDate != null) {
                      _selectedDate = DateTime(
                        _visibleMonth.year,
                        _visibleMonth.month,
                        1,
                      );
                    }
                  });
                },
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          calendar.when(
            loading: () => const AppCard(
              child: SizedBox(
                height: 320,
                child: Center(
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                ),
              ),
            ),
            error: (error, stackTrace) => AppCard(
              child: Column(
                children: [
                  Text(
                    'Could not load calendar',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  FilledButton(
                    onPressed: () =>
                        ref.invalidate(calendarMonthProvider(_visibleMonth)),
                    child: const Text('Try again'),
                  ),
                ],
              ),
            ),
            data: (days) {
              final first = days.first.date;
              final firstWeekday = first.weekday; // 1=Monday..7=Sunday
              final offset = firstWeekday - 1;
              final cells = <DateTime?>[
                for (var i = 0; i < offset; i++) null,
                ...days.map((day) => day.date),
              ];
              return AppCard(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  children: [
                    Row(
                      children: [
                        for (final label in const [
                          'Mon',
                          'Tue',
                          'Wed',
                          'Thu',
                          'Fri',
                          'Sat',
                          'Sun',
                        ])
                          Expanded(
                            child: Text(
                              label,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: cells.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 7,
                            mainAxisSpacing: AppSpacing.xs,
                            crossAxisSpacing: AppSpacing.xs,
                            childAspectRatio: 1,
                          ),
                      itemBuilder: (context, index) {
                        final date = cells[index];
                        if (date == null) return const SizedBox.shrink();
                        final key = AppDate.ymd(date);
                        final dayInfo = days.firstWhere(
                          (d) => AppDate.ymd(d.date) == key,
                        );
                        final isSelected =
                            _selectedDate != null &&
                            AppDate.isSameDay(_selectedDate!, date);
                        final hasIncome = dayInfo.incomePaise > 0;
                        final hasExpense = dayInfo.expensePaise > 0;
                        return Material(
                          color: isSelected
                              ? AppColors.primary.withValues(alpha: 0.22)
                              : AppColors.backgroundSecondary,
                          borderRadius: BorderRadius.circular(AppRadii.small),
                          child: InkWell(
                            key: Key('calendar_day_$key'),
                            borderRadius: BorderRadius.circular(AppRadii.small),
                            onTap: () {
                              setState(() {
                                _selectedDate = date;
                              });
                            },
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(
                                  AppRadii.small,
                                ),
                                border: Border.all(
                                  color: isSelected
                                      ? AppColors.primary
                                      : AppColors.divider,
                                ),
                              ),
                              padding: const EdgeInsets.all(4),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${date.day}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium
                                        ?.copyWith(
                                          color: AppColors.textPrimary,
                                          fontWeight: isSelected
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                        ),
                                  ),
                                  const Spacer(),
                                  Row(
                                    children: [
                                      if (hasIncome)
                                        Container(
                                          width: 5,
                                          height: 5,
                                          margin: const EdgeInsets.only(
                                            right: 2,
                                          ),
                                          decoration: const BoxDecoration(
                                            color: AppColors.income,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                      if (hasExpense)
                                        Container(
                                          width: 5,
                                          height: 5,
                                          decoration: const BoxDecoration(
                                            color: AppColors.expense,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: AppSpacing.xl),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Selected day',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              TextButton.icon(
                onPressed: () => _goToForm(),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add transaction'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (_selectedDate == null)
            const AppCard(child: Text('Tap a day to see its transactions.'))
          else
            dayDetails?.when(
                  loading: () => const AppCard(
                    child: SizedBox(
                      height: 100,
                      child: Center(
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      ),
                    ),
                  ),
                  error: (error, stackTrace) =>
                      const AppCard(child: Text('Could not load day details.')),
                  data: (items) {
                    if (items.isEmpty) {
                      return AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppDate.formatForDisplay(
                                AppDate.ymd(_selectedDate!),
                              ),
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              'No transactions on this day.',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      );
                    }
                    var income = 0;
                    var expense = 0;
                    for (final item in items) {
                      if (item.type.isExpense) {
                        expense += item.amountPaise;
                      } else {
                        income += item.amountPaise;
                      }
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AppCard(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.lg,
                            vertical: AppSpacing.lg,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      AppDate.formatForDisplay(
                                        AppDate.ymd(_selectedDate!),
                                      ),
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall,
                                    ),
                                    const SizedBox(height: AppSpacing.xs),
                                    Text(
                                      '${AppMoney.format(income, showPaise: false)} income  |  '
                                      '${AppMoney.format(expense, showPaise: false)} expenses',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              AmountDisplay(
                                amountPaise: income - expense,
                                type: income - expense < 0
                                    ? TransactionType.expense
                                    : TransactionType.income,
                                showSign: true,
                                showPaise: false,
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        AppCard(
                          padding: EdgeInsets.zero,
                          child: Column(
                            children: [
                              for (
                                var index = 0;
                                index < items.length;
                                index++
                              ) ...[
                                _CalendarTransactionTile(
                                  transaction: items[index],
                                ),
                                if (index < items.length - 1)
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
                  },
                ) ??
                const SizedBox.shrink(),
        ],
      ),
    );
  }
}

class _CalendarTransactionTile extends StatelessWidget {
  const _CalendarTransactionTile({required this.transaction});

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
