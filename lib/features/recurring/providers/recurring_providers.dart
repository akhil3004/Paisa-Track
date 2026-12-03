import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/providers/app_providers.dart';
import '../models/recurring_rule.dart';
import '../repositories/recurring_repository.dart';

final recurringRepositoryProvider = Provider<RecurringRepository>((ref) {
  return RecurringRepository(ref.watch(appDatabaseProvider));
});

/// Bumped whenever recurring rules or generated transactions change.
final recurringRevisionProvider =
    NotifierProvider<RecurringRevision, int>(RecurringRevision.new);

class RecurringRevision extends Notifier<int> {
  @override
  int build() => 0;

  void markChanged() => state++;
}

final recurringRulesProvider = FutureProvider.autoDispose<
  List<RecurringRule>
>((ref) {
  ref.watch(recurringRevisionProvider);
  ref.watch(financialDataRevisionProvider);
  return ref.watch(recurringRepositoryProvider).getAll();
});

/// Generates any due occurrences. Watches both revisions so it re-runs after a
/// rule edit or after a manual trigger, and never creates duplicates.
final recurringGenerationProvider = FutureProvider.autoDispose<int>((ref) async {
  ref.watch(recurringRevisionProvider);
  final created = await ref.watch(recurringRepositoryProvider).generateDue();
  if (created > 0) {
    // Refresh dashboard/history/analytics after generating entries. This
    // provider does not watch financialDataRevision, so no loop occurs.
    ref.read(financialDataRevisionProvider.notifier).markChanged();
  }
  return created;
});
