/// What one receipt shows (SRS FR-15). Money is in sen. Built from the database.
class ReceiptLine {
  ReceiptLine({
    required this.name,
    required this.size,
    required this.quantity,
    required this.unitPriceSen,
  });

  final String name;
  final String size;
  final int quantity;
  final int unitPriceSen;

  int get lineTotalSen => quantity * unitPriceSen;
}

class ReceiptPayment {
  ReceiptPayment({
    required this.stage,
    required this.amountSen,
    required this.method,
    required this.status,
  });

  /// 'deposit' or 'balance'.
  final String stage;
  final int amountSen;
  final String method;

  /// 'confirmed' or 'pending_verification' (or 'forfeited' / 'voided').
  final String status;
}

class ReceiptData {
  ReceiptData({
    required this.orderNumber,
    required this.customerName,
    required this.customerPhone,
    required this.pickupAt,
    required this.channel,
    required this.lines,
    required this.subtotalSen,
    required this.voucherCode,
    required this.voucherDiscountSen,
    required this.sstRate,
    required this.sstSen,
    required this.grandTotalSen,
    required this.pointsUsed,
    required this.pointsEarned,
    required this.payments,
  });

  final String orderNumber;
  final String customerName;
  final String customerPhone;
  final DateTime pickupAt;
  final String channel;
  final List<ReceiptLine> lines;
  final int subtotalSen;

  /// Empty when no voucher was used.
  final String voucherCode;
  final int voucherDiscountSen;
  final int sstRate;
  final int sstSen;
  final int grandTotalSen;

  /// Points only, not RM (owner decision, 22 Dec): receipts show points counts.
  final int pointsUsed;
  final int pointsEarned;
  final List<ReceiptPayment> payments;
}
