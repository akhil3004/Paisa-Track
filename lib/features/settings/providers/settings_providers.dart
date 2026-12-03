import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/providers/app_providers.dart';
import '../repositories/settings_repository.dart';

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  return SettingsRepository(ref.watch(appDatabaseProvider));
});

final appStatsProvider = FutureProvider.autoDispose<AppStats>((ref) {
  ref.watch(financialDataRevisionProvider);
  return ref.watch(settingsRepositoryProvider).loadStats();
});
