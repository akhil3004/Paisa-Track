import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../shared/models/transaction_preview.dart';
import '../models/dashboard_data.dart';

class DashboardRepository {
  DashboardRepository(this._database);

  final AppDatabase _database;

  Future<MonthlySummary> loadMonthlySummary(DateTime month) async {
    final db = await _database.database;
    final monthStart = AppDate.firstDayOfMonth(month);
    final monthEnd = AppDate.lastDayOfMonth(month);
    final rows = await db.rawQuery(
      '''
      SELECT
        COALESCE(SUM(CASE WHEN type = 'income' THEN amount_paise ELSE 0 END), 0) AS income_paise,
        COALESCE(SUM(CASE WHEN type = 'expense' THEN amount_paise ELSE 0 END), 0) AS expense_paise,
        COUNT(*) AS transaction_count
      FROM transactions
      WHERE transaction_date BETWEEN ? AND ?
      ''',
      <Object?>[monthStart, monthEnd],
    );
    if (rows.isEmpty) return MonthlySummary.empty;
    final row = rows.first;
    return MonthlySummary(
      incomePaise: (row['income_paise'] as int?) ?? 0,
      expensePaise: (row['expense_paise'] as int?) ?? 0,
      transactionCount: (row['transaction_count'] as int?) ?? 0,
    );
  }

  Future<DashboardData> loadDashboard(DateTime month, {DateTime? now}) async {
    final db = await _database.database;
    final current = now ?? DateTime.now();
    final monthStart = AppDate.firstDayOfMonth(month);
    final monthEnd = AppDate.lastDayOfMonth(month);
    final monthKey = AppDate.monthKey(monthStart);

    final summary = await loadMonthlySummary(month);

    final categoryRows = await db.rawQuery(
      '''
      SELECT
        c.id AS category_id,
        c.name AS category_name,
        c.icon AS category_icon,
        c.color AS category_color,
        SUM(t.amount_paise) AS amount_paise,
        COUNT(t.id) AS transaction_count
      FROM transactions t
      INNER JOIN categories c ON c.id = t.category_id
      WHERE t.type = 'expense' AND t.transaction_date BETWEEN ? AND ?
      GROUP BY c.id, c.name, c.icon, c.color
      ORDER BY amount_paise DESC, c.name COLLATE NOCASE ASC
      ''',
      <Object?>[monthStart, monthEnd],
    );

    final categorySpending = categoryRows
        .map(
          (row) => CategorySpending(
            categoryId: row['category_id']! as String,
            categoryName: row['category_name']! as String,
            amountPaise: (row['amount_paise'] as int?) ?? 0,
            transactionCount: (row['transaction_count'] as int?) ?? 0,
            icon: row['category_icon'] as String?,
            color: row['category_color'] as String?,
          ),
        )
        .toList(growable: false);

    final recentRows = await db.rawQuery(
      '''
      SELECT
        t.id, t.type, t.title, t.amount_paise, t.transaction_date,
        t.category_id, t.person_name, t.payment_method,
        c.name AS category_name, c.icon AS category_icon, c.color AS category_color
      FROM transactions t
      INNER JOIN categories c ON c.id = t.category_id
      WHERE t.transaction_date BETWEEN ? AND ?
      ORDER BY t.transaction_date DESC, t.created_at DESC
      LIMIT 5
      ''',
      <Object?>[monthStart, monthEnd],
    );

    final recentTransactions = recentRows
        .map(TransactionPreview.fromMap)
        .toList(growable: false);

    final lifetimeRows = await db.rawQuery('''
      SELECT
        COALESCE(SUM(CASE WHEN type = 'income' THEN amount_paise ELSE 0 END), 0) AS income_paise,
        COALESCE(SUM(CASE WHEN type = 'expense' THEN amount_paise ELSE 0 END), 0) AS expense_paise
      FROM transactions
      ''');
    final lifetimeMap = lifetimeRows.isEmpty
        ? const <String, Object?>{}
        : lifetimeRows.first;
    final lifetimeIncome = (lifetimeMap['income_paise'] as int?) ?? 0;
    final lifetimeExpense = (lifetimeMap['expense_paise'] as int?) ?? 0;

    final openingBalance = await _readIntSetting(
      db,
      'opening_balance_paise',
      fallback: 0,
    );

    final budgetRows = await db.query(
      'budgets',
      columns: <String>['amount_paise'],
      where: 'month = ? AND category_id IS NULL',
      whereArgs: <Object?>[monthKey],
      limit: 1,
    );
    final overallBudget = budgetRows.isEmpty
        ? null
        : (budgetRows.first['amount_paise'] as int?);

    return DashboardData(
      month: DateTime(month.year, month.month, 1),
      summary: summary,
      categorySpending: categorySpending,
      recentTransactions: recentTransactions,
      openingBalancePaise: openingBalance,
      currentBalancePaise: openingBalance + lifetimeIncome - lifetimeExpense,
      daysConsidered: _daysConsidered(month, current),
      overallBudgetPaise: overallBudget,
    );
  }

  int _daysConsidered(DateTime month, DateTime now) {
    final selected = DateTime(month.year, month.month, 1);
    final current = DateTime(now.year, now.month, 1);
    if (selected.isAfter(current)) return 0;
    if (selected.isAtSameMomentAs(current)) return now.day;
    return AppDate.daysInMonth(month.year, month.month);
  }

  Future<int> _readIntSetting(
    Database db,
    String key, {
    required int fallback,
  }) async {
    final rows = await db.query(
      'app_settings',
      columns: <String>['value'],
      where: 'key = ?',
      whereArgs: <Object?>[key],
      limit: 1,
    );
    if (rows.isEmpty) return fallback;
    return int.tryParse(rows.first['value'] as String? ?? '') ?? fallback;
  }
}
