import '../../../core/database/app_database.dart';
import '../../../core/utils/date_helpers.dart';
import '../../dashboard/models/dashboard_data.dart';

class CategorySlice {
  const CategorySlice({
    required this.categoryId,
    required this.categoryName,
    required this.amountPaise,
    this.color,
    this.icon,
  });

  final String categoryId;
  final String categoryName;
  final int amountPaise;
  final String? color;
  final String? icon;

  double shareOf(int totalPaise) {
    if (totalPaise <= 0) return 0;
    return amountPaise / totalPaise;
  }
}

class DailySpendPoint {
  const DailySpendPoint({required this.date, required this.expensePaise});

  final String date;
  final int expensePaise;
}

class MonthComparison {
  const MonthComparison({
    required this.monthKey,
    required this.incomePaise,
    required this.expensePaise,
  });

  final String monthKey;
  final int incomePaise;
  final int expensePaise;

  int get netPaise => incomePaise - expensePaise;
}

class AnalyticsRange {
  const AnalyticsRange({required this.start, required this.end, required this.label});

  final String start;
  final String end;
  final String label;
}

class AnalyticsData {
  const AnalyticsData({
    required this.range,
    required this.summary,
    required this.categorySlices,
    required this.dailySpend,
    required this.months,
    this.highestDay,
    this.budgetPaise,
  });

  final AnalyticsRange range;
  final MonthlySummary summary;
  final List<CategorySlice> categorySlices;
  final List<DailySpendPoint> dailySpend;
  final List<MonthComparison> months;
  final DailySpendPoint? highestDay;
  final int? budgetPaise;

  int get daysInRange =>
      AppDate.parseYmd(range.end).difference(AppDate.parseYmd(range.start)).inDays +
      1;

  /// Average daily expenditure over the whole selected range.
  int get averageDailyExpensePaise {
    final days = daysInRange;
    if (days <= 0 || summary.expensePaise <= 0) return 0;
    return (summary.expensePaise / days).round();
  }

  CategorySlice? get highestSpendingCategory =>
      categorySlices.isEmpty ? null : categorySlices.first;
}

class AnalyticsRepository {
  AnalyticsRepository(this._database);

  final AppDatabase _database;

