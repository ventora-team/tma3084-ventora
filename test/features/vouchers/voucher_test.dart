
import 'package:flutter_test/flutter_test.dart';
import 'package:mawar_cake_house/features/vouchers/voucher.dart';

void main() {
  group('Voucher', () {
    Voucher createVoucher({
      DateTime? expiresAt,
      String status = 'Active',
    }) {
      return Voucher(
        code: 'TEST10',
        discount: '10',
        points: '100',
        startDate: '2026-12-01',
        endDate: '2026-12-31',
        terms: 'Test terms',
        coveredProducts: 'All products',
        status: status,
        expiresAt: expiresAt,
      );
    }

    test('uses default values', () {
      final voucher = createVoucher();

      expect(voucher.appliesToAllProducts, true);
      expect(voucher.productIds, isEmpty);
      expect(voucher.id, isNull);
      expect(voucher.expiresAt, isNull);
    });

    test('returns Active when voucher has not expired', () {
      final voucher = createVoucher(
        expiresAt: DateTime.now().add(const Duration(days: 1)),
      );

      expect(voucher.displayStatus, 'Active');
    });

    test('returns Expired when expiry date has passed', () {
      final voucher = createVoucher(
        expiresAt: DateTime.now().subtract(const Duration(days: 1)),
      );

      expect(voucher.displayStatus, 'Expired');
    });

    test('returns Expired when expiry time is now', () {
      final voucher = createVoucher(
        expiresAt: DateTime.now(),
      );

      expect(voucher.displayStatus, 'Expired');
    });

    test('preserves Pause status when not expired', () {
      final voucher = createVoucher(
        status: 'Pause',
        expiresAt: DateTime.now().add(const Duration(days: 1)),
      );

      expect(voucher.displayStatus, 'Pause');
    });

    test('formats discount text correctly', () {
      final voucher = createVoucher();

      expect(voucher.discountText, 'Discount RM 10');
    });
  });
}
