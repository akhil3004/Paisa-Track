import '../../../shared/models/transaction_type.dart';

enum RecurringFrequency {
  daily(label: 'Daily', icon: 'today'),
  weekly(label: 'Weekly', icon: 'date_range'),
  monthly(label: 'Monthly', icon: 'calendar_month'),
  yearly(label: 'Yearly', icon: 'event');

  const RecurringFrequency({required this.label, required this.icon});

  final String label;
  final String icon;

  static RecurringFrequency fromDbValue(String value) {
    return RecurringFrequency.values.firstWhere(
      (frequency) => frequency.name == value,
      orElse: () => throw FormatException('Unknown frequency: $value'),
    );
  }
}

/// A rule that generates transactions on a fixed schedule.
class RecurringRule {
  const RecurringRule({
    required this.id,
    required this.type,
    required this.title,
    required this.amountPaise,
    required this.categoryId,
    required this.frequency,
    required this.startDate,
    required this.nextDueDate,
    required this.isActive,
    this.notes,
    this.personName,
    this.paymentMethod,
    this.endDate,
    this.lastGeneratedDate,
  });

  final String id;
  final TransactionType type;
  final String title;
  final int amountPaise;
  final String categoryId;
  final String? notes;
  final String? personName;
  final String? paymentMethod;
  final RecurringFrequency frequency;

  /// Local `YYYY-MM-DD` strings.
  final String startDate;
  final String? endDate;
  final String nextDueDate;
  final String? lastGeneratedDate;
  final bool isActive;

  bool get hasEnded {
    final end = endDate;
    if (end == null) return false;
    return nextDueDate.compareTo(end) > 0;
  }

  factory RecurringRule.fromMap(Map<String, Object?> map) {
    return RecurringRule(
      id: map['id']! as String,
      type: TransactionType.fromDbValue(map['type']! as String),
      title: map['title']! as String,
      amountPaise: map['amount_paise']! as int,
      categoryId: map['category_id']! as String,
      notes: map['notes'] as String?,
      personName: map['person_name'] as String?,
      paymentMethod: map['payment_method'] as String?,
      frequency: RecurringFrequency.fromDbValue(map['frequency']! as String),
      startDate: map['start_date']! as String,
      endDate: map['end_date'] as String?,
      nextDueDate: map['next_due_date']! as String,
      lastGeneratedDate: map['last_generated_date'] as String?,
      isActive: (map['is_active'] as int? ?? 1) == 1,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'type': type.dbValue,
      'title': title,
      'amount_paise': amountPaise,
      'category_id': categoryId,
      'notes': notes,
      'person_name': personName,
      'payment_method': paymentMethod,
      'frequency': frequency.name,
      'start_date': startDate,
      'end_date': endDate,
      'next_due_date': nextDueDate,
      'last_generated_date': lastGeneratedDate,
      'is_active': isActive ? 1 : 0,
    };
  }
}

/// User-editable fields for creating or updating a recurring rule.
class RecurringRuleDraft {
  const RecurringRuleDraft({
    required this.type,
    required this.title,
    required this.amountPaise,
    required this.categoryId,
    required this.frequency,
    required this.startDate,
    this.endDate,
    this.notes,
    this.personName,
    this.paymentMethod,
  });

  final TransactionType type;
  final String title;
  final int amountPaise;
  final String categoryId;
  final RecurringFrequency frequency;
  final String startDate;
  final String? endDate;
  final String? notes;
  final String? personName;
  final String? paymentMethod;
}
