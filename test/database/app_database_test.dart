import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:paisa_track/core/database/app_database.dart';
import 'package:paisa_track/core/database/database_migrations.dart';
import 'package:paisa_track/core/database/seed_data.dart';

import '../helpers/test_database.dart';

void main() {
  group('schema v1', () {
    late AppDatabase database;

    setUp(() async {
      database = await openTestDatabase();
    });

    tearDown(() async {
      await database.close();
    });

    test('creates every required table', () async {
      final db = await database.database;
      final rows = await db.query(
        'sqlite_master',
        columns: ['name'],
        where: "type = 'table'",
      );
      final tables = rows.map((row) => row['name']).toSet();
      expect(
        tables.containsAll(<String>{
          'transactions',
          'categories',
          'budgets',
          'recurring_rules',
          'app_settings',
        }),
        isTrue,
      );
    });

    test('creates indexes needed by dashboard and search queries', () async {
      final db = await database.database;
      final rows = await db.query(
        'sqlite_master',
        columns: ['name'],
        where: "type = 'index'",
      );
      final indexes = rows.map((row) => row['name']).toSet();
      expect(
        indexes.containsAll(<String>{
          'idx_transactions_transaction_date',
          'idx_transactions_category_id',
          'idx_transactions_type',
          'idx_transactions_person_name',
          'idx_budgets_month',
          'uq_transactions_recurring_occurrence',
        }),
        isTrue,
      );
    });

    test('enables foreign-key enforcement', () async {
      final db = await database.database;
      final pragma = await db.rawQuery('PRAGMA foreign_keys');
      expect(pragma.first.values.first, 1);
    });

    test('reports the current schema version', () async {
      final db = await database.database;
      final pragma = await db.rawQuery('PRAGMA user_version');
      expect(pragma.first.values.first, kDatabaseVersion);
    });

    test('seeds 24 default categories, split by transaction type', () async {
      final db = await database.database;
      final rows = await db.query('categories');
      expect(rows.length, 24);
      expect(rows.where((row) => row['type'] == 'expense').length, 16);
      expect(rows.where((row) => row['type'] == 'income').length, 8);
      expect(rows.every((row) => row['is_default'] == 1), isTrue);
      expect(rows.every((row) => (row['icon'] as String).isNotEmpty), isTrue);
      expect(rows.every((row) => (row['color'] as String).isNotEmpty), isTrue);
    });

    test('seeds default app settings', () async {
      final db = await database.database;
      final rows = await db.query(
        'app_settings',
        where: 'key IN (?, ?)',
        whereArgs: ['currency_code', 'opening_balance_paise'],
      );
      final settings = {
        for (final row in rows) row['key'] as String: row['value'] as String?,
      };
      expect(settings['currency_code'], 'INR');
      expect(settings['opening_balance_paise'], '0');
    });

    test('seed is idempotent', () async {
      final db = await database.database;
      await seedApplicationData(db);
      final rows = await db.query('categories');
      expect(rows.length, 24);
    });

    test('enforces category foreign keys on transactions', () async {
      final db = await database.database;
      await expectLater(
        insertTransaction(
          db,
          id: 'tx_bad_category',
          type: 'expense',
          amountPaise: 1000,
          title: 'Invalid category',
          categoryId: 'does_not_exist',
          transactionDate: '2026-11-01',
        ),
        throwsA(anything),
      );
    });

    test('rejects zero-value transactions at the database level', () async {
      final db = await database.database;
      await expectLater(
        insertTransaction(
          db,
          id: 'tx_zero',
          type: 'expense',
          amountPaise: 0,
          title: 'Zero',
          categoryId: 'cat_food',
          transactionDate: '2026-11-01',
        ),
        throwsA(anything),
      );
    });

    test('prevents duplicate recurring occurrences', () async {
      final db = await database.database;
      await db.insert('recurring_rules', {
        'id': 'rule_rent',
        'type': 'expense',
        'title': 'PG rent',
        'amount_paise': 850000,
        'category_id': 'cat_rent_pg',
        'frequency': 'monthly',
        'start_date': '2026-11-01',
        'next_due_date': '2026-11-01',
        'is_active': 1,
      });

      await insertTransaction(
        db,
        id: 'tx_recurring_1',
        type: 'expense',
        amountPaise: 850000,
        title: 'PG rent',
        categoryId: 'cat_rent_pg',
        transactionDate: '2026-11-01',
        recurringRuleId: 'rule_rent',
      );

      await expectLater(
        insertTransaction(
          db,
          id: 'tx_recurring_2',
          type: 'expense',
          amountPaise: 850000,
          title: 'PG rent duplicate',
          categoryId: 'cat_rent_pg',
          transactionDate: '2026-11-01',
          recurringRuleId: 'rule_rent',
        ),
        throwsA(anything),
      );

      await insertTransaction(
        db,
        id: 'tx_recurring_next_month',
        type: 'expense',
        amountPaise: 850000,
        title: 'PG rent next month',
        categoryId: 'cat_rent_pg',
        transactionDate: '2026-12-01',
        recurringRuleId: 'rule_rent',
      );
    });

    test('allows only one overall budget per month', () async {
      final db = await database.database;
      await insertBudget(
        db,
        id: 'budget_overall_1',
        amountPaise: 2000000,
        month: '2026-11',
      );
      await expectLater(
        insertBudget(
          db,
          id: 'budget_overall_2',
          amountPaise: 3000000,
          month: '2026-11',
        ),
        throwsA(anything),
      );
      await insertBudget(
        db,
        id: 'budget_overall_other_month',
        amountPaise: 3000000,
        month: '2026-12',
      );
    });

    test('allows only one category budget per category per month', () async {
      final db = await database.database;
      await insertBudget(
        db,
        id: 'budget_food_1',
        amountPaise: 350000,
        month: '2026-11',
        categoryId: 'cat_food',
      );
      await expectLater(
        insertBudget(
          db,
          id: 'budget_food_2',
          amountPaise: 400000,
          month: '2026-11',
          categoryId: 'cat_food',
        ),
        throwsA(anything),
      );
    });
  });

  group('persistence', () {
    test('records survive closing and reopening the database', () async {
      final directory = await Directory.systemTemp.createTemp(
        'paisa_track_db_test_',
      );
      addTearDown(() async {
        if (directory.existsSync()) {
          await directory.delete(recursive: true);
        }
      });
      final path = p.join(directory.path, 'paisa_track_test.db');

      final first = await openTestDatabase(path: path);
      final firstDb = await first.database;
      await insertTransaction(
        firstDb,
        id: 'tx_persisted',
        type: 'expense',
        amountPaise: 12050,
        title: 'Biryani',
        categoryId: 'cat_food',
        transactionDate: '2026-11-01',
        createdAt: '2026-11-03T10:00:00.000Z',
      );
      await first.close();

      final second = await openTestDatabase(path: path);
      final secondDb = await second.database;
      final transactions = await secondDb.query(
        'transactions',
        where: 'id = ?',
        whereArgs: ['tx_persisted'],
      );
      final categories = await secondDb.query('categories');

      expect(transactions.length, 1);
      expect(transactions.first['amount_paise'], 12050);
      expect(transactions.first['transaction_date'], '2026-11-01');
      expect(transactions.first['created_at'], '2026-11-03T10:00:00.000Z');
      expect(categories.length, 24);
      await second.close();
    });
  });
}
