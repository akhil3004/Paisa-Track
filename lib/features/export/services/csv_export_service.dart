import 'dart:convert';

import '../../../core/database/app_database.dart';
import '../../../core/utils/date_helpers.dart';

/// Builds RFC 4180 CSV documents from transaction rows.
///
/// Special characters, commas, quotes and multiline notes are escaped so the
/// file opens correctly in Excel, Numbers and Google Sheets. A UTF-8 BOM is
/// prepended so the ₹ symbol survives.
class CsvExportService {
  CsvExportService(this._database);

  static const List<String> headers = <String>[
    'id',
    'type',
    'amount_paise',
    'amount',
    'currency',
    'title',
    'category',
    'notes',
    'person',
    'payment_method',
    'transaction_date',
    'created_at',
    'updated_at',
  ];

  final AppDatabase _database;

  /// Exports rows for an inclusive date range. Pass [start]/[end] as null to
  /// export everything.
  Future<String> exportTransactions({String? start, String? end}) async {
    final db = await _database.database;
    final where = <String>[];
    final args = <Object?>[];
    if (start != null && end != null) {
      where.add('t.transaction_date BETWEEN ? AND ?');
      args
        ..add(start)
        ..add(end);
    }
    final rows = await db.rawQuery(
      '''
      SELECT
        t.id, t.type, t.amount_paise, t.title, t.notes, t.person_name,
        t.payment_method, t.transaction_date, t.created_at, t.updated_at,
        c.name AS category_name
      FROM transactions t
      INNER JOIN categories c ON c.id = t.category_id
      ${where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}'}
      ORDER BY t.transaction_date ASC, t.created_at ASC
      ''',
      args,
    );

    final buffer = StringBuffer();
    buffer.writeln(_row(headers));
    for (final row in rows) {
      final amountPaise = row['amount_paise']! as int;
      buffer.writeln(
        _row(<String?>[
          row['id'] as String?,
          row['type'] as String?,
          '$amountPaise',
          _rupees(amountPaise),
          'INR',
          row['title'] as String?,
          row['category_name'] as String?,
          row['notes'] as String?,
          row['person_name'] as String?,
          row['payment_method'] as String?,
          row['transaction_date'] as String?,
          row['created_at'] as String?,
          row['updated_at'] as String?,
        ]),
      );
    }
    return '﻿${buffer.toString()}';
  }

  /// Exports every transaction regardless of date.
  Future<String> exportAll() => exportTransactions();

  Future<String> exportMonth(String monthKey) async {
    final year = int.parse(monthKey.substring(0, 4));
    final month = int.parse(monthKey.substring(5, 7));
    return exportTransactions(
      start: AppDate.firstDayOfMonth(DateTime(year, month, 1)),
      end: AppDate.lastDayOfMonth(DateTime(year, month, 1)),
    );
  }

  static String _rupees(int amountPaise) {
    final negative = amountPaise < 0;
    final absolute = amountPaise.abs();
    final rupees = absolute ~/ 100;
    final paise = absolute % 100;
    return '${negative ? '-' : ''}$rupees.${paise.toString().padLeft(2, '0')}';
  }

  /// Quotes every field (RFC 4180) so embedded commas, quotes and newlines
  /// round-trip safely.
  static String _row(List<String?> fields) {
    return fields.map(_escape).join(',');
  }

  static String _escape(String? value) {
    final text = value ?? '';
    if (text.contains('"') ||
        text.contains(',') ||
        text.contains('\n') ||
        text.contains('\r')) {
      return '"${text.replaceAll('"', '""')}"';
    }
    return text;
  }

  /// Convenience used by tests.
  static String encodeRow(List<String?> fields) => _row(fields);

  /// Splits a CSV line back into fields (handles quoted commas/newlines).
  static List<String> decodeLine(String line) {
    final fields = <String>[];
    final buffer = StringBuffer();
    var inQuotes = false;
    for (var i = 0; i < line.length; i++) {
      final char = line[i];
      if (inQuotes) {
        if (char == '"') {
          if (i + 1 < line.length && line[i + 1] == '"') {
            buffer.write('"');
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          buffer.write(char);
        }
      } else if (char == '"') {
        inQuotes = true;
      } else if (char == ',') {
        fields.add(buffer.toString());
        buffer.clear();
      } else {
        buffer.write(char);
      }
    }
    fields.add(buffer.toString());
    return fields;
  }

  static String toJson(Object? value) =>
      const JsonEncoder.withIndent('  ').convert(value);
}
