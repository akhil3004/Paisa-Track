import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/providers/app_providers.dart';
import '../models/budget.dart';
import '../repositories/budget_repository.dart';

final budgetRepositoryProvider = Provider<BudgetRepository>((ref) {
  return BudgetRepository(ref.watch(appDatabaseProvider));
});

final budgetMonthProvider = FutureProvider.autoDispose<BudgetMonthData>((
  ref,
) {
  ref.watch(financialDataRevisionProvider);
  final month = ref.watch(selectedMonthProvider);
  return ref.watch(budgetRepositoryProvider).loadMonth(month);
});
