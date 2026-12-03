import 'package:flutter_test/flutter_test.dart';
import 'package:paisa_track/core/utils/currency_formatter.dart';

void main() {
  group('formatting rupees', () {
    test('formats integer paise with two decimals', () {
      expect(AppMoney.format(12050), '₹120.50');
      expect(AppMoney.format(8000), '₹80.00');
      expect(AppMoney.format(0), '₹0.00');
    });

    test('uses Indian digit grouping', () {
      expect(AppMoney.format(12345678), '₹1,23,456.78');
      expect(AppMoney.format(123456789), '₹12,34,567.89');
      expect(AppMoney.format(100000000), '₹10,00,000.00');
    });

    test('can hide whole-rupee decimals but keeps real paise', () {
      expect(AppMoney.format(120000, showPaise: false), '₹1,200');
      expect(AppMoney.format(120050, showPaise: false), '₹1,200.50');
    });

    test('handles signs and negatives', () {
      expect(AppMoney.format(12050, showSign: true), '+₹120.50');
      expect(AppMoney.format(-12050, showSign: true), '-₹120.50');
      expect(AppMoney.format(-12050, withSymbol: false), '-120.50');
    });

    test('formats a value for an input field', () {
      expect(AppMoney.formatForInput(123450), '1,234.50');
      expect(AppMoney.formatForInput(100000), '1,000.00');
    });
  });

  group('parsing rupee input', () {
    test('accepts commas, spaces and the rupee symbol', () {
      expect(AppMoney.tryParseToPaise('1,234.50'), 123450);
      expect(AppMoney.tryParseToPaise('₹80'), 8000);
      expect(AppMoney.tryParseToPaise(' 12 '), 1200);
      expect(AppMoney.tryParseToPaise('1.5'), 150);
      expect(AppMoney.tryParseToPaise('999.99'), 99999);
    });

    test('rejects zero, negatives, excess decimals and malformed input', () {
      expect(AppMoney.tryParseToPaise('0'), isNull);
      expect(AppMoney.tryParseToPaise('0.00'), isNull);
      expect(AppMoney.tryParseToPaise('-5'), isNull);
      expect(AppMoney.tryParseToPaise('12.345'), isNull);
      expect(AppMoney.tryParseToPaise('.50'), isNull);
      expect(AppMoney.tryParseToPaise('abc'), isNull);
      expect(AppMoney.tryParseToPaise(''), isNull);
      expect(AppMoney.tryParseToPaise('   '), isNull);
    });

    test('never uses floating point for stored amounts', () {
      expect(AppMoney.tryParseToPaise('0.10'), 10);
      expect(AppMoney.tryParseToPaise('0.20'), 20);
      expect(
        AppMoney.tryParseToPaise('0.10')! + AppMoney.tryParseToPaise('0.20')!,
        30,
      );
      expect(AppMoney.fromRupees(120.5), 12050);
    });
  });
}
