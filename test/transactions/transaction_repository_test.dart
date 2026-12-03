import 'package:flutter_test/flutter_test.dart';
import 'package:paisa_track/core/database/app_database.dart';
import 'package:paisa_track/features/dashboard/repositories/dashboard_repository.dart';
import 'package:paisa_track/features/transactions/models/transaction_draft.dart';
import 'package:paisa_track/features/transactions/repositories/transaction_repository.dart';
import 'package:paisa_track/shared/models/transaction_type.dart';

import '../helpers/test_database.dart';

void main() {
  late AppDatabase database;
  late DashboardRepository dashboardRepository;
  late TransactionRepository repository;
  late DateTime now;

  setUp(() async {
    database = await openTestDatabase();
    dashboardRepository = DashboardRepository(database);
    now = DateTime.utc(2026, 11, 10, 12, 30);
    repository = TransactionRepository(database, clock: () => now);
  });

  tearDown(() async {
    await database.close();
  });

  TransactionDraft draft({
    TransactionType type = TransactionType.expense,
    int amountPaise = 12050,
    String title = 'Biryani',
    String categoryId = 'cat_food',
    String transactionDate = '2026-10-15',
    String? notes,
    String? personName,
    String? paymentMethod,
  }) {
    return TransactionDraft(
      type: type,
      amountPaise: amountPaise,
      title: title,
      categoryId: categoryId,
      transactionDate: transactionDate,
      notes: notes,
      personName: personName,
      paymentMethod: paymentMethod,
    );
  }

  group('create', () {
    test('persists a normalised transaction with timestamps', () async {
      final created = await repository.create(
        draft(
          title: '  Biryani  ',
          notes: '  Dinner with friends  ',
          personName: '  Dad  ',
          paymentMethod: '  UPI  ',
        ),
      );

      expect(created.id, isNotEmpty);
      expect(created.type, TransactionType.expense);
      expect(created.amountPaise, 12050);
      expect(created.title, 'Biryani');
      expect(created.notes, 'Dinner with friends');
      expect(created.personName, 'Dad');
      expect(created.paymentMethod, 'UPI');
      expect(created.transactionDate, '2026-10-15');
      expect(created.createdAt, '2026-11-10T12:30:00.000Z');
      expect(created.updatedAt, '2026-11-10T12:30:00.000Z');

      final loaded = await repository.getById(created.id);
      expect(loaded, isNotNull);
      expect(loaded!.title, 'Biryani');
      expect(loaded.amountPaise, 12050);
    });

    test('normalises blank optional fields to null', () async {
      final created = await repository.create(
        draft(notes: '   ', personName: '', paymentMethod: '  '),
      );
      expect(created.notes, isNull);
      expect(created.personName, isNull);
      expect(created.paymentMethod, isNull);

      final db = await database.database;
      final row = (await db.query(
        'transactions',
        where: 'id = ?',
        whereArgs: [created.id],
      )).single;
      expect(row['notes'], isNull);
      expect(row['person_name'], isNull);
      expect(row['payment_method'], isNull);
    });

    test('rejects invalid amounts, titles, dates and categories', () async {
      await expectLater(
        repository.create(draft(amountPaise: 0)),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        repository.create(draft(title: '   ')),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        repository.create(draft(transactionDate: '2026-02-30')),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        repository.create(draft(categoryId: 'missing_category')),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        repository.create(
          draft(type: TransactionType.income, categoryId: 'cat_food'),
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('rejects optional fields that exceed their limits', () async {
      await expectLater(
        repository.create(draft(title: 'a' * 81)),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        repository.create(draft(notes: 'a' * 241)),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        repository.create(draft(personName: 'a' * 61)),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('backdated entries count in the transaction-date month', () async {
      await repository.create(draft(transactionDate: '2026-10-15'));

      final october = await dashboardRepository.loadMonthlySummary(
        DateTime(2026, 10, 1),
      );
      final november = await dashboardRepository.loadMonthlySummary(
        DateTime(2026, 11, 1),
      );

      expect(october.expensePaise, 12050);
      expect(october.transactionCount, 1);
      expect(november.expensePaise, 0);
      expect(november.transactionCount, 0);
    });
  });

  group('update', () {
    test(
      'preserves id and created timestamp, changes updated timestamp',
      () async {
        final created = await repository.create(draft());
        now = DateTime.utc(2026, 11, 11, 8, 15);

        final updated = await repository.update(
          created.id,
          draft(
            type: TransactionType.income,
            categoryId: 'cat_freelance',
            amountPaise: 500000,
            title: 'Freelance project',
            transactionDate: '2026-11-01',
            notes: 'Invoice paid',
          ),
        );

        expect(updated.id, created.id);
        expect(updated.createdAt, created.createdAt);
        expect(updated.updatedAt, '2026-11-11T08:15:00.000Z');
        expect(updated.type, TransactionType.income);
        expect(updated.amountPaise, 500000);
        expect(updated.categoryId, 'cat_freelance');
        expect(updated.transactionDate, '2026-11-01');
        expect(updated.notes, 'Invoice paid');
      },
    );

    test('can move a transaction to another month', () async {
      final created = await repository.create(
        draft(transactionDate: '2026-10-15'),
      );

      await repository.update(created.id, draft(transactionDate: '2026-11-15'));

      final october = await dashboardRepository.loadMonthlySummary(
        DateTime(2026, 10, 1),
      );
      final november = await dashboardRepository.loadMonthlySummary(
        DateTime(2026, 11, 1),
      );
      expect(october.expensePaise, 0);
      expect(november.expensePaise, 12050);
    });

    test('rejects updates for missing transactions', () async {
      await expectLater(
        repository.update('missing', draft()),
        throwsA(isA<StateError>()),
      );
    });

    test('rejects a category from the wrong transaction type', () async {
      final created = await repository.create(draft());
      await expectLater(
        repository.update(
          created.id,
          draft(type: TransactionType.income, categoryId: 'cat_food'),
        ),
        throwsA(isA<ArgumentError>()),
      );
    });
  });

  group('delete', () {
    test('removes the transaction and reports success', () async {
      final created = await repository.create(draft());

      final deleted = await repository.delete(created.id);

      expect(deleted, isTrue);
      expect(await repository.getById(created.id), isNull);
      final db = await database.database;
      final count = (await db.query(
        'transactions',
        where: 'id = ?',
        whereArgs: [created.id],
      )).length;
      expect(count, 0);
    });

    test('returns false when the transaction does not exist', () async {
      expect(await repository.delete('missing'), isFalse);
    });
  });
}
