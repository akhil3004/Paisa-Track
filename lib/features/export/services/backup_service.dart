import 'dart:convert';

import '../../../core/database/app_database.dart';
import '../../../core/utils/date_helpers.dart';

class BackupValidationException implements Exception {
  const BackupValidationException(this.message);

  final String message;

  @override
  String toString() => message;
}

class BackupSummary {
  const BackupSummary({
    required this.transactions,
    required this.categories,
    required this.budgets,
    required this.recurringRules,
    required this.settings,
    this.openingBalancePaise = 0,
  });

  final int transactions;
  final int categories;
  final int budgets;
  final int recurringRules;
  final int settings;
  final int openingBalancePaise;
}

/// Creates and restores full JSON backups of the local database.
///
/// Restore runs inside a single SQLite transaction: either every table is
/// replaced or nothing is. A failed restore leaves the original data intact.
class BackupService {
  BackupService(this._database);

  /// Bump when the payload shape changes in a non-backwards-compatible way.
  static const int backupVersion = 1;
  static const String appMarker = 'paisa_track';
  static const String schemaKey = 'schema_version';

  final AppDatabase _database;

  static const List<String> _tables = <String>[
    'transactions',
    'budgets',
    'recurring_rules',
    'categories',
    'app_settings',
  ];

  Future<Map<String, Object?>> createBackup() async {
    final db = await _database.database;
    final payload = <String, Object?>{
      'app': appMarker,
      'backup_version': backupVersion,
      'created_at': DateTime.now().toUtc().toIso8601String(),
      'currency': 'INR',
    };

    for (final table in _tables) {
      payload[table] = await db.query(table);
    }
    return payload;
  }

  String encodeBackup(Map<String, Object?> payload) =>
      const JsonEncoder.withIndent('  ').convert(payload);

  /// Parses and validates a backup document. Throws
  /// [BackupValidationException] with a user-facing message when invalid.
  BackupSummary validate(String source) {
    Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException {
      throw const BackupValidationException(
        'This file is not valid JSON and cannot be restored.',
      );
    }
    if (decoded is! Map<String, Object?>) {
      throw const BackupValidationException(
        'This file is not a PaisaTrack backup.',
      );
    }
    final payload = decoded;

    if (payload['app'] != appMarker) {
      throw const BackupValidationException(
        'This file was not created by PaisaTrack.',
      );
    }
    final version = payload['backup_version'];
    if (version is! int) {
      throw const BackupValidationException(
        'The backup is missing its version information.',
      );
    }
    if (version > backupVersion) {
      throw BackupValidationException(
        'This backup uses version $version, but this app supports up to '
        'version $backupVersion. Update PaisaTrack to restore it.',
      );
    }

    final categories = _readList(payload, 'categories');
    final budgets = _readList(payload, 'budgets');
    final recurring = _readList(payload, 'recurring_rules');
    final transactions = _readList(payload, 'transactions');
    final settings = _readList(payload, 'app_settings');

    final categoryIds = <String>{};
    for (final row in categories) {
      final id = row['id'];
      final type = row['type'];
      if (id is! String || id.isEmpty) {
        throw const BackupValidationException(
          'A category in this backup has no id.',
        );
      }
      if (type != 'expense' && type != 'income') {
        throw const BackupValidationException(
          'A category in this backup has an invalid type.',
        );
      }
      categoryIds.add(id);
    }
    if (categories.isEmpty) {
      throw const BackupValidationException(
        'This backup contains no categories and cannot be restored.',
      );
    }

    for (final row in budgets) {
      final amount = row['amount_paise'];
      final month = row['month'];
      if (amount is! int || amount < 0) {
        throw const BackupValidationException(
          'A budget in this backup has an invalid amount.',
        );
      }
      if (month is! String || !RegExp(r'^\d{4}-\d{2}$').hasMatch(month)) {
        throw const BackupValidationException(
          'A budget in this backup has an invalid month.',
        );
      }
    }

    for (final row in recurring) {
      final amount = row['amount_paise'];
      if (amount is! int || amount <= 0) {
        throw const BackupValidationException(
          'A recurring rule in this backup has an invalid amount.',
        );
      }
      final frequency = row['frequency'];
      if (frequency is! String ||
          !const {'daily', 'weekly', 'monthly', 'yearly'}.contains(frequency)) {
        throw const BackupValidationException(
          'A recurring rule in this backup has an invalid frequency.',
        );
      }
      final categoryId = row['category_id'];
      if (categoryId is! String || !categoryIds.contains(categoryId)) {
        throw const BackupValidationException(
          'A recurring rule in this backup refers to a missing category.',
        );
      }
    }

    for (final row in transactions) {
      final amount = row['amount_paise'];
      if (amount is! int || amount <= 0) {
        throw const BackupValidationException(
          'A transaction in this backup has an invalid amount.',
        );
      }
      final type = row['type'];
      if (type != 'expense' && type != 'income') {
        throw const BackupValidationException(
          'A transaction in this backup has an invalid type.',
        );
      }
      final date = row['transaction_date'];
      if (date is! String || !AppDate.isValidYmd(date)) {
        throw const BackupValidationException(
          'A transaction in this backup has an invalid date.',
        );
      }
      final categoryId = row['category_id'];
      if (categoryId is! String || !categoryIds.contains(categoryId)) {
        throw const BackupValidationException(
          'A transaction in this backup refers to a missing category.',
        );
      }
    }

    var openingBalance = 0;
    for (final row in settings) {
      if (row['key'] == 'opening_balance_paise') {
        openingBalance = int.tryParse('${row['value']}') ?? 0;
      }
    }

    return BackupSummary(
      transactions: transactions.length,
      categories: categories.length,
      budgets: budgets.length,
      recurringRules: recurring.length,
      settings: settings.length,
      openingBalancePaise: openingBalance,
    );
  }

