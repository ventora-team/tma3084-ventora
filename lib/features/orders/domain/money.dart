// Money in integer sen (1/100 of RM), with half-up rounding (SRS BR-02, SDS 2.3).
// Doubles are never used for stored money, so deposits and SST do not drift.

/// Half-up division of [numerator] by [denominator] for non-negative values.
/// Example: 1005 * 30 / 100 = 301.5 -> 302.
int roundHalfUp(int numerator, int denominator) {
  assert(numerator >= 0 && denominator > 0);
  return (numerator + denominator ~/ 2) ~/ denominator;
}

/// Totals for one order, in sen (FR-05). Pure calculation, so it can be unit tested.
///
/// Order of operations (owner decisions, 21 Dec 2026):
/// 1. subtotal, 2. minus voucher = net, 3. SST on the net = [sstPercent]% of net,
/// 4. grand total = net + SST, 5. deposit = 30% of the grand total,
/// 6. points are applied after this (FR-09), so they are not part of this class.
class OrderTotals {
  OrderTotals._({
    required this.subtotalSen,
    required this.voucherDiscountSen,
    required this.netSen,
    required this.sstPercent,
    required this.sstSen,
    required this.grandTotalSen,
    required this.depositSen,
  });

  /// Builds totals from the sale amount and voucher discount.
  ///
  /// [sstPercent] is the owner's SST rate (default 6, 0 allowed). It is stored on
  /// the order when the order is created, so later rate changes do not alter it.
  /// [depositPercent] is 30 for the deposit arrangement and 100 for full upfront payment.
  factory OrderTotals.calculate({
    required int subtotalSen,
    int voucherDiscountSen = 0,
    int sstPercent = 6,
    int depositPercent = 30,
  }) {
    if (subtotalSen <= 0) {
      throw ArgumentError.value(
        subtotalSen,
        'subtotalSen',
        'must be above zero',
      );
    }
    if (voucherDiscountSen < 0 || voucherDiscountSen > subtotalSen) {
      throw ArgumentError.value(
        voucherDiscountSen,
        'voucherDiscountSen',
        'must be between 0 and the subtotal',
      );
    }
    if (sstPercent < 0 || sstPercent > 100) {
      throw ArgumentError.value(sstPercent, 'sstPercent', 'must be 0 to 100');
    }
    if (depositPercent < 1 || depositPercent > 100) {
      throw ArgumentError.value(
        depositPercent,
        'depositPercent',
        'must be 1 to 100',
      );
    }

    final net = subtotalSen - voucherDiscountSen;
    final sst = roundHalfUp(net * sstPercent, 100);
    final grand = net + sst;
    final deposit = roundHalfUp(grand * depositPercent, 100);

    return OrderTotals._(
      subtotalSen: subtotalSen,
      voucherDiscountSen: voucherDiscountSen,
      netSen: net,
      sstPercent: sstPercent,
      sstSen: sst,
      grandTotalSen: grand,
      depositSen: deposit,
    );
  }

  final int subtotalSen;
  final int voucherDiscountSen;
  final int netSen;
  final int sstPercent;
  final int sstSen;
  final int grandTotalSen;

  /// Amount due at the deposit stage (or the full amount for upfront payment).
  final int depositSen;

  /// Balance still to pay once [paidSen] has been confirmed. Never negative.
  /// Overpayment is refused by the payment rules (FR-05), so this is the remaining due.
  int balanceAfter(int paidSen) {
    if (paidSen < 0) {
      throw ArgumentError.value(paidSen, 'paidSen', 'must not be negative');
    }
    final left = grandTotalSen - paidSen;
    return left < 0 ? 0 : left;
  }
}

/// Formats sen as "RM 10.05". Display only; never used for calculation.
String formatRinggit(int sen) {
  final sign = sen < 0 ? '-' : '';
  final abs = sen.abs();
  final ringgit = abs ~/ 100;
  final cents = (abs % 100).toString().padLeft(2, '0');
  return 'RM $sign$ringgit.$cents';
}
