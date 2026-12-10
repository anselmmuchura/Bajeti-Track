import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/core/money.dart';

void main() {
  group('Currency with 2 decimals', () {
    const c = Currency.usd;

    test('parse', () {
      expect(c.parse('12.5'), 1250);
      expect(c.parse('1,234.56'), 123456);
      expect(c.parse('5.'), 500);
      expect(c.parse('12.345'), isNull);
      expect(c.parse('.5'), isNull);
      expect(c.parse('abc'), isNull);
      expect(c.parse(''), isNull);
    });

    test('format', () {
      expect(c.format(123456), 'USD 1,234.56');
      expect(c.format(0), 'USD 0.00');
      expect(c.format(-5), '-USD 0.05');
      expect(c.format(500, showPlus: true), '+USD 5.00');
    });

    test('toInput drops the sign and keeps two decimals', () {
      expect(c.toInput(1250), '12.50');
      expect(c.toInput(-1250), '12.50');
      expect(c.toInput(5), '0.05');
    });
  });

  group('Currency without decimals', () {
    const c = Currency.ugx;

    test('parse and format', () {
      expect(c.parse('1500'), 1500);
      expect(c.parse('15.5'), isNull);
      expect(c.format(1500), 'UGX 1,500');
      expect(c.toInput(1500), '1500');
    });
  });
}
