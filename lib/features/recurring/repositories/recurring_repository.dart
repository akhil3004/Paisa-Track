import 'package:sqflite/sqflite.dart' hide Transaction;

import '../../../core/database/app_database.dart';
import '../../../core/database/seed_data.dart';
import '../../../core/utils/date_helpers.dart';
import '../models/recurring_rule.dart';

class RecurringRepository {
  RecurringRepository(this._database, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  static const int maxTitleLength = 80;
  static const int maxNotesLength = 240;
  static const int maxPersonNameLength = 60;
  static const int maxPaymentMethodLength = 40;

  /// Safety valve so a rule far in the past cannot create thousands of rows in
  /// a single run. Remaining occurrences are picked up on the next run.
  static const int maxOccurrencesPerRun = 400;

  final AppDatabase _database;
  final DateTime Function() _clock;

  Future<List<RecurringRule>> getAll() async {
    final db = await _database.database;
    final rows = await db.query('recurring_rules', orderBy: 'next_due_date ASC');
    return rows.map(RecurringRule.fromMap).toList(growable: false);
  }

  Future<RecurringRule?> getById(String id) async {
    final db = await _database.database;
    final rows = await db.query(
      'recurring_rules',
      where: 'id = ?',
      whereArgs: <Object?>[id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return RecurringRule.fromMap(rows.first);
  }

  Future<RecurringRule> create(RecurringRuleDraft draft) async {
    final normalized = _normalize(draft);
    final db = await _database.database;
    await _assertCategoryMatchesType(
      db,
      categoryId: normalized.categoryId,
      type: normalized.type.dbValue,
    );

    final rule = RecurringRule(
      id: generateId(),
      type: normalized.type,
      title: normalized.title,
      amountPaise: normalized.amountPaise,
      categoryId: normalized.categoryId,
      notes: normalized.notes,
      personName: normalized.personName,
      paymentMethod: normalized.paymentMethod,
      frequency: normalized.frequency,
      startDate: normalized.startDate,
      endDate: normalized.endDate,
      nextDueDate: normalized.startDate,
      isActive: true,
    );
    await db.insert('recurring_rules', rule.toMap());
    return rule;
  }

  Future<RecurringRule> update(String id, RecurringRuleDraft draft) async {
    final normalized = _normalize(draft);
    final db = await _database.database;
    final existing = await getById(id);
    if (existing == null) {
      throw StateError('Recurring rule $id does not exist.');
    }
    await _assertCategoryMatchesType(
      db,
      categoryId: normalized.categoryId,
      type: normalized.type.dbValue,
    );

    // Restart the schedule only when the user changed the start date; otherwise
    // keep the current progress so edits do not re-generate past entries.
    final scheduleChanged = existing.startDate != normalized.startDate;
    final nextDue = scheduleChanged
        ? normalized.startDate
        : (existing.nextDueDate.compareTo(normalized.startDate) < 0
              ? normalized.startDate
              : existing.nextDueDate);

    final updated = RecurringRule(
      id: existing.id,
      type: normalized.type,
      title: normalized.title,
      amountPaise: normalized.amountPaise,
      categoryId: normalized.categoryId,
      notes: normalized.notes,
      personName: normalized.personName,
      paymentMethod: normalized.paymentMethod,
      frequency: normalized.frequency,
      startDate: normalized.startDate,
      endDate: normalized.endDate,
      nextDueDate: nextDue,
      lastGeneratedDate: scheduleChanged ? null : existing.lastGeneratedDate,
      isActive: existing.isActive,
    );
    final affected = await db.update(
      'recurring_rules',
      updated.toMap(),
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
    if (affected == 0) {
      throw StateError('Recurring rule $id could not be updated.');
    }
    return updated;
  }

  Future<bool> delete(String id) async {
    final db = await _database.database;
    // Generated transactions keep their history: the FK is ON DELETE SET NULL.
    final affected = await db.delete(
      'recurring_rules',
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
    return affected > 0;
  }

  Future<void> setActive(String id, bool active) async {
    final db = await _database.database;
    await db.update(
      'recurring_rules',
      <String, Object?>{'is_active': active ? 1 : 0},
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  /// Advances the next due date by one occurrence without creating a
  /// transaction.
  Future<void> skipNext(String id) async {
    final db = await _database.database;
    final rule = await getById(id);
    if (rule == null) return;
    final next = nextOccurrence(
      from: rule.nextDueDate,
      frequency: rule.frequency,
      anchorDay: AppDate.parseYmd(rule.startDate).day,
    );
    await db.update(
      'recurring_rules',
      <String, Object?>{'next_due_date': next},
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  /// Generates every due transaction for active rules up to today.
  ///
  /// Returns the number of transactions created. Duplicate occurrences are
  /// impossible: a partial unique index covers (recurring_rule_id,
  /// transaction_date) and inserts use [ConflictAlgorithm.ignore].
  Future<int> generateDue({DateTime? now}) async {
    final today = AppDate.ymd(now ?? _clock());
    final db = await _database.database;
    final rows = await db.query(
      'recurring_rules',
      where: 'is_active = 1 AND next_due_date <= ?',
      whereArgs: <Object?>[today],
    );

    var created = 0;
    for (final row in rows) {
      created += await _generateForRule(db, RecurringRule.fromMap(row), today);
    }
    return created;
  }

  Future<int> _generateForRule(
    Database db,
    RecurringRule rule,
    String today,
  ) async {
    final anchorDay = AppDate.parseYmd(rule.startDate).day;
    var due = rule.nextDueDate;
    var created = 0;

    for (var i = 0; i < maxOccurrencesPerRun; i++) {
      if (due.compareTo(today) > 0) break;

      final end = rule.endDate;
      if (end != null && due.compareTo(end) > 0) {
        // Schedule finished: park the rule past its end date and pause it.
        await db.update(
          'recurring_rules',
          <String, Object?>{'is_active': 0},
          where: 'id = ?',
          whereArgs: <Object?>[rule.id],
        );
        return created;
      }

      final id = generateId();
      final timestamp = _clock().toUtc().toIso8601String();
      final inserted = await db.insert(
        'transactions',
        <String, Object?>{
          'id': id,
          'type': rule.type.dbValue,
          'amount_paise': rule.amountPaise,
          'title': rule.title,
          'notes': rule.notes,
          'person_name': rule.personName,
          'category_id': rule.categoryId,
          'payment_method': rule.paymentMethod,
          'transaction_date': due,
          'created_at': timestamp,
          'updated_at': timestamp,
          'recurring_rule_id': rule.id,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
      if (inserted > 0) created++;

      final next = nextOccurrence(
        from: due,
        frequency: rule.frequency,
        anchorDay: anchorDay,
      );
      if (next.compareTo(due) <= 0) {
        // Defensive: never spin on a non-advancing date.
        break;
      }
      await db.update(
        'recurring_rules',
        <String, Object?>{
          'next_due_date': next,
          'last_generated_date': due,
        },
        where: 'id = ?',
        whereArgs: <Object?>[rule.id],
      );
      due = next;
    }
    return created;
  }

  /// Calendar-correct next occurrence for [from].
  ///
  /// Monthly and yearly schedules re-clamp against the rule's original
  /// [anchorDay] so a "31st" rule keeps firing on the 31st (or the last day of
  /// shorter months) instead of drifting to the 28th forever.
  static String nextOccurrence({
    required String from,
    required RecurringFrequency frequency,
    required int anchorDay,
  }) {
    final date = AppDate.parseYmd(from);
    switch (frequency) {
      case RecurringFrequency.daily:
        return AppDate.addDays(from, 1);
      case RecurringFrequency.weekly:
        return AppDate.addDays(from, 7);
      case RecurringFrequency.monthly:
        final target = DateTime(date.year, date.month + 1, 1);
        final lastDay = AppDate.daysInMonth(target.year, target.month);
        final day = anchorDay < lastDay ? anchorDay : lastDay;
        return AppDate.ymd(DateTime(target.year, target.month, day));
      case RecurringFrequency.yearly:
        final target = DateTime(date.year + 1, date.month, 1);
        final lastDay = AppDate.daysInMonth(target.year, target.month);
        final day = anchorDay < lastDay ? anchorDay : lastDay;
        return AppDate.ymd(DateTime(target.year, target.month, day));
    }
  }

  RecurringRuleDraft _normalize(RecurringRuleDraft draft) {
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
    if (!AppDate.isValidYmd(draft.startDate)) {
      throw ArgumentError.value(
        draft.startDate,
        'startDate',
        'Start date must be a valid YYYY-MM-DD date.',
      );
    }
    final endDate = draft.endDate?.trim();
    if (endDate != null && endDate.isNotEmpty) {
      if (!AppDate.isValidYmd(endDate)) {
        throw ArgumentError.value(
          endDate,
          'endDate',
          'End date must be a valid YYYY-MM-DD date.',
        );
      }
      if (endDate.compareTo(draft.startDate) < 0) {
        throw ArgumentError.value(
          endDate,
          'endDate',
          'End date cannot be before the start date.',
        );
      }
    }

    String? optional(String? value, int max, String field) {
      final trimmed = value?.trim();
      if (trimmed == null || trimmed.isEmpty) return null;
      if (trimmed.length > max) {
        throw ArgumentError.value(value, field, 'Must be $max characters or fewer.');
      }
      return trimmed;
    }

    final notes = optional(draft.notes, maxNotesLength, 'notes');
    final personName = optional(
      draft.personName,
      maxPersonNameLength,
      'personName',
    );
    final paymentMethod = optional(
      draft.paymentMethod,
      maxPaymentMethodLength,
      'paymentMethod',
    );

    return RecurringRuleDraft(
      type: draft.type,
      title: title,
      amountPaise: draft.amountPaise,
      categoryId: categoryId,
      frequency: draft.frequency,
      startDate: draft.startDate,
      endDate: (endDate == null || endDate.isEmpty) ? null : endDate,
      notes: notes,
      personName: personName,
      paymentMethod: paymentMethod,
    );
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
