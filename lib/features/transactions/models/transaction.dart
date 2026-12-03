import '../../../shared/models/transaction_type.dart';

class Transaction {
  const Transaction({
    required this.id,
    required this.type,
    required this.amountPaise,
    required this.title,
    required this.categoryId,
    required this.transactionDate,
    required this.createdAt,
    required this.updatedAt,
    this.notes,
    this.personName,
    this.paymentMethod,
    this.recurringRuleId,
  });

  final String id;
  final TransactionType type;
  final int amountPaise;
  final String title;
  final String? notes;
  final String? personName;
  final String categoryId;
  final String? paymentMethod;
  final String transactionDate;
  final String createdAt;
  final String updatedAt;
  final String? recurringRuleId;

  factory Transaction.fromMap(Map<String, Object?> map) {
    return Transaction(
      id: map['id']! as String,
      type: TransactionType.fromDbValue(map['type']! as String),
      amountPaise: map['amount_paise']! as int,
      title: map['title']! as String,
      notes: map['notes'] as String?,
      personName: map['person_name'] as String?,
      categoryId: map['category_id']! as String,
      paymentMethod: map['payment_method'] as String?,
      transactionDate: map['transaction_date']! as String,
      createdAt: map['created_at']! as String,
      updatedAt: map['updated_at']! as String,
      recurringRuleId: map['recurring_rule_id'] as String?,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'type': type.dbValue,
      'amount_paise': amountPaise,
      'title': title,
      'notes': notes,
      'person_name': personName,
      'category_id': categoryId,
      'payment_method': paymentMethod,
      'transaction_date': transactionDate,
      'created_at': createdAt,
      'updated_at': updatedAt,
      'recurring_rule_id': recurringRuleId,
    };
  }
}
