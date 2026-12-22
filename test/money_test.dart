import 'package:flutter_test/flutter_test.dart';
import 'package:mawar_cake_house/features/orders/domain/money.dart';

void main() {
  group('roundHalfUp (BR-02)', () {
    test('rounds .5 up', () {
      expect(roundHalfUp(301, 1), 301);
      expect(roundHalfUp(15, 10), 2); // 1.5 -> 2
    });

    test('rounds below .5 down', () {
      expect(roundHalfUp(14, 10), 1); // 1.4 -> 1
    });
  });

  group('OrderTotals (FR-05)', () {
    test('SRS example: RM 10.05 deposit is 302 sen (301.5 rounds up)', () {
      final t = OrderTotals.calculate(subtotalSen: 1005, sstPercent: 0);
      expect(t.grandTotalSen, 1005);
      expect(t.depositSen, 302);
    });

    test('SST is 6% of the net, and the deposit is 30% of the grand total', () {
      final t = OrderTotals.calculate(subtotalSen: 1000);
      expect(t.sstSen, 60);
      expect(t.grandTotalSen, 1060);
      expect(t.depositSen, 318);
    });

    test('voucher comes off before SST (owner order of operations)', () {
      final t = OrderTotals.calculate(
        subtotalSen: 10000,
        voucherDiscountSen: 1000,
      );
      expect(t.netSen, 9000);
      expect(t.sstSen, 540);
      expect(t.grandTotalSen, 9540);
      expect(t.depositSen, 2862);
    });

    test('SST rate 0% adds nothing (owner may set 0%)', () {
      final t = OrderTotals.calculate(subtotalSen: 5000, sstPercent: 0);
      expect(t.sstSen, 0);
      expect(t.grandTotalSen, 5000);
    });

    test('SST rounds half up at sen level (25 sen at 6% gives 2 sen)', () {
      final t = OrderTotals.calculate(subtotalSen: 25);
      expect(t.sstSen, 2);
    });

    test('full upfront payment makes the deposit the whole grand total', () {
      final t = OrderTotals.calculate(subtotalSen: 1000, depositPercent: 100);
      expect(t.depositSen, t.grandTotalSen);
    });

    test('balance after payments is never negative', () {
      final t = OrderTotals.calculate(subtotalSen: 1000, sstPercent: 0);
      expect(t.balanceAfter(300), 700);
      expect(t.balanceAfter(1000), 0);
      expect(t.balanceAfter(1200), 0);
    });

    test('rejects a zero subtotal', () {
      expect(() => OrderTotals.calculate(subtotalSen: 0), throwsArgumentError);
    });

    test('rejects a voucher bigger than the subtotal', () {
      expect(
        () => OrderTotals.calculate(subtotalSen: 500, voucherDiscountSen: 600),
        throwsArgumentError,
      );
    });

    test('rejects an SST rate outside 0 to 100', () {
      expect(
        () => OrderTotals.calculate(subtotalSen: 500, sstPercent: 101),
        throwsArgumentError,
      );
    });
  });

  group('formatRinggit', () {
    test('shows two decimal places', () {
      expect(formatRinggit(1005), 'RM 10.05');
      expect(formatRinggit(5), 'RM 0.05');
      expect(formatRinggit(100), 'RM 1.00');
    });
  });
}
