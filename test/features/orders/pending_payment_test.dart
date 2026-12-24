import 'package:flutter_test/flutter_test.dart';
import 'package:mawar_cake_house/features/orders/domain/pending_payment.dart';

void main() {
  test('labels a balance paid by bank transfer', () {
    const p = PendingPayment(
      id: 2,
      orderNumber: 'MCH-2026-12-0002',
      customer: 'Siti',
      stage: 'balance',
      amountSen: 7420,
      method: 'bank_transfer',
    );

    expect(p.stageLabel, 'Balance');
    expect(p.methodLabel, 'Bank transfer');
    expect(p.amountLabel, 'RM 74.20');
  });

  test('labels other methods as Other', () {
    const p = PendingPayment(
      id: 3,
      orderNumber: 'MCH-2026-12-0003',
      customer: 'Ravi',
      stage: 'deposit',
      amountSen: 1000,
      method: 'other',
    );

    expect(p.methodLabel, 'Other');
    expect(p.stageLabel, 'Deposit');
  });
}
