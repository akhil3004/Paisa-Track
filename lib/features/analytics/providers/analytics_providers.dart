import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/providers/app_providers.dart';
import '../repositories/analytics_repository.dart';

final analyticsRepositoryProvider = Provider<AnalyticsRepository>((ref) {
  return AnalyticsRepository(ref.watch(appDatabaseProvider));
});

class AnalyticsSelection {
  const AnalyticsSelection({required this.preset, this.customStart, this.customEnd});

  final AnalyticsPreset preset;
  final String? customStart;
  final String? customEnd;
}

class AnalyticsController extends Notifier<AnalyticsSelection> {
  @override
  AnalyticsSelection build() => const AnalyticsSelection(
    preset: AnalyticsPreset.thisMonth,
  );

  void setPreset(AnalyticsPreset preset) {
    state = AnalyticsSelection(preset: preset);
  }

  void setCustomRange(String start, String end) {
    state = AnalyticsSelection(
      preset: state.preset,
      customStart: start,
      customEnd: end,
    );
  }
}

final analyticsSelectionProvider =
    NotifierProvider<AnalyticsController, AnalyticsSelection>(
      AnalyticsController.new,
    );

final analyticsDataProvider = FutureProvider.autoDispose<AnalyticsData>((
  ref,
) {
  ref.watch(financialDataRevisionProvider);
  final selection = ref.watch(analyticsSelectionProvider);
  final resolved = selection.customStart != null && selection.customEnd != null
      ? (
          start: selection.customStart!,
          end: selection.customEnd!,
          label:
              '${selection.customStart} - ${selection.customEnd}',
        )
      : selection.preset.resolve(DateTime.now());
  return ref.watch(analyticsRepositoryProvider).load(
    start: resolved.start,
    end: resolved.end,
    label: resolved.label,
  );
});
