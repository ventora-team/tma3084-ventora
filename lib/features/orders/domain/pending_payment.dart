import 'money.dart';

/// A DuitNow or bank payment waiting for staff to verify it (FR-05).
class PendingPayment {
  const PendingPayment({
    required this.id,
    required this.orderNumber,
    required this.customer,
    required this.stage,
    required this.amountSen,
    required this.method,
  });

  final int id;
  final String orderNumber;
  final String customer;

  /// 'deposit' or 'balance'.
  final String stage;
  final int amountSen;

  /// 'duitnow_qr', 'bank_transfer' or 'other'.
  final String method;

  String get amountLabel => formatRinggit(amountSen);

  String get stageLabel => stage == 'deposit' ? 'Deposit' : 'Balance';

  String get methodLabel => switch (method) {
    'duitnow_qr' => 'DuitNow QR',
    'bank_transfer' => 'Bank transfer',
    _ => 'Other',
  };
}
