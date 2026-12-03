import 'package:flutter_test/flutter_test.dart';
import 'package:paisa_track/core/database/app_database.dart';
import 'package:paisa_track/features/recurring/models/recurring_rule.dart';
import 'package:paisa_track/features/recurring/repositories/recurring_repository.dart';
import 'package:paisa_track/shared/models/transaction_type.dart';

import '../helpers/test_database.dart';

void main() {
  late AppDatabase database;
  late RecurringRepository repository;
  late DateTime now;

  setUp(() async {
    database = await openTestDatabase();
    now = DateTime.utc(2026, 11, 10, 12, 30);
    repository = RecurringRepository(database, clock: () => now);
  });

  tearDown(() async {
    await database.close();
  });

  RecurringRuleDraft draft({
    RecurringFrequency frequency = RecurringFrequency.monthly,
    String startDate = '2026-11-01',
    String? endDate,
    int amountPaise = 250000,
    String categoryId = 'cat_rent_pg',
    String title = 'Rent',
    TransactionType type = TransactionType.expense,
  }) {
    return RecurringRuleDraft(
      type: type,
      title: title,
      amountPaise: amountPaise,
      categoryId: categoryId,
      frequency: frequency,
      startDate: startDate,
      endDate: endDate,
    );
  }

  Future<List<String>> transactionDates(String ruleId) async {
    final db = await database.database;
    final rows = await db.query(
      'transactions',
      columns: <String>['transaction_date'],
      where: 'recurring_rule_id = ?',
      whereArgs: <Object?>[ruleId],
      orderBy: 'transaction_date ASC',
    );
    return rows.map((row) => row['transaction_date']! as String).toList();
  }

  group('create / validation', () {
    test('creates an active rule with next due = start date', () async {
      final rule = await repository.create(draft());
      expect(rule.isActive, isTrue);
      expect(rule.nextDueDate, '2026-11-01');
      expect(rule.amountPaise, 250000);
    });

    test('rejects invalid drafts', () async {
      expect(
        () => repository.create(draft(amountPaise: 0)),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => repository.create(draft(title: '   ')),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => repository.create(draft(startDate: '2026-13-45')),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => repository.create(draft(startDate: '2026-11-10', endDate: '2026-11-01')),
        throwsA(isA<ArgumentError>()),
      );
      // Category type must match the rule type.
      expect(
        () => repository.create(
          draft(type: TransactionType.income, categoryId: 'cat_rent_pg'),
        ),
        throwsA(isA<ArgumentError>()),
      );
    });
  });

  group('generateDue', () {
    test('catches up every missed daily occurrence exactly once', () async {
      now = DateTime.utc(2026, 11, 5, 9, 0);
      repository = RecurringRepository(database, clock: () => now);
      final rule = await repository.create(
        draft(frequency: RecurringFrequency.daily, startDate: '2026-11-01'),
      );

      final created = await repository.generateDue();
      expect(created, 5); // 1st..5th inclusive.
      expect(
        await transactionDates(rule.id),
        <String>['2026-11-01', '2026-11-02', '2026-11-03', '2026-11-04', '2026-11-05'],
      );

      // Running again must not duplicate anything.
      expect(await repository.generateDue(), 0);
      expect(await transactionDates(rule.id), hasLength(5));

      final updated = await repository.getById(rule.id);
      expect(updated!.nextDueDate, '2026-11-06');
      expect(updated.lastGeneratedDate, '2026-11-05');
    });

    test('does not generate occurrences in the future', () async {
      final rule = await repository.create(
        draft(frequency: RecurringFrequency.daily, startDate: '2026-11-20'),
      );
      expect(await repository.generateDue(), 0);
      expect(await transactionDates(rule.id), isEmpty);
      expect((await repository.getById(rule.id))!.nextDueDate, '2026-11-20');
      expect(rule.nextDueDate, '2026-11-20');
    });

    test('monthly rule clamps short months without drifting the anchor', () async {
      now = DateTime.utc(2026, 4, 15, 9, 0);
      repository = RecurringRepository(database, clock: () => now);
      final rule = await repository.create(
        draft(frequency: RecurringFrequency.monthly, startDate: '2026-01-31'),
      );

      await repository.generateDue();

      expect(
        await transactionDates(rule.id),
        <String>['2026-01-31', '2026-02-28', '2026-03-31'],
      );
      // Next due returns to the 31st in April (clamped to the 30th).
      expect((await repository.getById(rule.id))!.nextDueDate, '2026-04-30');

      // Advance into June: April used the 30th, May returns to the 31st.
      now = DateTime.utc(2026, 6, 5, 9, 0);
      repository = RecurringRepository(database, clock: () => now);
      await repository.generateDue();
      expect(
        await transactionDates(rule.id),
        <String>['2026-01-31', '2026-02-28', '2026-03-31', '2026-04-30', '2026-05-31'],
      );
      expect((await repository.getById(rule.id))!.nextDueDate, '2026-06-30');
    });

    test('weekly and yearly schedules advance correctly', () async {
      now = DateTime.utc(2026, 12, 20, 9, 0);
      repository = RecurringRepository(database, clock: () => now);

      final weekly = await repository.create(
        draft(
          frequency: RecurringFrequency.weekly,
          startDate: '2026-12-01',
          title: 'Gym',
          categoryId: 'cat_gym',
        ),
      );
      final yearly = await repository.create(
        draft(
          frequency: RecurringFrequency.yearly,
          startDate: '2024-12-25',
          title: 'Insurance',
          categoryId: 'cat_emi',
        ),
      );

      await repository.generateDue();

      expect(
        await transactionDates(weekly.id),
        <String>['2026-12-01', '2026-12-08', '2026-12-15'],
      );
      expect(
        await transactionDates(yearly.id),
        <String>['2024-12-25', '2025-12-25'],
      );
    });

    test('paused rules generate nothing until resumed', () async {
      now = DateTime.utc(2026, 11, 10, 9, 0);
      repository = RecurringRepository(database, clock: () => now);
      final rule = await repository.create(
        draft(frequency: RecurringFrequency.daily, startDate: '2026-11-01'),
      );

      await repository.setActive(rule.id, false);
      expect(await repository.generateDue(), 0);
      expect(await transactionDates(rule.id), isEmpty);

      await repository.setActive(rule.id, true);
      expect(await repository.generateDue(), 10);
      expect(await transactionDates(rule.id), hasLength(10));
    });

    test('stops at the end date and deactivates the rule', () async {
      now = DateTime.utc(2026, 11, 20, 9, 0);
      repository = RecurringRepository(database, clock: () => now);
      final rule = await repository.create(
        draft(
          frequency: RecurringFrequency.daily,
          startDate: '2026-11-01',
          endDate: '2026-11-05',
        ),
      );

      final created = await repository.generateDue();
      expect(created, 5);
      expect(
        await transactionDates(rule.id),
        <String>['2026-11-01', '2026-11-02', '2026-11-03', '2026-11-04', '2026-11-05'],
      );
      expect((await repository.getById(rule.id))!.isActive, isFalse);

      // Never generates past the end date again.
      expect(await repository.generateDue(), 0);
    });

    test('delete stops generation but keeps generated history', () async {
      now = DateTime.utc(2026, 11, 5, 9, 0);
      repository = RecurringRepository(database, clock: () => now);
      final rule = await repository.create(
        draft(frequency: RecurringFrequency.daily, startDate: '2026-11-01'),
      );
      await repository.generateDue();

      expect(await repository.delete(rule.id), isTrue);
      expect(await repository.getById(rule.id), isNull);
      // Generated history survives: the FK is ON DELETE SET NULL, so the rows
      // remain but no longer reference the rule.
      final db = await database.database;
      final remaining = await db.query(
        'transactions',
        columns: <String>['id', 'recurring_rule_id'],
      );
      expect(remaining, hasLength(5));
      expect(remaining.every((row) => row['recurring_rule_id'] == null), isTrue);
      expect(await repository.generateDue(), 0);
    });
  });

  group('skipNext', () {
    test('advances one occurrence without creating a transaction', () async {
      now = DateTime.utc(2026, 11, 10, 9, 0);
      repository = RecurringRepository(database, clock: () => now);
      final rule = await repository.create(
        draft(frequency: RecurringFrequency.monthly, startDate: '2026-11-01'),
      );

      await repository.skipNext(rule.id);
      expect((await repository.getById(rule.id))!.nextDueDate, '2026-12-01');

      await repository.generateDue(); // 2026-11-01 is no longer due.
      expect(await transactionDates(rule.id), isEmpty);
    });
  });

  group('update', () {
    test('editing without changing start date keeps schedule progress', () async {
      now = DateTime.utc(2026, 11, 5, 9, 0);
      repository = RecurringRepository(database, clock: () => now);
      final rule = await repository.create(
        draft(frequency: RecurringFrequency.daily, startDate: '2026-11-01'),
      );
      await repository.generateDue(); // next_due = 2026-11-06

      await repository.update(
        rule.id,
        draft(
          frequency: RecurringFrequency.daily,
          startDate: '2026-11-01',
          amountPaise: 300000,
        ),
      );

      expect((await repository.getById(rule.id))!.nextDueDate, '2026-11-06');
      expect(await repository.generateDue(), 0); // No re-generation of past days.
      expect(await transactionDates(rule.id), hasLength(5));
    });
  });

  group('nextOccurrence (pure)', () {
    test('handles month lengths and leap years', () {
      expect(
        RecurringRepository.nextOccurrence(
          from: '2024-01-31',
          frequency: RecurringFrequency.monthly,
          anchorDay: 31,
        ),
        '2024-02-29', // 2024 is a leap year.
      );
      expect(
        RecurringRepository.nextOccurrence(
          from: '2026-02-28',
          frequency: RecurringFrequency.monthly,
          anchorDay: 28,
        ),
        '2026-03-28',
      );
      expect(
        RecurringRepository.nextOccurrence(
          from: '2026-02-10',
          frequency: RecurringFrequency.yearly,
          anchorDay: 10,
        ),
        '2027-02-10',
      );
      expect(
        RecurringRepository.nextOccurrence(
          from: '2026-11-10',
          frequency: RecurringFrequency.weekly,
          anchorDay: 10,
        ),
        '2026-11-17',
      );
    });
  });
}
