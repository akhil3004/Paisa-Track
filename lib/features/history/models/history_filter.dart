import '../../../core/utils/date_helpers.dart';
import '../../../shared/models/transaction_type.dart';

enum HistoryScope {
  month(label: 'Month'),
  year(label: 'Year'),
  all(label: 'All time'),
  custom(label: 'Custom');

  const HistoryScope({required this.label});

  final String label;
}

class HistoryFilter {
  const HistoryFilter({
    this.scope = HistoryScope.month,
    required this.anchor,
    this.search = '',
    this.type,
    this.categoryId,
    this.paymentMethod,
    this.customStart,
    this.customEnd,
    this.minAmountPaise,
    this.maxAmountPaise,
    this.limit = 200,
    this.offset = 0,
  });

  final HistoryScope scope;
  final DateTime anchor;
  final String search;
  final TransactionType? type;
  final String? categoryId;
  final String? paymentMethod;
  final String? customStart;
  final String? customEnd;
  final int? minAmountPaise;
  final int? maxAmountPaise;
  final int limit;
  final int offset;

  String? get startDate {
    switch (scope) {
      case HistoryScope.month:
        return AppDate.firstDayOfMonth(anchor);
      case HistoryScope.year:
        return AppDate.ymd(DateTime(anchor.year, 1, 1));
      case HistoryScope.all:
        return null;
      case HistoryScope.custom:
        return customStart;
    }
  }

  String? get endDate {
    switch (scope) {
      case HistoryScope.month:
        return AppDate.lastDayOfMonth(anchor);
      case HistoryScope.year:
        return AppDate.ymd(DateTime(anchor.year, 12, 31));
      case HistoryScope.all:
        return null;
      case HistoryScope.custom:
        return customEnd;
    }
  }

  bool get hasDateRange => startDate != null && endDate != null;

  bool get hasFilters =>
      search.trim().isNotEmpty ||
      type != null ||
      categoryId != null ||
      (paymentMethod != null && paymentMethod!.trim().isNotEmpty) ||
      minAmountPaise != null ||
      maxAmountPaise != null ||
      scope != HistoryScope.month;

  bool get isCustomRangeValid =>
      scope != HistoryScope.custom ||
      (customStart != null &&
          customEnd != null &&
          customStart!.compareTo(customEnd!) <= 0);

  String get rangeLabel {
    if (!hasDateRange) return 'All time';
    final start = startDate!;
    final end = endDate!;
    if (scope == HistoryScope.month) {
      return AppDate.formatMonthYearDate(anchor);
    }
    if (scope == HistoryScope.year) return '${anchor.year}';
    if (scope == HistoryScope.all) return 'All time';
    if (start == end) return AppDate.formatForDisplay(start);
    return '${AppDate.formatForDisplay(start)} - ${AppDate.formatForDisplay(end)}';
  }

  HistoryFilter copyWith({
    HistoryScope? scope,
    DateTime? anchor,
    String? search,
    TransactionType? type,
    bool clearType = false,
    String? categoryId,
    bool clearCategory = false,
    String? paymentMethod,
    bool clearPaymentMethod = false,
    String? customStart,
    String? customEnd,
    int? minAmountPaise,
    bool clearMinAmount = false,
    int? maxAmountPaise,
    bool clearMaxAmount = false,
    int? limit,
    int? offset,
  }) {
    return HistoryFilter(
      scope: scope ?? this.scope,
      anchor: anchor ?? this.anchor,
      search: search ?? this.search,
      type: clearType ? null : (type ?? this.type),
      categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
      paymentMethod: clearPaymentMethod
          ? null
          : (paymentMethod ?? this.paymentMethod),
      customStart: customStart ?? this.customStart,
      customEnd: customEnd ?? this.customEnd,
      minAmountPaise: clearMinAmount
          ? null
          : (minAmountPaise ?? this.minAmountPaise),
      maxAmountPaise: clearMaxAmount
          ? null
          : (maxAmountPaise ?? this.maxAmountPaise),
      limit: limit ?? this.limit,
      offset: offset ?? this.offset,
    );
  }
}
