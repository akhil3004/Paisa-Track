import 'package:flutter_test/flutter_test.dart';
import 'package:paisa_track/core/database/app_database.dart';
import 'package:paisa_track/features/dashboard/repositories/dashboard_repository.dart';
import 'package:paisa_track/features/history/repositories/history_repository.dart';

import '../helpers/test_database.dart';

void main() {
  late AppDatabase database;
  late DashboardRepository dashboardRepository;
  late HistoryRepository historyRepository;

  setUp(() async {
    database = await openTestDatabase();
    dashboardRepository = DashboardRepository(database);
    historyRepository = HistoryRepository(database);

    final db = await database.database;
    // Backdated expense: transaction date 1 Nov, entered 5 Dec.
    await insertTransaction(
      db,
      id: 'tx_food_1',
      type: 'expense',
      amountPaise: 8050,
      title: 'Breakfast',
      notes: 'Idli and filter coffee',
      categoryId: 'cat_food',
      transactionDate: '2026-11-01',
      personName: 'Akhil',
      paymentMethod: 'UPI',
      createdAt: '2026-12-05T10:00:00.000Z',
    );
    await insertTransaction(
      db,
      id: 'tx_food_2',
      type: 'expense',
      amountPaise: 15000,
      title: 'Dinner',
      notes: 'Chicken biryani with friends',
      categoryId: 'cat_food',
      transactionDate: '2026-11-02',
      personName: 'Dad',
      paymentMethod: 'Cash',
      createdAt: '2026-11-02T20:00:00.000Z',
    );
    await insertTransaction(
      db,
      id: 'tx_salary_nov',
      type: 'income',
      amountPaise: 3000000,
      title: 'November salary',
      categoryId: 'cat_salary',
      transactionDate: '2026-11-02',
      createdAt: '2026-11-02T09:00:00.000Z',
    );
    await insertTransaction(
      db,
      id: 'tx_oct',
      type: 'expense',
      amountPaise: 50000,
      title: 'Shoes',
      categoryId: 'cat_shopping',
      transactionDate: '2026-10-31',
      createdAt: '2026-10-31T15:00:00.000Z',
    );
    await insertTransaction(
      db,
      id: 'tx_dec_income',
      type: 'income',
      amountPaise: 100000,
      title: 'Gift',
      categoryId: 'cat_gift',
      transactionDate: '2026-12-01',
      createdAt: '2026-12-01T11:00:00.000Z',
    );
  });

  tearDown(() async {
    await database.close();
  });

  test(
    'monthly summary uses transaction date, not created timestamp',
    () async {
      final november = await dashboardRepository.loadMonthlySummary(
        DateTime(2026, 11, 1),
      );
      expect(november.incomePaise, 3000000);
      expect(november.expensePaise, 23050);
      expect(november.transactionCount, 3);
      expect(november.netPaise, 2976950);

      final december = await dashboardRepository.loadMonthlySummary(
        DateTime(2026, 12, 1),
      );
      expect(december.incomePaise, 100000);
      expect(december.expensePaise, 0);
      expect(december.transactionCount, 1);
    },
  );

  test('category breakdown only includes expenses for the month', () async {
    final data = await dashboardRepository.loadDashboard(
      DateTime(2026, 11, 1),
      now: DateTime(2026, 11, 15),
    );
    expect(data.categorySpending.length, 1);
    final food = data.categorySpending.first;
    expect(food.categoryId, 'cat_food');
    expect(food.amountPaise, 23050);
    expect(food.transactionCount, 2);
    expect(food.shareOf(data.summary.expensePaise), closeTo(1, 0.0001));
    expect(data.highestSpendingCategory?.categoryName, 'Food');
  });

  test('recent transactions are ordered by date then creation time', () async {
    final data = await dashboardRepository.loadDashboard(
      DateTime(2026, 11, 1),
      now: DateTime(2026, 11, 15),
    );
    expect(data.recentTransactions.map((tx) => tx.id).toList(), [
      'tx_food_2',
      'tx_salary_nov',
      'tx_food_1',
    ]);
  });

  test(
    'current balance includes opening balance and all-time activity',
    () async {
      final data = await dashboardRepository.loadDashboard(
        DateTime(2026, 11, 1),
        now: DateTime(2026, 11, 15),
      );
      expect(data.openingBalancePaise, 0);
      expect(data.currentBalancePaise, 3000000 + 100000 - 23050 - 50000);

      final db = await database.database;
      await db.update(
        'app_settings',
        {'value': '500000'},
        where: 'key = ?',
        whereArgs: ['opening_balance_paise'],
      );
      final updated = await dashboardRepository.loadDashboard(
        DateTime(2026, 11, 1),
        now: DateTime(2026, 11, 15),
      );
      expect(updated.openingBalancePaise, 500000);
      expect(updated.currentBalancePaise, 500000 + 3100000 - 73050);
    },
  );

  test('budgets count expenses only and use integer paise', () async {
    final db = await database.database;
    await insertBudget(
      db,
      id: 'budget_nov',
      amountPaise: 10000,
      month: '2026-11',
    );

    final data = await dashboardRepository.loadDashboard(
      DateTime(2026, 11, 1),
      now: DateTime(2026, 11, 15),
    );
    expect(data.overallBudgetPaise, 10000);
    expect(data.summary.expensePaise, 23050);
    expect(data.remainingBudgetPaise, -13050);
    expect(data.isOverBudget, isTrue);
    expect(data.budgetUtilization, closeTo(2.305, 0.0001));
  });

  test('daily average uses elapsed days for the current month', () async {
    final current = await dashboardRepository.loadDashboard(
      DateTime(2026, 11, 1),
      now: DateTime(2026, 11, 15),
    );
    expect(current.daysConsidered, 15);
    expect(current.dailyAveragePaise, 1537);

    final past = await dashboardRepository.loadDashboard(
      DateTime(2026, 10, 1),
      now: DateTime(2026, 11, 15),
    );
    expect(past.daysConsidered, 31);
    expect(past.dailyAveragePaise, (50000 / 31).round());

    final future = await dashboardRepository.loadDashboard(
      DateTime(2026, 12, 1),
      now: DateTime(2026, 11, 15),
    );
    expect(future.daysConsidered, 0);
    expect(future.dailyAveragePaise, 0);
  });

  test('handles leap-year February correctly', () async {
    final db = await database.database;
    await insertTransaction(
      db,
      id: 'tx_leap',
      type: 'expense',
      amountPaise: 2100,
      title: 'Leap day snack',
      categoryId: 'cat_food',
      transactionDate: '2024-02-29',
      createdAt: '2024-02-29T13:00:00.000Z',
    );

    final leap = await dashboardRepository.loadMonthlySummary(
      DateTime(2024, 2, 1),
    );
    expect(leap.expensePaise, 2100);

    final nonLeap = await dashboardRepository.loadMonthlySummary(
      DateTime(2023, 2, 1),
    );
    expect(nonLeap.expensePaise, 0);
  });

  test('handles year-boundary months independently', () async {
    final db = await database.database;
    await insertTransaction(
      db,
      id: 'tx_dec_2025',
      type: 'expense',
      amountPaise: 10000,
      title: 'New year eve',
      categoryId: 'cat_entertainment',
      transactionDate: '2025-12-31',
      createdAt: '2025-12-31T22:00:00.000Z',
    );
    await insertTransaction(
      db,
      id: 'tx_jan_2026',
      type: 'expense',
      amountPaise: 20000,
      title: 'Jan trip',
      categoryId: 'cat_travel',
      transactionDate: '2026-01-01',
      createdAt: '2026-01-01T08:00:00.000Z',
    );

    final dec = await dashboardRepository.loadMonthlySummary(
      DateTime(2025, 12, 1),
    );
    final jan = await dashboardRepository.loadMonthlySummary(
      DateTime(2026, 1, 1),
    );
    expect(dec.expensePaise, 10000);
    expect(jan.expensePaise, 20000);
  });

  test('moving a transaction between months moves its analytics', () async {
    final db = await database.database;
    final beforeNov = await dashboardRepository.loadMonthlySummary(
      DateTime(2026, 11, 1),
    );
    final beforeOct = await dashboardRepository.loadMonthlySummary(
      DateTime(2026, 10, 1),
    );

    await db.update(
      'transactions',
      {
        'transaction_date': '2026-10-31',
        'updated_at': '2026-11-04T10:00:00.000Z',
      },
      where: 'id = ?',
      whereArgs: ['tx_food_1'],
    );

    final afterNov = await dashboardRepository.loadMonthlySummary(
      DateTime(2026, 11, 1),
    );
    final afterOct = await dashboardRepository.loadMonthlySummary(
      DateTime(2026, 10, 1),
    );

    expect(beforeNov.expensePaise, 23050);
    expect(afterNov.expensePaise, 15000);
    expect(beforeOct.expensePaise, 50000);
    expect(afterOct.expensePaise, 58050);
  });

  test('groups history by descending transaction date', () async {
    final history = await historyRepository.loadMonth(DateTime(2026, 11, 1));
    expect(history.groups.map((group) => group.date).toList(), [
      '2026-11-02',
      '2026-11-01',
    ]);
    expect(history.groups.first.transactions.length, 2);
    expect(history.groups.first.incomePaise, 3000000);
    expect(history.groups.first.expensePaise, 15000);
    expect(history.groups.last.expensePaise, 8050);
    expect(history.summary.expensePaise, 23050);
  });
}