  /// Replaces every table with the backup contents inside one transaction.
  ///
  /// Throws on any failure; SQLite rolls back so no partial restore happens.
  Future<void> restore(String source) async {
    validate(source); // Throws before touching the DB.
    final payload = jsonDecode(source) as Map<String, Object?>;

    final categories = _readList(payload, 'categories');
    final budgets = _readList(payload, 'budgets');
    final recurring = _readList(payload, 'recurring_rules');
    final transactions = _readList(payload, 'transactions');
    final settings = _readList(payload, 'app_settings');

    final db = await _database.database;
    await db.transaction((txn) async {
      // Children first so foreign keys never block the wipe.
      await txn.delete('transactions');
      await txn.delete('budgets');
      await txn.delete('recurring_rules');
      await txn.delete('categories');
      await txn.delete('app_settings');

      for (final row in categories) {
        await txn.insert('categories', _asStringMap(row));
      }
      for (final row in recurring) {
        await txn.insert('recurring_rules', _asStringMap(row));
      }
      for (final row in budgets) {
        await txn.insert('budgets', _asStringMap(row));
      }
      for (final row in transactions) {
        await txn.insert('transactions', _asStringMap(row));
      }
      for (final row in settings) {
        await txn.insert('app_settings', _asStringMap(row));
      }
    });
  }

  List<Map<String, Object?>> _readList(
    Map<String, Object?> payload,
    String key,
  ) {
    final value = payload[key];
    if (value == null) return const <Map<String, Object?>>[];
    if (value is! List) {
      throw BackupValidationException(
        'The "$key" section of this backup is malformed.',
      );
    }
    final rows = <Map<String, Object?>>[];
    for (final item in value) {
      if (item is! Map) {
        throw BackupValidationException(
          'The "$key" section of this backup is malformed.',
        );
      }
      rows.add(Map<String, Object?>.from(item));
    }
    return rows;
  }

  Map<String, Object?> _asStringMap(Map<String, Object?> row) {
    return Map<String, Object?>.from(row);
  }
}
