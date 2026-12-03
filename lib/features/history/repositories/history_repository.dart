import '../../../core/database/app_database.dart';
import '../../../shared/models/transaction_preview.dart';
import '../../dashboard/models/dashboard_data.dart';
import '../models/history_filter.dart';
import '../models/history_month_data.dart';

class HistoryRepository {
  HistoryRepository(this._database);

  final AppDatabase _database;

  Future<HistoryMonthData> loadMonth(DateTime month) {
    return loadHistory(HistoryFilter(anchor: month, limit: 100000));
  }

  Future<HistoryMonthData> loadHistory(HistoryFilter filter) async {
    final month = DateTime(filter.anchor.year, filter.anchor.month, 1);
    if (!filter.isCustomRangeValid) {
      return HistoryMonthData(
        month: month,
        summary: MonthlySummary.empty,
        groups: const <DailyTransactionGroup>[],
      );
    }

    final db = await _database.database;
    final query = _buildWhere(filter);

    final summaryRows = await db.rawQuery('''
      SELECT
        COALESCE(SUM(CASE WHEN t.type = 'income' THEN t.amount_paise ELSE 0 END), 0) AS income_paise,
        COALESCE(SUM(CASE WHEN t.type = 'expense' THEN t.amount_paise ELSE 0 END), 0) AS expense_paise,
        COUNT(*) AS transaction_count
      FROM transactions t
      INNER JOIN categories c ON c.id = t.category_id
      WHERE ${query.where}
      ''', query.args);
    final summaryRow = summaryRows.first;
    final summary = MonthlySummary(
      incomePaise: (summaryRow['income_paise'] as int?) ?? 0,
      expensePaise: (summaryRow['expense_paise'] as int?) ?? 0,
      transactionCount: (summaryRow['transaction_count'] as int?) ?? 0,
    );

    final rows = await db.rawQuery(
      '''
      SELECT
        t.id, t.type, t.title, t.amount_paise, t.transaction_date,
        t.category_id, t.person_name, t.payment_method,
        c.name AS category_name, c.icon AS category_icon, c.color AS category_color
      FROM transactions t
      INNER JOIN categories c ON c.id = t.category_id
      WHERE ${query.where}
      ORDER BY t.transaction_date DESC, t.created_at DESC
      LIMIT ? OFFSET ?
      ''',
      <Object?>[...query.args, filter.limit, filter.offset],
    );

    final grouped = <String, List<TransactionPreview>>{};
    for (final row in rows) {
      final preview = TransactionPreview.fromMap(row);
      grouped
          .putIfAbsent(preview.transactionDate, () => <TransactionPreview>[])
          .add(preview);
    }

    final groups = grouped.entries
        .map(
          (entry) => DailyTransactionGroup(
            date: entry.key,
            transactions: List<TransactionPreview>.unmodifiable(entry.value),
          ),
        )
        .toList(growable: false);

    return HistoryMonthData(
      month: month,
      summary: summary,
      groups: groups,
      totalCount: summary.transactionCount,
      hasMore: filter.offset + rows.length < summary.transactionCount,
    );
  }

  _HistoryQuery _buildWhere(HistoryFilter filter) {
    final clauses = <String>['1 = 1'];
    final args = <Object?>[];

    final start = filter.startDate;
    final end = filter.endDate;
    if (start != null && end != null) {
      clauses.add('t.transaction_date BETWEEN ? AND ?');
      args
        ..add(start)
        ..add(end);
    }

    final type = filter.type;
    if (type != null) {
      clauses.add('t.type = ?');
      args.add(type.dbValue);
    }

    final categoryId = filter.categoryId;
    if (categoryId != null && categoryId.isNotEmpty) {
      clauses.add('t.category_id = ?');
      args.add(categoryId);
    }

    final paymentMethod = filter.paymentMethod?.trim();
    if (paymentMethod != null && paymentMethod.isNotEmpty) {
      clauses.add('LOWER(t.payment_method) = ?');
      args.add(paymentMethod.toLowerCase());
    }

    final search = filter.search.trim();
    if (search.isNotEmpty) {
      final pattern = _likePattern(search);
      clauses.add(
        "(LOWER(t.title) LIKE ? ESCAPE '\\' "
        "OR LOWER(COALESCE(t.notes, '')) LIKE ? ESCAPE '\\' "
        "OR LOWER(COALESCE(t.person_name, '')) LIKE ? ESCAPE '\\' "
        "OR LOWER(c.name) LIKE ? ESCAPE '\\')",
      );
      args
        ..add(pattern)
        ..add(pattern)
        ..add(pattern)
        ..add(pattern);
    }

    final minAmount = filter.minAmountPaise;
    if (minAmount != null) {
      clauses.add('t.amount_paise >= ?');
      args.add(minAmount);
    }

    final maxAmount = filter.maxAmountPaise;
    if (maxAmount != null) {
      clauses.add('t.amount_paise <= ?');
      args.add(maxAmount);
    }

    return _HistoryQuery(clauses.join(' AND '), args);
  }

  String _likePattern(String input) {
    final escaped = input
        .toLowerCase()
        .replaceAll('\\', '\\\\')
        .replaceAll('%', '\\%')
        .replaceAll('_', '\\_');
    return '%$escaped%';
  }
}

class _HistoryQuery {
  const _HistoryQuery(this.where, this.args);

  final String where;
  final List<Object?> args;
}

