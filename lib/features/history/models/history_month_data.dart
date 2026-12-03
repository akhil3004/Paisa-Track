import '../../../shared/models/transaction_preview.dart';
import '../../dashboard/models/dashboard_data.dart';

class DailyTransactionGroup {
  const DailyTransactionGroup({required this.date, required this.transactions});

  final String date;
  final List<TransactionPreview> transactions;

  int get incomePaise => transactions
      .where((tx) => tx.type.isExpense == false)
      .fold(0, (sum, tx) => sum + tx.amountPaise);

  int get expensePaise => transactions
      .where((tx) => tx.type.isExpense)
      .fold(0, (sum, tx) => sum + tx.amountPaise);

  int get netPaise => incomePaise - expensePaise;
}

class HistoryMonthData {
  const HistoryMonthData({
    required this.month,
    required this.summary,
    required this.groups,
    this.totalCount,
    this.hasMore = false,
  });

  final DateTime month;
  final MonthlySummary summary;
  final List<DailyTransactionGroup> groups;
  final int? totalCount;
  final bool hasMore;

  int get matchedCount =>
      totalCount ??
      groups.fold(0, (sum, group) => sum + group.transactions.length);

  bool get isEmpty => groups.isEmpty;
}
