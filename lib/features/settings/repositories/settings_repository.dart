import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';

class AppStats {
  const AppStats({
    required this.transactionCount,
    required this.categoryCount,
    required this.budgetCount,
    required this.recurringRuleCount,
    required this.schemaVersion,
    this.earliestTransactionDate,
    this.latestTransactionDate,
  });

  final int transactionCount;
  final int categoryCount;
  final int budgetCount;
  final int recurringRuleCount;
  final int schemaVersion;
  final String? earliestTransactionDate;
  final String? latestTransactionDate;

  bool get hasTransactions => transactionCount > 0;
}

class SettingsRepository {
  SettingsRepository(this._database);

  final AppDatabase _database;

  Future<AppStats> loadStats() async {
    final db = await _database.database;
    final transactionCount = await _count(db, 'transactions');
    final categoryCount = await _count(db, 'categories');
    final budgetCount = await _count(db, 'budgets');
    final recurringRuleCount = await _count(db, 'recurring_rules');

    final rangeRows = await db.rawQuery('''
      SELECT MIN(transaction_date) AS earliest, MAX(transaction_date) AS latest
      FROM transactions
      ''');
    final range = rangeRows.isEmpty ? null : rangeRows.first;

    final versionRows = await db.rawQuery('PRAGMA user_version');
    final schemaVersion = versionRows.isEmpty
        ? 0
        : (versionRows.first.values.first as int?) ?? 0;

    return AppStats(
      transactionCount: transactionCount,
      categoryCount: categoryCount,
      budgetCount: budgetCount,
      recurringRuleCount: recurringRuleCount,
      schemaVersion: schemaVersion,
      earliestTransactionDate: range?['earliest'] as String?,
      latestTransactionDate: range?['latest'] as String?,
    );
  }

  Future<int> _count(Database db, String table) async {
    final value = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM $table'),
    );
    return value ?? 0;
  }
}
