import '../../../shared/models/transaction_type.dart';

class Category {
  const Category({
    required this.id,
    required this.name,
    required this.type,
    this.icon,
    this.color,
    this.isDefault = false,
    this.createdAt,
  });

  final String id;
  final String name;
  final TransactionType type;
  final String? icon;
  final String? color;
  final bool isDefault;
  final String? createdAt;

  factory Category.fromMap(Map<String, Object?> map) {
    return Category(
      id: map['id']! as String,
      name: map['name']! as String,
      type: TransactionType.fromDbValue(map['type']! as String),
      icon: map['icon'] as String?,
      color: map['color'] as String?,
      isDefault: (map['is_default'] as int? ?? 0) == 1,
      createdAt: map['created_at'] as String?,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'name': name,
      'type': type.dbValue,
      'icon': icon,
      'color': color,
      'is_default': isDefault ? 1 : 0,
      'created_at': createdAt,
    };
  }
}
