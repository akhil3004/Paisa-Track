import 'transaction_type.dart';

/// Lightweight transaction read model used by the dashboard and lists.
/// The full editable transaction model is introduced with the transaction
/// module; this model contains only fields needed for read-only summaries.
class TransactionPreview {
  const TransactionPreview({
    required this.id,
    required this.type,
    required this.title,
    required this.amountPaise,
    required this.transactionDate,
    required this.categoryId,
    required this.categoryName,
    this.categoryIcon,
    this.categoryColor,
    this.personName,
    this.paymentMethod,
  });

  final String id;
  final TransactionType type;
  final String title;
  final int amountPaise;
  final String transactionDate;
  final String categoryId;
  final String categoryName;
  final String? categoryIcon;
  final String? categoryColor;
  final String? personName;
  final String? paymentMethod;

  factory TransactionPreview.fromMap(Map<String, Object?> map) {
    return TransactionPreview(
      id: map['id']! as String,
      type: TransactionType.fromDbValue(map['type']! as String),
      title: map['title']! as String,
      amountPaise: map['amount_paise']! as int,
      transactionDate: map['transaction_date']! as String,
      categoryId: map['category_id']! as String,
      categoryName: (map['category_name'] as String?) ?? 'Uncategorised',
      categoryIcon: map['category_icon'] as String?,
      categoryColor: map['category_color'] as String?,
      personName: map['person_name'] as String?,
      paymentMethod: map['payment_method'] as String?,
    );
  }
}
