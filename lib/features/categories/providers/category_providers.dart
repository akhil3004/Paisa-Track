import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/models/transaction_type.dart';
import '../../../shared/providers/app_providers.dart';
import '../models/category.dart';
import '../repositories/category_repository.dart';

final categoryRepositoryProvider = Provider<CategoryRepository>((ref) {
  return CategoryRepository(ref.watch(appDatabaseProvider));
});

final categoriesProvider = FutureProvider.autoDispose<List<Category>>((ref) {
  return ref.watch(categoryRepositoryProvider).getAll();
});

final expenseCategoriesProvider = FutureProvider.autoDispose<List<Category>>((
  ref,
) {
  return ref
      .watch(categoryRepositoryProvider)
      .getAll(type: TransactionType.expense);
});

final incomeCategoriesProvider = FutureProvider.autoDispose<List<Category>>((
  ref,
) {
  return ref
      .watch(categoryRepositoryProvider)
      .getAll(type: TransactionType.income);
});
