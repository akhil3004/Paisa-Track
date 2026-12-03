import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../utils/date_helpers.dart';

class MonthSelector extends StatelessWidget {
  const MonthSelector({
    super.key,
    required this.month,
    required this.onChanged,
  });

  final DateTime month;
  final ValueChanged<DateTime> onChanged;

  void _shift(int delta) {
    onChanged(DateTime(month.year, month.month + delta, 1));
  }

  Future<void> _pickMonth(BuildContext context) async {
    final picked = await showMonthPicker(context, initialMonth: month);
    if (picked != null) {
      onChanged(DateTime(picked.year, picked.month, 1));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 50,
      decoration: BoxDecoration(
        color: AppColors.backgroundSecondary,
        borderRadius: BorderRadius.circular(AppRadii.medium),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => _shift(-1),
            tooltip: 'Previous month',
            icon: const Icon(Icons.chevron_left_rounded),
            color: AppColors.textSecondary,
          ),
          Expanded(
            child: TextButton.icon(
              onPressed: () => _pickMonth(context),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.textPrimary,
              ),
              icon: const Icon(
                Icons.calendar_month_rounded,
                size: 18,
                color: AppColors.primary,
              ),
              label: Text(
                AppDate.formatMonthYearDate(month),
                key: const ValueKey('month-selector-label'),
                style: Theme.of(context).textTheme.titleMedium,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          IconButton(
            onPressed: () => _shift(1),
            tooltip: 'Next month',
            icon: const Icon(Icons.chevron_right_rounded),
            color: AppColors.textSecondary,
          ),
        ],
      ),
    );
  }
}

Future<DateTime?> showMonthPicker(
  BuildContext context, {
  required DateTime initialMonth,
}) {
  return showDialog<DateTime>(
    context: context,
    builder: (context) => _MonthPickerDialog(
      initialMonth: DateTime(initialMonth.year, initialMonth.month, 1),
    ),
  );
}

class _MonthPickerDialog extends StatefulWidget {
  const _MonthPickerDialog({required this.initialMonth});

  final DateTime initialMonth;

  @override
  State<_MonthPickerDialog> createState() => _MonthPickerDialogState();
}

class _MonthPickerDialogState extends State<_MonthPickerDialog> {
  static const _monthNames = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  late int _year;
  late int _selectedMonth;

  @override
  void initState() {
    super.initState();
    _year = widget.initialMonth.year;
    _selectedMonth = widget.initialMonth.month;
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final now = DateTime.now();

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('Select month', style: textTheme.titleLarge),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: 'Close',
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  IconButton(
                    onPressed: () => setState(() => _year -= 1),
                    tooltip: 'Previous year',
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                  Expanded(
                    child: Text(
                      '$_year',
                      textAlign: TextAlign.center,
                      style: textTheme.headlineSmall,
                    ),
                  ),
                  IconButton(
                    onPressed: () => setState(() => _year += 1),
                    tooltip: 'Next year',
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: 12,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: AppSpacing.sm,
                  crossAxisSpacing: AppSpacing.sm,
                  childAspectRatio: 1.9,
                ),
                itemBuilder: (context, index) {
                  final month = index + 1;
                  final isSelected = month == _selectedMonth;
                  final isCurrent = _year == now.year && month == now.month;
                  return Material(
                    color: isSelected
                        ? AppColors.primary
                        : AppColors.backgroundSecondary,
                    borderRadius: BorderRadius.circular(AppRadii.medium),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppRadii.medium),
                      onTap: () {
                        setState(() => _selectedMonth = month);
                      },
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(AppRadii.medium),
                          border: Border.all(
                            color: isCurrent && !isSelected
                                ? AppColors.primary.withValues(alpha: 0.6)
                                : AppColors.divider,
                          ),
                        ),
                        child: Text(
                          _monthNames[index],
                          style: textTheme.titleSmall?.copyWith(
                            color: isSelected
                                ? AppColors.onPrimary
                                : AppColors.textPrimary,
                            fontWeight: isCurrent || isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: AppSpacing.xl),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        final picked = DateTime(now.year, now.month, 1);
                        Navigator.of(context).pop(picked);
                      },
                      child: const Text('This month'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: FilledButton(
                      onPressed: () {
                        Navigator.of(context)
                            .pop(DateTime(_year, _selectedMonth, 1));
                      },
                      child: const Text('Select'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
