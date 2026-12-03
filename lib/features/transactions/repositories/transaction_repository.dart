import 'package:sqflite/sqflite.dart' hide Transaction;

import '../../../core/database/app_database.dart';
import '../../../core/database/seed_data.dart';
import '../../../core/utils/date_helpers.dart';
import '../models/transaction.dart';
import '../models/transaction_draft.dart';

class TransactionRepository {
  TransactionRepository(this._database, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  static const int maxTitleLength = 80;
  static const int maxNotesLength = 240;
  static const int maxPersonNameLength = 60;
  static const int maxPaymentMethodLength = 40;

  final AppDatabase _database;
  final DateTime Function() _clock;

  Future<Transaction?> getById(String id) async {
    final db = await _database.database;
    final rows = await db.query(
      'transactions',
      where: 'id = ?',
      whereArgs: <Object?>[id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Transaction.fromMap(rows.first);
  }

  Future<Transaction> create(TransactionDraft draft) async {
    final normalized = _normalize(draft);
    final db = await _database.database;
    await _assertCategoryMatchesType(
      db,
      categoryId: normalized.categoryId,
      type: normalized.type.dbValue,
    );

    final now = _clock().toUtc().toIso8601String();
    final transaction = Transaction(
      id: generateId(),
      type: normalized.type,
      amountPaise: normalized.amountPaise,
      title: normalized.title,
      notes: normalized.notes,
      personName: normalized.personName,
      categoryId: normalized.categoryId,
      paymentMethod: normalized.paymentMethod,
      transactionDate: normalized.transactionDate,
      createdAt: now,
      updatedAt: now,
    );

    await db.insert('transactions', transaction.toMap());
    return transaction;
  }

  Future<Transaction> update(String id, TransactionDraft draft) async {
    final normalized = _normalize(draft);
    final db = await _database.database;
    final existingRows = await db.query(
      'transactions',
      where: 'id = ?',
      whereArgs: <Object?>[id],
      limit: 1,
    );
    if (existingRows.isEmpty) {
      throw StateError('Transaction $id does not exist.');
    }
    final existing = Transaction.fromMap(existingRows.first);
    await _assertCategoryMatchesType(
      db,
      categoryId: normalized.categoryId,
      type: normalized.type.dbValue,
    );

    final updated = Transaction(
      id: existing.id,
      type: normalized.type,
      amountPaise: normalized.amountPaise,
      title: normalized.title,
      notes: normalized.notes,
      personName: normalized.personName,
      categoryId: normalized.categoryId,
      paymentMethod: normalized.paymentMethod,
      transactionDate: normalized.transactionDate,
      createdAt: existing.createdAt,
      updatedAt: _clock().toUtc().toIso8601String(),
      recurringRuleId: existing.recurringRuleId,
    );

    final affected = await db.update(
      'transactions',
      updated.toMap(),
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
    if (affected == 0) {
      throw StateError('Transaction $id could not be updated.');
    }
    return updated;
  }

  Future<bool> delete(String id) async {
    final db = await _database.database;
    final affected = await db.delete(
      'transactions',
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
    return affected > 0;
  }

  TransactionDraft _normalize(TransactionDraft draft) {
    if (draft.amountPaise <= 0) {
      throw ArgumentError.value(
        draft.amountPaise,
        'amountPaise',
        'Amount must be greater than zero.',
      );
    }

    final title = draft.title.trim();
    if (title.isEmpty) {
      throw ArgumentError.value(draft.title, 'title', 'Title is required.');
    }
    if (title.length > maxTitleLength) {
      throw ArgumentError.value(
        draft.title,
        'title',
        'Title must be $maxTitleLength characters or fewer.',
      );
    }

    final categoryId = draft.categoryId.trim();
    if (categoryId.isEmpty) {
      throw ArgumentError.value(
        draft.categoryId,
        'categoryId',
        'Category is required.',
      );
    }

    if (!AppDate.isValidYmd(draft.transactionDate)) {
      throw ArgumentError.value(
        draft.transactionDate,
        'transactionDate',
        'Transaction date must be a valid YYYY-MM-DD date.',
      );
    }

    final notes = _normalizeOptional(draft.notes);
    if (notes != null && notes.length > maxNotesLength) {
      throw ArgumentError.value(
        draft.notes,
        'notes',
        'Notes must be $maxNotesLength characters or fewer.',
      );
    }

    final personName = _normalizeOptional(draft.personName);
    if (personName != null && personName.length > maxPersonNameLength) {
      throw ArgumentError.value(
        draft.personName,
        'personName',
        'Person name must be $maxPersonNameLength characters or fewer.',
      );
    }

    final paymentMethod = _normalizeOptional(draft.paymentMethod);
    if (paymentMethod != null &&
        paymentMethod.length > maxPaymentMethodLength) {
      throw ArgumentError.value(
        draft.paymentMethod,
        'paymentMethod',
        'Payment method must be $maxPaymentMethodLength characters or fewer.',
      );
    }

    return TransactionDraft(
      type: draft.type,
      amountPaise: draft.amountPaise,
      title: title,
      notes: notes,
      personName: personName,
      categoryId: categoryId,
      paymentMethod: paymentMethod,
      transactionDate: draft.transactionDate,
    );
  }

  String? _normalizeOptional(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }

  Future<void> _assertCategoryMatchesType(
    Database db, {
    required String categoryId,
    required String type,
  }) async {
    final rows = await db.query(
      'categories',
      columns: <String>['type'],
      where: 'id = ?',
      whereArgs: <Object?>[categoryId],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw ArgumentError.value(
        categoryId,
        'categoryId',
        'Category does not exist.',
      );
    }
    if (rows.first['type'] != type) {
      throw ArgumentError.value(
        categoryId,
        'categoryId',
        'Category does not belong to the selected transaction type.',
      );
    }
  }
}
