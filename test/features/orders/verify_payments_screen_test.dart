import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mawar_cake_house/features/orders/data/supabase_order_store.dart';
import 'package:mawar_cake_house/features/orders/domain/pending_payment.dart';
import 'package:mawar_cake_house/features/orders/presentation/verify_payments_screen.dart';

class _FakeStore extends SupabaseOrderStore {
  _FakeStore({this.payments = const [], this.fail = false});

  final List<PendingPayment> payments;
  final bool fail;
  final List<int> verified = [];

  @override
  Future<List<PendingPayment>> fetchPendingPayments() async {
    if (fail) throw Exception('network down');
    return payments;
  }

  @override
  Future<void> verifyPayment(int paymentId) async {
    verified.add(paymentId);
  }
}

const _deposit = PendingPayment(
  id: 1,
  orderNumber: 'MCH-2026-12-0001',
  customer: 'Ali',
  stage: 'deposit',
  amountSen: 3000,
  method: 'duitnow_qr',
);

Widget _app(SupabaseOrderStore store) =>
    MaterialApp(home: VerifyPaymentsScreen(store: store));

void main() {
  testWidgets('lists payments waiting for verification', (tester) async {
    await tester.pumpWidget(_app(_FakeStore(payments: [_deposit])));
    await tester.pumpAndSettle();

    expect(find.text('MCH-2026-12-0001 · Ali'), findsOneWidget);
    expect(find.text('Deposit · DuitNow QR · RM 30.00'), findsOneWidget);
    expect(find.text('Verify'), findsOneWidget);
  });

  testWidgets('shows the empty state when nothing waits', (tester) async {
    await tester.pumpWidget(_app(_FakeStore()));
    await tester.pumpAndSettle();

    expect(find.text('No payments waiting for verification'), findsOneWidget);
  });

  testWidgets('shows an error with retry when loading fails', (tester) async {
    await tester.pumpWidget(_app(_FakeStore(fail: true)));
    await tester.pumpAndSettle();

    expect(find.text('Could not load payments'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('Verify confirms the payment through the store', (tester) async {
    final store = _FakeStore(payments: [_deposit]);
    await tester.pumpWidget(_app(store));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Verify'));
    await tester.pumpAndSettle();

    expect(store.verified, [1]);
    expect(find.text('Verified MCH-2026-12-0001 · Deposit.'), findsOneWidget);
  });
}
