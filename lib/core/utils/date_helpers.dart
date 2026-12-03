import 'package:intl/intl.dart';

/// Date utilities that enforce date-only semantics (YYYY-MM-DD) in the local
/// timezone to avoid UTC shifts corrupting backdated entries.
///
/// Never compare timestamps when determining which month a transaction belongs
/// to; always use [transactionDate] formatted via these helpers.
abstract final class AppDate {
  static final DateFormat _ymd = DateFormat('yyyy-MM-dd');

  static String today() => _ymd.format(DateTime.now());

  static String ymd(DateTime date) {
    final local = date.toLocal();
    return _ymd.format(DateTime(local.year, local.month, local.day));
  }

  static DateTime parseYmd(String value) {
    final parts = value.split('-');
    if (parts.length != 3) {
      throw FormatException('Invalid date string: $value');
    }
    final year = int.parse(parts[0]);
    final month = int.parse(parts[1]);
    final day = int.parse(parts[2]);
    // Construct in local time (date-only). Do not use DateTime.utc.
    return DateTime(year, month, day);
  }

  static bool isValidYmd(String value) {
    try {
      final parsed = parseYmd(value);
      final normalized = ymd(parsed);
      return normalized == value && value.length == 10;
    } catch (_) {
      return false;
    }
  }

  static String firstDayOfMonth(DateTime reference) {
    final local = reference.toLocal();
    return ymd(DateTime(local.year, local.month, 1));
  }

  static String lastDayOfMonth(DateTime reference) {
    final local = reference.toLocal();
    final last = DateTime(local.year, local.month + 1, 0);
    return ymd(last);
  }

  static String monthKey(String ymdString) {
    // YYYY-MM
    if (ymdString.length < 7) {
      throw FormatException('Cannot derive month key from $ymdString');
    }
    return ymdString.substring(0, 7);
  }

  static String monthKeyFromDate(DateTime date) => monthKey(ymd(date));

  static int daysInMonth(int year, int month) =>
      DateTime(year, month + 1, 0).day;

  static bool isLeapYear(int year) {
    if (year % 400 == 0) return true;
    if (year % 100 == 0) return false;
    if (year % 4 == 0) return true;
    return false;
  }

  static String addDays(String ymdString, int days) {
    final date = parseYmd(ymdString);
    // Calendar arithmetic, not Duration, so DST transitions cannot shift the day.
    return ymd(DateTime(date.year, date.month, date.day + days));
  }

  static String previousMonthKey(String monthKeyString) {
    final parts = monthKeyString.split('-');
    var year = int.parse(parts[0]);
    var month = int.parse(parts[1]);
    if (month == 1) {
      year -= 1;
      month = 12;
    } else {
      month -= 1;
    }
    return '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}';
  }

  static String nextMonthKey(String monthKeyString) {
    final parts = monthKeyString.split('-');
    var year = int.parse(parts[0]);
    var month = int.parse(parts[1]);
    if (month == 12) {
      year += 1;
      month = 1;
    } else {
      month += 1;
    }
    return '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}';
  }

  static String formatForDisplay(String ymdString) {
    final date = parseYmd(ymdString);
    return DateFormat('EEE, d MMM yyyy').format(date);
  }

  static String formatMonthYear(String monthKeyString) {
    final parts = monthKeyString.split('-');
    final year = int.parse(parts[0]);
    final month = int.parse(parts[1]);
    return DateFormat('MMMM yyyy').format(DateTime(year, month));
  }

  static String formatMonthYearDate(DateTime date) =>
      formatMonthYear(monthKeyFromDate(date));

  static bool isSameMonth(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month;

  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
