import 'package:flutter_test/flutter_test.dart';
import 'package:mawar_cake_house/features/menu/data/menu_repository.dart';

void main() {
  group('parsePriceSen', () {
    test('converts ringgit to sen', () {
      expect(parsePriceSen('10'), 1000);
      expect(parsePriceSen('4.5'), 450);
      expect(parsePriceSen('45.50'), 4550);
    });

    test('trims spaces', () {
      expect(parsePriceSen('  12.30 '), 1230);
    });

    test('returns null for empty, negative or non-numeric input', () {
      expect(parsePriceSen(''), isNull);
      expect(parsePriceSen('-1'), isNull);
      expect(parsePriceSen('abc'), isNull);
    });

    test('zero is a valid price', () {
      expect(parsePriceSen('0'), 0);
    });
  });

  group('formatPriceSen', () {
    test('shows two decimal places', () {
      expect(formatPriceSen(1000), '10.00');
      expect(formatPriceSen(450), '4.50');
      expect(formatPriceSen(0), '0.00');
    });
  });

  group('MenuItem.price', () {
    test('is priceSen in ringgit', () {
      final item = MenuItem(
        id: '1',
        name: 'Cake',
        category: 'Cake',
        priceSen: 4550,
      );
      expect(item.price, 45.5);
    });

    test('is null when no price is set', () {
      final item = MenuItem(id: '1', name: 'Cake', category: 'Cake');
      expect(item.price, isNull);
    });
  });
}
