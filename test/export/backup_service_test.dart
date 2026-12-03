import 'package:flutter_test/flutter_test.dart';
import 'package:paisa_track/core/database/app_database.dart';
import 'package:paisa_track/features/export/services/backup_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' show ConflictAlgorithm;

import '../helpers/test_database.dart';

void main() {
  late AppDatabase database;
  late BackupService service;

  setUp(() async {
    database = await openTestDatabase();
    service = BackupService(database);
  });

  tearDown(() async {
    await database.close();
  });

  Future<void> seedOriginalData() async {
    final db = await database.database;
    await insertTransaction(
      db,
      id: 'keep-me',
      type: 'expense',
      amountPaise: 4200,
      title: 'Original',
      categoryId: 'cat_food',
      transactionDate: '2026-10-10',
    );
    await insertBudget(
      db,
      id: 'budget-1',
      amountPaise: 100000,
      month: '2026-10',
      categoryId: null,
    );
    await db.insert(
      'app_settings',
      <String, Object?>{'key': 'opening_balance_paise', 'value': '150000'},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  test('createBackup carries version, app marker and every table', () async {
    await seedOriginalData();
    final payload = await service.createBackup();

    expect(payload['app'], 'paisa_track');
    expect(payload['backup_version'], BackupService.backupVersion);
    expect(payload['currency'], 'INR');
    expect(payload['transactions'], hasLength(1));
    expect(payload['budgets'], hasLength(1));
    expect(payload['categories'], isNotEmpty);
    expect(payload['app_settings'], hasLength(2)); // currency + opening balance
    expect(payload['recurring_rules'], isEmpty);

    final encoded = service.encodeBackup(payload);
    expect(encoded, contains('"backup_version"'));

    final summary = service.validate(encoded);
    expect(summary.transactions, 1);
    expect(summary.budgets, 1);
    expect(summary.openingBalancePaise, 150000);
  });

  group('validate rejects', () {
    test('non-JSON content', () {
      expect(
        () => service.validate('this is not json'),
        throwsA(isA<BackupValidationException>()),
      );
    });

    test('files from other apps', () {
      expect(
        () => service.validate('{"app":"other","backup_version":1}'),
        throwsA(isA<BackupValidationException>()),
      );
    });

    test('backups from a newer app version', () {
      expect(
        () => service.validate(
          '{"app":"paisa_track","backup_version":99,'
          '"categories":[{"id":"c","type":"expense"}]}',
        ),
        throwsA(isA<BackupValidationException>()),
      );
    });

    test('transactions pointing at missing categories', () {
      expect(
        () => service.validate(
          '{"app":"paisa_track","backup_version":1,'
          '"categories":[{"id":"c1","type":"expense"}],'
          '"transactions":[{"id":"t","type":"expense","amount_paise":100,'
          '"transaction_date":"2026-01-01","category_id":"ghost"}]}',
        ),
        throwsA(isA<BackupValidationException>()),
      );
    });

    test('transactions with invalid amounts or dates', () {
      String payload(String body) =>
          '{"app":"paisa_track","backup_version":1,'
          '"categories":[{"id":"c1","type":"expense"}],$body}';

      expect(
        () => service.validate(
          payload(
            '"transactions":[{"id":"t","type":"expense","amount_paise":0,'
            '"transaction_date":"2026-01-01","category_id":"c1"}]',
          ),
        ),
        throwsA(isA<BackupValidationException>()),
      );
      expect(
        () => service.validate(
          payload(
            '"transactions":[{"id":"t","type":"expense","amount_paise":100,'
            '"transaction_date":"not-a-date","category_id":"c1"}]',
          ),
        ),
        throwsA(isA<BackupValidationException>()),
      );
    });
  });

  group('restore', () {
    test('replaces current data atomically with the backup', () async {
      await seedOriginalData();
      final backup = service.encodeBackup(await service.createBackup());

      // Mutate the database after the backup was taken.
      final db = await database.database;
      await insertTransaction(
        db,
        id: 'newer-row',
        type: 'expense',
        amountPaise: 999999,
        title: 'Should disappear',
        categoryId: 'cat_food',
        transactionDate: '2026-11-01',
      );
      await db.delete('budgets');

      await service.restore(backup);

      final rows = await db.query('transactions');
      expect(rows, hasLength(1));
      expect(rows.single['id'], 'keep-me');
      expect(rows.single['amount_paise'], 4200);

      final budgets = await db.query('budgets');
      expect(budgets, hasLength(1));
      expect(budgets.single['amount_paise'], 100000);

      final settings = await db.query('app_settings');
      final opening = settings.firstWhere(
        (row) => row['key'] == 'opening_balance_paise',
      );
      expect(opening['value'], '150000');
    });

    test('a failed restore leaves existing data untouched', () async {
      await seedOriginalData();
      final db = await database.database;

      // Validation fails before any write happens.
      final invalid = '{"app":"paisa_track","backup_version":1,"broken":';
      expect(
        () => service.restore(invalid),
        throwsA(isA<BackupValidationException>()),
      );

      final rows = await db.query('transactions');
      expect(rows, hasLength(1));
      expect(rows.single['id'], 'keep-me');
      final budgets = await db.query('budgets');
      expect(budgets, hasLength(1));
    });

    test('restore is repeatable', () async {
      await seedOriginalData();
      final backup = service.encodeBackup(await service.createBackup());

      await service.restore(backup);
      await service.restore(backup);

      final db = await database.database;
      expect(await db.query('transactions'), hasLength(1));
      expect(await db.query('budgets'), hasLength(1));
    });
  });
}
