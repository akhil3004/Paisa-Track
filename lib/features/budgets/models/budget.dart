/// A monthly budget row. A null [categoryId] means the overall month budget.
class Budget {
  const Budget({
    required this.id,
    required this.amountPaise,
    required this.month,
    this.categoryId,
  });

  final String id;
  final String? categoryId;
  final int amountPaise;

  /// Local `YYYY-MM` key.
  final String month;

  bool get isOverall => categoryId == null;

  factory Budget.fromMap(Map<String, Object?> map) {
    return Budget(
      id: map['id']! as String,
      categoryId: map['category_id'] as String?,
      amountPaise: map['amount_paise']! as int,
      month: map['month']! as String,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'category_id': categoryId,
      'amount_paise': amountPaise,
      'month': month,
    };
  }
}

/// A category budget joined with its spending for the selected month.
class CategoryBudgetProgress {
  const CategoryBudgetProgress({
    required this.budget,
    required this.categoryName,
    required this.spentPaise,
    this.categoryIcon,
    this.categoryColor,
  });

  final Budget budget;
  final String categoryName;
  final String? categoryIcon;
  final String? categoryColor;
  final int spentPaise;

  int get limitPaise => budget.amountPaise;
  int get remainingPaise => limitPaise - spentPaise;

  double get utilization {
    if (limitPaise <= 0) return 0;
    return spentPaise / limitPaise;
  }

  bool get isOverBudget => spentPaise > limitPaise;
}

/// All budgets plus spending for one month.
class BudgetMonthData {
  const BudgetMonthData({
    required this.month,
    required this.totalExpensePaise,
    required this.categoryBudgets,
    this.overallBudget,
  });

  final DateTime month;
  final Budget? overallBudget;
  final int totalExpensePaise;
  final List<CategoryBudgetProgress> categoryBudgets;

  int? get overallRemainingPaise {
    final overall = overallBudget;
    if (overall == null) return null;
    return overall.amountPaise - totalExpensePaise;
  }

  double? get overallUtilization {
    final overall = overallBudget;
    if (overall == null || overall.amountPaise <= 0) return null;
    return totalExpensePaise / overall.amountPaise;
  }

  bool get hasBudgets =>
      overallBudget != null || categoryBudgets.isNotEmpty;
}
