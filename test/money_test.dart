import 'package:flutter_test/flutter_test.dart';

import 'package:expense_tracker/utils/money.dart';

void main() {
  group('formatMoney', () {
    test('formats positive amounts', () {
      expect(formatMoney(0), '0.00');
      expect(formatMoney(1), '0.01');
      expect(formatMoney(50), '0.50');
      expect(formatMoney(100), '1.00');
      expect(formatMoney(1550), '15.50');
      expect(formatMoney(12345), '123.45');
    });

    test('formats negative amounts', () {
      expect(formatMoney(-150), '-1.50');
      expect(formatMoney(-1), '-0.01');
    });
  });

  group('parseMoney', () {
    test('parses dot-separated amounts', () {
      expect(parseMoney('12.50'), 1250);
      expect(parseMoney('0.99'), 99);
      expect(parseMoney('7'), 700);
      expect(parseMoney('7.5'), 750);
    });

    test('parses comma-separated amounts', () {
      expect(parseMoney('12,50'), 1250);
      expect(parseMoney('0,99'), 99);
    });

    test('handles whitespace', () {
      expect(parseMoney('  12.50  '), 1250);
    });

    test('returns null for invalid input', () {
      expect(parseMoney(''), isNull);
      expect(parseMoney('abc'), isNull);
      expect(parseMoney('  '), isNull);
    });
  });
}
