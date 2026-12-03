enum TransactionType {
  expense(dbValue: 'expense', label: 'Expense'),
  income(dbValue: 'income', label: 'Income');

  const TransactionType({required this.dbValue, required this.label});

  final String dbValue;
  final String label;

  bool get isExpense => this == TransactionType.expense;

  static TransactionType fromDbValue(String value) {
    return TransactionType.values.firstWhere(
      (type) => type.dbValue == value,
      orElse: () => throw FormatException('Unknown transaction type: $value'),
    );
  }
}
