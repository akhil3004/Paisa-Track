import 'package:flutter_test/flutter_test.dart';
import 'package:paisa_track/core/utils/date_helpers.dart';

void main() {
  group('date-only storage', () {
    test('formats local date without shifting the day', () {
      expect(AppDate.ymd(DateTime(2026, 11, 1, 23, 59)), '2026-11-01');
      expect(AppDate.ymd(DateTime(2026, 11, 1, 0, 1)), '2026-11-01');
      expect(AppDate.ymd(DateTime(2024, 2, 29, 12)), '2024-02-29');
    });

    test('parses a date key as local midnight, not UTC', () {
      final parsed = AppDate.parseYmd('2026-11-01');
      expect(parsed.isUtc, isFalse);
      expect(parsed.year, 2026);
      expect(parsed.month, 11);
      expect(parsed.day, 1);
      expect(parsed.hour, 0);

      final formatted = AppDate.ymd(parsed);
      expect(formatted, '2026-11-01');
    });

    test('rejects invalid calendar dates', () {
      expect(AppDate.isValidYmd('2026-02-29'), isFalse);
      expect(AppDate.isValidYmd('2026-04-31'), isFalse);
      expect(AppDate.isValidYmd('2026-13-01'), isFalse);
      expect(AppDate.isValidYmd('2026-00-10'), isFalse);
      expect(AppDate.isValidYmd('2026-1-01'), isFalse);
      expect(AppDate.isValidYmd('not-a-date'), isFalse);
      expect(AppDate.isValidYmd(''), isFalse);
    });

    test('accepts leap-year February 29 only in leap years', () {
      expect(AppDate.isLeapYear(2024), isTrue);
      expect(AppDate.isLeapYear(2023), isFalse);
      expect(AppDate.isLeapYear(2000), isTrue);
      expect(AppDate.isLeapYear(1900), isFalse);
      expect(AppDate.isValidYmd('2024-02-29'), isTrue);
      expect(AppDate.isValidYmd('2023-02-29'), isFalse);
    });
  });

  group('month boundaries', () {
    test('finds first and last day across month and year boundaries', () {
      expect(AppDate.firstDayOfMonth(DateTime(2026, 1, 15)), '2026-01-01');
      expect(AppDate.lastDayOfMonth(DateTime(2026, 1, 15)), '2026-01-31');
      expect(AppDate.firstDayOfMonth(DateTime(2026, 12, 31)), '2026-12-01');
      expect(AppDate.lastDayOfMonth(DateTime(2026, 12, 31)), '2026-12-31');
      expect(AppDate.lastDayOfMonth(DateTime(2024, 2, 10)), '2024-02-29');
      expect(AppDate.lastDayOfMonth(DateTime(2026, 2, 10)), '2026-02-28');
    });

    test('navigates previous and next month across year boundaries', () {
      expect(AppDate.previousMonthKey('2026-01'), '2025-12');
      expect(AppDate.nextMonthKey('2026-12'), '2027-01');
      expect(AppDate.previousMonthKey('2026-11'), '2026-10');
      expect(AppDate.nextMonthKey('2026-11'), '2026-12');
    });

    test('adds calendar days across month and year boundaries', () {
      expect(AppDate.addDays('2026-12-31', 1), '2027-01-01');
      expect(AppDate.addDays('2026-03-01', -1), '2026-02-28');
      expect(AppDate.addDays('2024-02-28', 1), '2024-02-29');
      expect(AppDate.addDays('2024-02-29', 1), '2024-03-01');
    });

    test('derives month keys and display labels', () {
      expect(AppDate.monthKey('2026-11-01'), '2026-11');
      expect(AppDate.monthKeyFromDate(DateTime(2026, 11, 23)), '2026-11');
      expect(
        AppDate.formatMonthYearDate(DateTime(2026, 11, 23)),
        'November 2026',
      );
    });
  });

  group('transaction date vs created timestamp', () {
    test('backdated date key is independent of a later creation timestamp', () {
      final transactionDate = AppDate.ymd(DateTime(2026, 11, 1));
      final createdAt = DateTime.utc(2026, 12, 5, 9, 30).toIso8601String();

      expect(transactionDate, '2026-11-01');
      expect(createdAt, startsWith('2026-12-05'));
      expect(AppDate.monthKey(transactionDate), '2026-11');
      expect(createdAt.substring(0, 7), '2026-12');
    });
  });
}