  Future<AnalyticsData> load({
    required String start,
    required String end,
    String? label,
  }) async {
    final db = await _database.database;
    final rangeLabel =
        label ?? '${AppDate.formatForDisplay(start)} - ${AppDate.formatForDisplay(end)}';

    final summaryRows = await db.rawQuery(
      '''
      SELECT
        COALESCE(SUM(CASE WHEN type = 'income' THEN amount_paise ELSE 0 END), 0) AS income_paise,
        COALESCE(SUM(CASE WHEN type = 'expense' THEN amount_paise ELSE 0 END), 0) AS expense_paise,
        COUNT(*) AS transaction_count
      FROM transactions
      WHERE transaction_date BETWEEN ? AND ?
      ''',
      <Object?>[start, end],
    );
    final summaryRow = summaryRows.first;
    final summary = MonthlySummary(
      incomePaise: (summaryRow['income_paise'] as int?) ?? 0,
      expensePaise: (summaryRow['expense_paise'] as int?) ?? 0,
      transactionCount: (summaryRow['transaction_count'] as int?) ?? 0,
    );

    final categoryRows = await db.rawQuery(
      '''
      SELECT
        c.id AS category_id,
        c.name AS category_name,
        c.icon AS category_icon,
        c.color AS category_color,
        SUM(t.amount_paise) AS amount_paise
      FROM transactions t
      INNER JOIN categories c ON c.id = t.category_id
      WHERE t.type = 'expense' AND t.transaction_date BETWEEN ? AND ?
      GROUP BY c.id, c.name, c.icon, c.color
      ORDER BY amount_paise DESC, c.name COLLATE NOCASE ASC
      ''',
      <Object?>[start, end],
    );
    final categorySlices = categoryRows
        .map(
          (row) => CategorySlice(
            categoryId: row['category_id']! as String,
            categoryName: row['category_name']! as String,
            amountPaise: (row['amount_paise'] as int?) ?? 0,
            icon: row['category_icon'] as String?,
            color: row['category_color'] as String?,
          ),
        )
        .toList(growable: false);

    final dailyRows = await db.rawQuery(
      '''
      SELECT transaction_date, SUM(amount_paise) AS expense_paise
      FROM transactions
      WHERE type = 'expense' AND transaction_date BETWEEN ? AND ?
      GROUP BY transaction_date
      ORDER BY transaction_date ASC
      ''',
      <Object?>[start, end],
    );
    final dailySpend = dailyRows
        .map(
          (row) => DailySpendPoint(
            date: row['transaction_date']! as String,
            expensePaise: (row['expense_paise'] as int?) ?? 0,
          ),
        )
        .toList(growable: false);

    DailySpendPoint? highestDay;
    for (final point in dailySpend) {
      if (highestDay == null || point.expensePaise > highestDay.expensePaise) {
        highestDay = point;
      }
    }

    // Monthly comparisons anchored on the range's last month.
    final endParts = end.split('-');
    final endYear = int.parse(endParts[0]);
    final endMonth = int.parse(endParts[1]);
    const window = 6;
    final monthKeys = <String>[];
    for (var i = window - 1; i >= 0; i--) {
      final date = DateTime(endYear, endMonth - i, 1);
      monthKeys.add(AppDate.monthKeyFromDate(date));
    }
    final monthRows = await db.rawQuery(
      '''
      SELECT
        substr(transaction_date, 1, 7) AS month_key,
        COALESCE(SUM(CASE WHEN type = 'income' THEN amount_paise ELSE 0 END), 0) AS income_paise,
        COALESCE(SUM(CASE WHEN type = 'expense' THEN amount_paise ELSE 0 END), 0) AS expense_paise
      FROM transactions
      WHERE transaction_date BETWEEN ? AND ?
      GROUP BY month_key
      ''',
      <Object?>[
        '${monthKeys.first}-01',
        AppDate.lastDayOfMonth(DateTime(endYear, endMonth, 1)),
      ],
    );
    final byMonth = <String, MonthComparison>{};
    for (final row in monthRows) {
      final key = row['month_key']! as String;
      byMonth[key] = MonthComparison(
        monthKey: key,
        incomePaise: (row['income_paise'] as int?) ?? 0,
        expensePaise: (row['expense_paise'] as int?) ?? 0,
      );
    }
    final months = <MonthComparison>[
      for (final key in monthKeys)
        byMonth[key] ??
            MonthComparison(monthKey: key, incomePaise: 0, expensePaise: 0),
    ];

    final budgetRows = await db.rawQuery(
      '''
      SELECT amount_paise FROM budgets
      WHERE category_id IS NULL AND month = substr(?, 1, 7)
      LIMIT 1
      ''',
      <Object?>[end],
    );
    final budgetPaise = budgetRows.isEmpty
        ? null
        : (budgetRows.first['amount_paise'] as int?);

    return AnalyticsData(
      range: AnalyticsRange(start: start, end: end, label: rangeLabel),
      summary: summary,
      categorySlices: categorySlices,
      dailySpend: dailySpend,
      months: months,
      highestDay: highestDay,
      budgetPaise: budgetPaise,
    );
  }
}

/// Presets used by the analytics screen.
enum AnalyticsPreset {
  thisMonth(label: 'This month'),
  last3Months(label: '3 months'),
  last6Months(label: '6 months'),
  thisYear(label: 'This year'),
  allTime(label: 'All time');

  const AnalyticsPreset({required this.label});

  final String label;

  /// Resolves the preset into an inclusive `YYYY-MM-DD` range.
  ({String start, String end, String label}) resolve(DateTime now) {
    switch (this) {
      case AnalyticsPreset.thisMonth:
        return (
          start: AppDate.firstDayOfMonth(now),
          end: AppDate.ymd(now),
          label: '${AppDate.formatMonthYearDate(now)} (to date)',
        );
      case AnalyticsPreset.last3Months:
        final start = DateTime(now.year, now.month - 2, 1);
        return (
          start: AppDate.firstDayOfMonth(start),
          end: AppDate.ymd(now),
          label: 'Last 3 months',
        );
      case AnalyticsPreset.last6Months:
        final start = DateTime(now.year, now.month - 5, 1);
        return (
          start: AppDate.firstDayOfMonth(start),
          end: AppDate.ymd(now),
          label: 'Last 6 months',
        );
      case AnalyticsPreset.thisYear:
        return (
          start: AppDate.ymd(DateTime(now.year, 1, 1)),
          end: AppDate.ymd(now),
          label: '${now.year} to date',
        );
      case AnalyticsPreset.allTime:
        return (start: '2000-01-01', end: AppDate.ymd(now), label: 'All time');
    }
  }
}
