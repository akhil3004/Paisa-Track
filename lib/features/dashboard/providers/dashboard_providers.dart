import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/providers/app_providers.dart';
import '../models/dashboard_data.dart';
import '../repositories/dashboard_repository.dart';

final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) {
  return DashboardRepository(ref.watch(appDatabaseProvider));
});

final dashboardDataProvider = FutureProvider.autoDispose<DashboardData>((ref) {
  ref.watch(financialDataRevisionProvider);
  final month = ref.watch(selectedMonthProvider);
  return ref.watch(dashboardRepositoryProvider).loadDashboard(month);
});
