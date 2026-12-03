import 'package:flutter_test/flutter_test.dart';
import 'package:paisa_track/core/database/app_database.dart';
import 'package:paisa_track/features/budgets/repositories/budget_repository.dart';

import '../helpers/test_database.dart';

void main() {
  late AppDatabase database;
  late BudgetRepository repository;
  late DateTime now;

  setUp(() async {
    database = await openTestDatabase();
    now = DateTime.utc(2026, 11, 10, 12, 30);
    repository = BudgetRepository(database, clock: () => now);
  });

  tearDown(() async {
    await database.close();
  });

  group('saveOverall / saveCategory', () {
    test('creates then replaces the overall budget for a month', () async {
      final first = await repository.saveOverall('2026-11', 500000);
      final second = await repository.saveOverall('2026-11', 750000);

      expect(second.id, first.id); // Upsert, not duplicate.
      final db = await database.database;
      final rows = await db.query(
        'budgets',
        where: 'month = ? AND category_id IS NULL',
        whereArgs: <Object?>['2026-11'],
      );
      expect(rows, hasLength(1));
      expect(rows.first['amount_paise'], 750000);
    });

    test('stores independent budgets per month and per category', () async {
      await repository.saveOverall('2026-11', 500000);
      await repository.saveOverall('2026-12', 600000);
      await repository.saveCategory('2026-11', 'cat_food', 200000);

      final november = await repository.loadMonth(DateTime(2026, 11, 1));
      final december = await repository.loadMonth(DateTime(2026, 12, 1));

      expect(november.overallBudget!.amountPaise, 500000);
      expect(november.categoryBudgets, hasLength(1));
      expect(december.overallBudget!.amountPaise, 600000);
      expect(december.categoryBudgets, isEmpty);
    });

    test('rejects negative amounts and unknown categories', () async {
      expect(
        () => repository.saveOverall('2026-11', -1),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => repository.saveCategory('2026-11', 'missing', 100),
        throwsA(isA<ArgumentError>()),
      );
    });
  });

  group('loadMonth', () {
    test('spends only expenses of that month against the budget', () async {
      final db = await database.database;
      await insertTransaction(
        db,
        id: 't1',
        type: 'expense',
        amountPaise: 12050,
        title: 'Food',
        categoryId: 'cat_food',
        transactionDate: '2026-11-05',
      );
      await insertTransaction(
        db,
        id: 't2',
        type: 'expense',
        amountPaise: 99900,
        title: 'Rent',
        categoryId: 'cat_rent_pg',
        transactionDate: '2026-11-02',
      );
      // Income and other months must not count as spending.
      await insertTransaction(
        db,
        id: 't3',
        type: 'income',
        amountPaise: 500000,
        title: 'Salary',
        categoryId: 'cat_salary',
        transactionDate: '2026-11-01',
      );
      await insertTransaction(
        db,
        id: 't4',
        type: 'expense',
        amountPaise: 77700,
        title: 'Old food',
        categoryId: 'cat_food',
        transactionDate: '2026-10-31',
      );

      await repository.saveOverall('2026-11', 300000);
      await repository.saveCategory('2026-11', 'cat_food', 20000);

      final data = await repository.loadMonth(DateTime(2026, 11, 1));

      expect(data.totalExpensePaise, 12050 + 99900);
      expect(data.overallRemainingPaise, 300000 - (12050 + 99900));

      final food = data.categoryBudgets.single;
      expect(food.categoryName, 'Food');
      expect(food.spentPaise, 12050);
      expect(food.remainingPaise, 20000 - 12050);
      expect(food.isOverBudget, isFalse);

      await repository.saveCategory('2026-11', 'cat_food', 10000);
      final overspend = await repository.loadMonth(DateTime(2026, 11, 1));
      expect(overspend.categoryBudgets.single.isOverBudget, isTrue);
      expect(overspend.categoryBudgets.single.utilization, closeTo(1.205, 0.001));
    });
  });

  group('delete', () {
    test('removes only the targeted budget', () async {
      final overall = await repository.saveOverall('2026-11', 500000);
      final food = await repository.saveCategory('2026-11', 'cat_food', 10000);

      expect(await repository.delete(overall.id), isTrue);
      expect(await repository.delete('nope'), isFalse);

      final data = await repository.loadMonth(DateTime(2026, 11, 1));
      expect(data.overallBudget, isNull);
      expect(data.categoryBudgets.single.budget.id, food.id);
    });
  });
}
