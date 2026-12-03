import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/models/transaction_type.dart';
import '../../../shared/providers/app_providers.dart';
import '../models/history_filter.dart';
import '../models/history_month_data.dart';
import '../repositories/history_repository.dart';

final historyRepositoryProvider = Provider<HistoryRepository>((ref) {
  return HistoryRepository(ref.watch(appDatabaseProvider));
});

final historyFilterProvider =
    NotifierProvider<HistoryFilterController, HistoryFilter>(
      HistoryFilterController.new,
    );

class HistoryFilterController extends Notifier<HistoryFilter> {
  static const int _pageSize = 200;

  @override
  HistoryFilter build() {
    return HistoryFilter(anchor: ref.read(selectedMonthProvider));
  }

  void setScope(HistoryScope scope) {
    final current = state;
    if (scope == HistoryScope.custom &&
        (current.customStart == null || current.customEnd == null)) {
      final start = DateTime(current.anchor.year, current.anchor.month, 1);
      final end = DateTime(current.anchor.year, current.anchor.month + 1, 0);
      state = current.copyWith(
        scope: scope,
        customStart: _ymd(start),
        customEnd: _ymd(end),
        limit: _pageSize,
        offset: 0,
      );
      return;
    }
    state = current.copyWith(scope: scope, limit: _pageSize, offset: 0);
  }

  void setMonth(DateTime month) {
    final normalized = DateTime(month.year, month.month, 1);
    ref.read(selectedMonthProvider.notifier).setMonth(normalized);
    state = state.copyWith(
      scope: HistoryScope.month,
      anchor: normalized,
      limit: _pageSize,
      offset: 0,
    );
  }

  void setYear(int year) {
    state = state.copyWith(
      scope: HistoryScope.year,
      anchor: DateTime(year, 1, 1),
      limit: _pageSize,
      offset: 0,
    );
  }

  void setCustomRange(DateTime start, DateTime end) {
    state = state.copyWith(
      scope: HistoryScope.custom,
      customStart: _ymd(start),
      customEnd: _ymd(end),
      limit: _pageSize,
      offset: 0,
    );
  }

  void setSearch(String search) {
    state = state.copyWith(search: search, limit: _pageSize, offset: 0);
  }

  void setType(TransactionType? type) {
    state = state.copyWith(
      type: type,
      clearType: type == null,
      limit: _pageSize,
      offset: 0,
    );
  }

  void setCategory(String? categoryId) {
    state = state.copyWith(
      categoryId: categoryId,
      clearCategory: categoryId == null,
      limit: _pageSize,
      offset: 0,
    );
  }

  void setPaymentMethod(String? paymentMethod) {
    state = state.copyWith(
      paymentMethod: paymentMethod,
      clearPaymentMethod: paymentMethod == null,
      limit: _pageSize,
      offset: 0,
    );
  }

  void setAmountRange(int? minPaise, int? maxPaise) {
    state = state.copyWith(
      minAmountPaise: minPaise,
      clearMinAmount: minPaise == null,
      maxAmountPaise: maxPaise,
      clearMaxAmount: maxPaise == null,
      limit: _pageSize,
      offset: 0,
    );
  }

  void loadMore() {
    state = state.copyWith(limit: state.limit + _pageSize);
  }

  void reset() {
    final month = ref.read(selectedMonthProvider);
    state = HistoryFilter(anchor: month, limit: _pageSize);
  }

  String _ymd(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }
}

final historyDataProvider = FutureProvider.autoDispose<HistoryMonthData>((ref) {
  ref.watch(financialDataRevisionProvider);
  final filter = ref.watch(historyFilterProvider);
  return ref.watch(historyRepositoryProvider).loadHistory(filter);
});

final historyMonthProvider = FutureProvider.autoDispose<HistoryMonthData>((
  ref,
) {
  ref.watch(financialDataRevisionProvider);
  final month = ref.watch(selectedMonthProvider);
  return ref.watch(historyRepositoryProvider).loadMonth(month);
});
