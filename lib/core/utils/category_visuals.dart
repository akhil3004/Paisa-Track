import 'package:flutter/material.dart';

import '../../shared/models/transaction_type.dart';
import '../theme/app_colors.dart';

/// Resolves icon/colour tokens stored in the database into Flutter visuals.
abstract final class CategoryVisuals {
  static const Map<String, IconData> _icons = {
    'restaurant': Icons.restaurant_rounded,
    'shopping_basket': Icons.shopping_basket_rounded,
    'flight': Icons.flight_takeoff_rounded,
    'checkroom': Icons.checkroom_rounded,
    'shopping_bag': Icons.shopping_bag_rounded,
    'home_work': Icons.home_work_rounded,
    'receipt_long': Icons.receipt_long_rounded,
    'smartphone': Icons.smartphone_rounded,
    'fitness_center': Icons.fitness_center_rounded,
    'health_and_safety': Icons.health_and_safety_rounded,
    'movie': Icons.movie_rounded,
    'family_restroom': Icons.family_restroom_rounded,
    'school': Icons.school_rounded,
    'account_balance': Icons.account_balance_rounded,
    'spa': Icons.spa_rounded,
    'category': Icons.category_rounded,
    'work': Icons.work_rounded,
    'laptop_mac': Icons.laptop_mac_rounded,
    'business_center': Icons.business_center_rounded,
    'replay': Icons.replay_rounded,
    'trending_up': Icons.trending_up_rounded,
    'card_giftcard': Icons.card_giftcard_rounded,
    'savings': Icons.savings_rounded,
    'payments': Icons.payments_rounded,
    'local_gas_station': Icons.local_gas_station_rounded,
    'pets': Icons.pets_rounded,
    'child_care': Icons.child_care_rounded,
    'devices': Icons.devices_rounded,
    'sports_esports': Icons.sports_esports_rounded,
    'celebration': Icons.celebration_rounded,
    'apartment': Icons.apartment_rounded,
    'electric_bolt': Icons.electric_bolt_rounded,
    'water_drop': Icons.water_drop_rounded,
    'wifi': Icons.wifi_rounded,
    'local_hospital': Icons.local_hospital_rounded,
    'book': Icons.book_rounded,
    'directions_bus': Icons.directions_bus_rounded,
    'train': Icons.train_rounded,
    'local_taxi': Icons.local_taxi_rounded,
    'flight_land': Icons.flight_land_rounded,
    'coffee': Icons.coffee_rounded,
    'lunch_dining': Icons.lunch_dining_rounded,
  };

  static IconData iconFor(String? name, TransactionType type) {
    if (name == null || name.isEmpty) {
      return type.isExpense ? Icons.category_rounded : Icons.payments_rounded;
    }
    return _icons[name] ?? Icons.category_rounded;
  }

  static Color colorFor(String? hex, TransactionType type) {
    final fallback = type.isExpense ? AppColors.expense : AppColors.income;
    if (hex == null || hex.isEmpty) return fallback;
    var value = hex.trim();
    if (value.startsWith('#')) value = value.substring(1);
    if (value.length == 6) value = 'FF$value';
    if (value.length != 8) return fallback;
    final parsed = int.tryParse(value, radix: 16);
    if (parsed == null) return fallback;
    return Color(parsed);
  }

  static const List<String> availableIconNames = <String>[
    'restaurant',
    'shopping_basket',
    'flight',
    'checkroom',
    'shopping_bag',
    'home_work',
    'receipt_long',
    'smartphone',
    'fitness_center',
    'health_and_safety',
    'movie',
    'family_restroom',
    'school',
    'account_balance',
    'spa',
    'category',
    'work',
    'laptop_mac',
    'business_center',
    'replay',
    'trending_up',
    'card_giftcard',
    'savings',
    'payments',
    'local_gas_station',
    'pets',
    'child_care',
    'devices',
    'sports_esports',
    'celebration',
    'apartment',
    'electric_bolt',
    'water_drop',
    'wifi',
    'local_hospital',
    'book',
    'directions_bus',
    'train',
    'local_taxi',
    'flight_land',
    'coffee',
    'lunch_dining',
  ];
}
