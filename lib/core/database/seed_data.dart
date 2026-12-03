import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../shared/models/transaction_type.dart';
import '../utils/date_helpers.dart';

class DefaultCategorySeed {
  const DefaultCategorySeed({
    required this.id,
    required this.name,
    required this.type,
    required this.icon,
    required this.color,
  });

  final String id;
  final String name;
  final TransactionType type;
  final String icon;
  final String color;
}

const _uuid = Uuid();

List<DefaultCategorySeed> defaultCategories(DateTime now) {
  return <DefaultCategorySeed>[
    // Expenses
    DefaultCategorySeed(
      id: 'cat_food',
      name: 'Food',
      type: TransactionType.expense,
      icon: 'restaurant',
      color: '#FF818A',
    ),
    DefaultCategorySeed(
      id: 'cat_groceries',
      name: 'Groceries',
      type: TransactionType.expense,
      icon: 'shopping_basket',
      color: '#F59E0B',
    ),
    DefaultCategorySeed(
      id: 'cat_travel',
      name: 'Travel',
      type: TransactionType.expense,
      icon: 'flight',
      color: '#60A5FA',
    ),
    DefaultCategorySeed(
      id: 'cat_clothing',
      name: 'Clothing',
      type: TransactionType.expense,
      icon: 'checkroom',
      color: '#A78BFA',
    ),
    DefaultCategorySeed(
      id: 'cat_shopping',
      name: 'Shopping',
      type: TransactionType.expense,
      icon: 'shopping_bag',
      color: '#F472B6',
    ),
    DefaultCategorySeed(
      id: 'cat_rent_pg',
      name: 'Rent / PG',
      type: TransactionType.expense,
      icon: 'home_work',
      color: '#FB7185',
    ),
    DefaultCategorySeed(
      id: 'cat_bills',
      name: 'Bills',
      type: TransactionType.expense,
      icon: 'receipt_long',
      color: '#38BDF8',
    ),
    DefaultCategorySeed(
      id: 'cat_recharge',
      name: 'Recharge',
      type: TransactionType.expense,
      icon: 'smartphone',
      color: '#34D399',
    ),
    DefaultCategorySeed(
      id: 'cat_gym',
      name: 'Gym',
      type: TransactionType.expense,
      icon: 'fitness_center',
      color: '#22D3EE',
    ),
    DefaultCategorySeed(
      id: 'cat_healthcare',
      name: 'Healthcare',
      type: TransactionType.expense,
      icon: 'health_and_safety',
      color: '#F87171',
    ),
    DefaultCategorySeed(
      id: 'cat_entertainment',
      name: 'Entertainment',
      type: TransactionType.expense,
      icon: 'movie',
      color: '#C084FC',
    ),
    DefaultCategorySeed(
      id: 'cat_family',
      name: 'Family',
      type: TransactionType.expense,
      icon: 'family_restroom',
      color: '#FBBF24',
    ),
    DefaultCategorySeed(
      id: 'cat_education',
      name: 'Education',
      type: TransactionType.expense,
      icon: 'school',
      color: '#60A5FA',
    ),
    DefaultCategorySeed(
      id: 'cat_emi',
      name: 'EMI',
      type: TransactionType.expense,
      icon: 'account_balance',
      color: '#94A3B8',
    ),
    DefaultCategorySeed(
      id: 'cat_personal_care',
      name: 'Personal Care',
      type: TransactionType.expense,
      icon: 'spa',
      color: '#F9A8D4',
    ),
    DefaultCategorySeed(
      id: 'cat_expense_other',
      name: 'Others',
      type: TransactionType.expense,
      icon: 'category',
      color: '#9CA3AF',
    ),
    // Income
    DefaultCategorySeed(
      id: 'cat_salary',
      name: 'Salary',
      type: TransactionType.income,
      icon: 'payments',
      color: '#56D6A0',
    ),
    DefaultCategorySeed(
      id: 'cat_freelance',
      name: 'Freelance',
      type: TransactionType.income,
      icon: 'laptop_mac',
      color: '#22D3EE',
    ),
    DefaultCategorySeed(
      id: 'cat_business',
      name: 'Business',
      type: TransactionType.income,
      icon: 'business_center',
      color: '#34D399',
    ),
    DefaultCategorySeed(
      id: 'cat_income_family',
      name: 'Family',
      type: TransactionType.income,
      icon: 'family_restroom',
      color: '#86EFAC',
    ),
    DefaultCategorySeed(
      id: 'cat_refund',
      name: 'Refund',
      type: TransactionType.income,
      icon: 'replay',
      color: '#A7F3D0',
    ),
    DefaultCategorySeed(
      id: 'cat_investment',
      name: 'Investment',
      type: TransactionType.income,
      icon: 'trending_up',
      color: '#4ADE80',
    ),
    DefaultCategorySeed(
      id: 'cat_gift',
      name: 'Gift',
      type: TransactionType.income,
      icon: 'card_giftcard',
      color: '#FCD34D',
    ),
    DefaultCategorySeed(
      id: 'cat_income_other',
      name: 'Others',
      type: TransactionType.income,
      icon: 'savings',
      color: '#BBF7D0',
    ),
  ];
}

Future<void> seedDefaultCategories(DatabaseExecutor db) async {
  final now = DateTime.now();
  final timestamp = AppDate.ymd(now);
  for (final category in defaultCategories(now)) {
    await db.insert('categories', {
      'id': category.id,
      'name': category.name,
      'type': category.type.dbValue,
      'icon': category.icon,
      'color': category.color,
      'is_default': 1,
      'created_at': timestamp,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }
}

Future<void> seedDefaultSettings(DatabaseExecutor db) async {
  const defaults = <String, String>{
    'currency_code': 'INR',
    'opening_balance_paise': '0',
  };
  for (final entry in defaults.entries) {
    await db.insert('app_settings', {
      'key': entry.key,
      'value': entry.value,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }
}

Future<void> seedApplicationData(DatabaseExecutor db) async {
  await seedDefaultCategories(db);
  await seedDefaultSettings(db);
}

/// Generates a stable, collision-resistant id for user-created records.
String generateId() => _uuid.v4();
