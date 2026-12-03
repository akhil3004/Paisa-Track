import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/date_helpers.dart';
import '../../../shared/models/transaction_preview.dart';
import '../../../shared/providers/app_providers.dart';

class CalendarDaySummary {
  const CalendarDaySummary({
    required this.date,
    required this.incomePaise,
    required this.expensePaise,
    required this.count,
  });

  final DateTime date;
  final int incomePaise;
  final int expensePaise;
  final int count;

  int get netPaise => incomePaise - expensePaise;
}

final calendarMonthProvider = FutureProvider.autoDispose
    .family<List<CalendarDaySummary>, DateTime>((ref, month) async {
      ref.watch(financialDataRevisionProvider);
      final db = await ref.watch(appDatabaseProvider).database;
      final start = AppDate.firstDayOfMonth(month);
      final end = AppDate.lastDayOfMonth(month);
      final rows = await db.rawQuery(
        '''
        SELECT
          transaction_date,
          COALESCE(SUM(CASE WHEN type = 'income' THEN amount_paise ELSE 0 END), 0) AS income_paise,
          COALESCE(SUM(CASE WHEN type = 'expense' THEN amount_paise ELSE 0 END), 0) AS expense_paise,
          COUNT(*) AS tx_count
        FROM transactions
        WHERE transaction_date BETWEEN ? AND ?
        GROUP BY transaction_date
        ''',
        <Object?>[start, end],
      );
      final map = <String, CalendarDaySummary>{};
      for (final row in rows) {
        final dateStr = row['transaction_date'] as String;
        map[dateStr] = CalendarDaySummary(
          date: AppDate.parseYmd(dateStr),
          incomePaise: (row['income_paise'] as int?) ?? 0,
          expensePaise: (row['expense_paise'] as int?) ?? 0,
          count: (row['tx_count'] as int?) ?? 0,
        );
      }
      final days = <CalendarDaySummary>[];
      final last = DateTime(month.year, month.month + 1, 0);
      for (var day = 1; day <= last.day; day++) {
        final date = DateTime(month.year, month.month, day);
        final key = AppDate.ymd(date);
        days.add(
          map[key] ??
              CalendarDaySummary(
                date: date,
                incomePaise: 0,
                expensePaise: 0,
                count: 0,
              ),
        );
      }
      return days;
    });

final calendarDayProvider = FutureProvider.autoDispose
    .family<List<TransactionPreview>, String>((ref, date) async {
      ref.watch(financialDataRevisionProvider);
      final db = await ref.watch(appDatabaseProvider).database;
      final rows = await db.rawQuery(
        '''
        SELECT
          t.id, t.type, t.title, t.amount_paise, t.transaction_date,
          t.category_id, t.person_name, t.payment_method,
          c.name AS category_name, c.icon AS category_icon, c.color AS category_color
        FROM transactions t
        INNER JOIN categories c ON c.id = t.category_id
        WHERE t.transaction_date = ?
        ORDER BY t.created_at DESC
        ''',
        <Object?>[date],
      );
      return rows.map(TransactionPreview.fromMap).toList(growable: false);
    });
