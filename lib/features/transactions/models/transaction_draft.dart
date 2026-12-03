import '../../../shared/models/transaction_type.dart';

/// User-editable fields for creating or updating a transaction.
///
/// The repository validates and normalises this draft before persisting it.
class TransactionDraft {
  const TransactionDraft({
    required this.type,
    required this.amountPaise,
    required this.title,
    required this.categoryId,
    required this.transactionDate,
    this.notes,
    this.personName,
    this.paymentMethod,
  });

  final TransactionType type;
  final int amountPaise;
  final String title;
  final String? notes;
  final String? personName;
  final String categoryId;
  final String? paymentMethod;

  /// Local date-only key in `YYYY-MM-DD` form.
  final String transactionDate;
}
