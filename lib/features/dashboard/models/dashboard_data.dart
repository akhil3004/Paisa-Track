import '../../../shared/models/transaction_preview.dart';

class MonthlySummary {
  const MonthlySummary({
    required this.incomePaise,
    required this.expensePaise,
    required this.transactionCount,
  });

  final int incomePaise;
  final int expensePaise;
  final int transactionCount;

  int get netPaise => incomePaise - expensePaise;

  static const MonthlySummary empty = MonthlySummary(
    incomePaise: 0,
    expensePaise: 0,
    transactionCount: 0,
  );
}

class CategorySpending {
  const CategorySpending({
    required this.categoryId,
    required this.categoryName,
    required this.amountPaise,
    required this.transactionCount,
    this.icon,
    this.color,
  });

  final String categoryId;
  final String categoryName;
  final int amountPaise;
  final int transactionCount;
  final String? icon;
  final String? color;

  double shareOf(int totalPaise) {
    if (totalPaise <= 0) return 0;
    return amountPaise / totalPaise;
  }
}

class DashboardData {
  const DashboardData({
    required this.month,
    required this.summary,
    required this.categorySpending,
    required this.recentTransactions,
    required this.openingBalancePaise,
    required this.currentBalancePaise,
    required this.daysConsidered,
    this.overallBudgetPaise,
  });

  final DateTime month;
  final MonthlySummary summary;
  final List<CategorySpending> categorySpending;
  final List<TransactionPreview> recentTransactions;
  final int openingBalancePaise;
  final int currentBalancePaise;
  final int daysConsidered;
  final int? overallBudgetPaise;

  bool get hasTransactions => summary.transactionCount > 0;

  bool get hasExpenses => summary.expensePaise > 0;

  CategorySpending? get highestSpendingCategory =>
      categorySpending.isEmpty ? null : categorySpending.first;

  int get dailyAveragePaise {
    if (daysConsidered <= 0 || summary.expensePaise <= 0) return 0;
    return (summary.expensePaise / daysConsidered).round();
  }

  int? get remainingBudgetPaise {
    final budget = overallBudgetPaise;
    if (budget == null) return null;
    return budget - summary.expensePaise;
  }

  double? get budgetUtilization {
    final budget = overallBudgetPaise;
    if (budget == null || budget <= 0) return null;
    return summary.expensePaise / budget;
  }

  bool get isOverBudget {
    final remaining = remainingBudgetPaise;
    return remaining != null && remaining < 0;
  }
}
