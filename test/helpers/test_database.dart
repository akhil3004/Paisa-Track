import 'package:paisa_track/core/database/app_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<AppDatabase> openTestDatabase({String? path}) async {
  sqfliteFfiInit();
  final database = AppDatabase(
    factory: databaseFactoryFfi,
    databasePath: path ?? inMemoryDatabasePath,
  );
  await database.open();
  return database;
}

Future<void> insertTransaction(
  Database db, {
  required String id,
  required String type,
  required int amountPaise,
  required String title,
  required String categoryId,
  required String transactionDate,
  String? notes,
  String? personName,
  String? paymentMethod,
  String createdAt = '2026-11-03T10:00:00.000Z',
  String updatedAt = '2026-11-03T10:00:00.000Z',
  String? recurringRuleId,
}) {
  return db.insert('transactions', {
    'id': id,
    'type': type,
    'amount_paise': amountPaise,
    'title': title,
    'notes': notes,
    'person_name': personName,
    'category_id': categoryId,
    'payment_method': paymentMethod,
    'transaction_date': transactionDate,
    'created_at': createdAt,
    'updated_at': updatedAt,
    'recurring_rule_id': recurringRuleId,
  });
}

Future<void> insertBudget(
  Database db, {
  required String id,
  required int amountPaise,
  required String month,
  String? categoryId,
}) {
  return db.insert('budgets', {
    'id': id,
    'category_id': categoryId,
    'amount_paise': amountPaise,
    'month': month,
    'created_at': '2026-11-01T00:00:00.000Z',
    'updated_at': '2026-11-01T00:00:00.000Z',
  });
}
