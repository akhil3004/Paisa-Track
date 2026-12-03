import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/seed_data.dart';
import '../../../core/utils/date_helpers.dart';
import '../models/budget.dart';

class BudgetRepository {
  BudgetRepository(this._database, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final AppDatabase _database;
  final DateTime Function() _clock;

  Future<BudgetMonthData> loadMonth(DateTime month) async {
    final db = await _database.database;
    final monthKey = AppDate.monthKeyFromDate(month);
    final start = AppDate.firstDayOfMonth(month);
    final end = AppDate.lastDayOfMonth(month);

    final budgetRows = await db.query(
      'budgets',
      where: 'month = ?',
      whereArgs: <Object?>[monthKey],
      orderBy: 'category_id IS NULL DESC, amount_paise DESC',
    );

    final expenseRows = await db.rawQuery(
      '''
      SELECT category_id, SUM(amount_paise) AS spent_paise
      FROM transactions
      WHERE type = 'expense' AND transaction_date BETWEEN ? AND ?
      GROUP BY category_id
      ''',
      <Object?>[start, end],
    );
    final spentByCategory = <String, int>{};
    var totalExpense = 0;
    for (final row in expenseRows) {
      final categoryId = row['category_id']! as String;
      final spent = (row['spent_paise'] as int?) ?? 0;
      spentByCategory[categoryId] = spent;
      totalExpense += spent;
    }

    Budget? overall;
    final categoryBudgets = <CategoryBudgetProgress>[];
    for (final row in budgetRows) {
      final budget = Budget.fromMap(row);
      if (budget.isOverall) {
        overall = budget;
        continue;
      }
      categoryBudgets.add(
        CategoryBudgetProgress(
          budget: budget,
          categoryName: await _categoryName(
            db,
            budget.categoryId!,
            fallback: 'Unknown category',
          ),
          categoryIcon: await _categoryField(
            db,
            budget.categoryId!,
            'icon',
          ),
          categoryColor: await _categoryField(
            db,
            budget.categoryId!,
            'color',
          ),
          spentPaise: spentByCategory[budget.categoryId] ?? 0,
        ),
      );
    }

    return BudgetMonthData(
      month: DateTime(month.year, month.month, 1),
      overallBudget: overall,
      totalExpensePaise: totalExpense,
      categoryBudgets: categoryBudgets,
    );
  }

  /// Creates or replaces the overall budget for [month].
  Future<Budget> saveOverall(String month, int amountPaise) {
    return _upsert(month: month, categoryId: null, amountPaise: amountPaise);
  }

  /// Creates or replaces a category budget for [month].
  Future<Budget> saveCategory(
    String month,
    String categoryId,
    int amountPaise,
  ) {
    return _upsert(
      month: month,
      categoryId: categoryId,
      amountPaise: amountPaise,
    );
  }

  Future<Budget> _upsert({
    required String month,
    required String? categoryId,
    required int amountPaise,
  }) async {
    if (amountPaise < 0) {
      throw ArgumentError.value(
        amountPaise,
        'amountPaise',
        'Budget cannot be negative.',
      );
    }
    if (!RegExp(r'^\d{4}-\d{2}$').hasMatch(month)) {
      throw ArgumentError.value(month, 'month', 'Expected YYYY-MM.');
    }
    final db = await _database.database;

    if (categoryId != null) {
      final exists = await db.query(
        'categories',
        columns: <String>['id'],
        where: 'id = ?',
        whereArgs: <Object?>[categoryId],
        limit: 1,
      );
      if (exists.isEmpty) {
        throw ArgumentError.value(
          categoryId,
          'categoryId',
          'Category does not exist.',
        );
      }
    }

    final existing = await db.query(
      'budgets',
      columns: <String>['id'],
      where: categoryId == null
          ? 'month = ? AND category_id IS NULL'
          : 'month = ? AND category_id = ?',
      whereArgs: categoryId == null
          ? <Object?>[month]
          : <Object?>[month, categoryId],
      limit: 1,
    );

    final now = _clock().toUtc().toIso8601String();
    if (existing.isNotEmpty) {
      final id = existing.first['id']! as String;
      await db.update(
        'budgets',
        <String, Object?>{
          'amount_paise': amountPaise,
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
      return Budget(
        id: id,
        categoryId: categoryId,
        amountPaise: amountPaise,
        month: month,
      );
    }

    final budget = Budget(
      id: generateId(),
      categoryId: categoryId,
      amountPaise: amountPaise,
      month: month,
    );
    final values = budget.toMap()
      ..['created_at'] = now
      ..['updated_at'] = now;
    await db.insert('budgets', values);
    return budget;
  }

  Future<bool> delete(String id) async {
    final db = await _database.database;
    final affected = await db.delete(
      'budgets',
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
    return affected > 0;
  }

  Future<String> _categoryName(
    Database db,
    String categoryId, {
    required String fallback,
  }) async {
    final rows = await db.query(
      'categories',
      columns: <String>['name'],
      where: 'id = ?',
      whereArgs: <Object?>[categoryId],
      limit: 1,
    );
    if (rows.isEmpty) return fallback;
    return rows.first['name']! as String;
  }

  Future<String?> _categoryField(
    Database db,
    String categoryId,
    String field,
  ) async {
    final rows = await db.query(
      'categories',
      columns: <String>[field],
      where: 'id = ?',
      whereArgs: <Object?>[categoryId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first[field] as String?;
  }
}
