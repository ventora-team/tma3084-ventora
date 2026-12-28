import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mawar_cake_house/features/orders/data/supabase_order_store.dart';
import 'package:mawar_cake_house/features/orders/domain/order.dart';
import 'package:mawar_cake_house/features/orders/presentation/order_details_screen.dart';
import 'package:mawar_cake_house/features/receipts/receipt_data.dart';

/// Returns canned receipt data, so no database is called.
class _FakeStore extends SupabaseOrderStore {
  _FakeStore({this.lines, this.fail = false});

  final List<ReceiptLine>? lines;
  final bool fail;

  @override
  Future<ReceiptData> fetchReceipt(int id) async {
    if (fail) throw Exception('offline');
    return ReceiptData(
      orderNumber: 'MCH-2026-12-0001',
      customerName: 'Test',
      customerPhone: '',
      pickupAt: DateTime(2026, 12, 26),
      channel: 'walk_in',
      lines: lines ?? const [],
      subtotalSen: 0,
      voucherCode: '',
      voucherDiscountSen: 0,
      sstRate: 6,
      sstSen: 0,
      grandTotalSen: 0,
      pointsUsed: 0,
      pointsEarned: 0,
      payments: const [],
    );
  }
}

Order _order({int? dbId}) => Order(
  id: 'MCH-LOCAL',
  customer: 'Test',
  pickupDate: DateTime(2026, 12, 26),
  totalSen: 5000,
  status: OrderStatus.received,
  dbId: dbId,
);

void _setLargeView(WidgetTester tester) {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(800, 1600);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets('Items says so when the order is not saved', (tester) async {
    _setLargeView(tester);
    await tester.pumpWidget(
      MaterialApp(home: OrderDetailsScreen(order: _order())),
    );
    await tester.pumpAndSettle();

    expect(find.text('No items found.'), findsOneWidget);
  });

  testWidgets('Items lists name, size, quantity and line total', (
    tester,
  ) async {
    _setLargeView(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: OrderDetailsScreen(
          order: _order(dbId: 1),
          store: _FakeStore(
            lines: [
              ReceiptLine(
                name: 'Chocolate',
                size: '6 inch',
                quantity: 2,
                unitPriceSen: 4500,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Chocolate (6 inch) x2'), findsOneWidget);
    expect(find.text('No items found.'), findsNothing);
  });

  testWidgets('Items shows the empty message when loading fails', (
    tester,
  ) async {
    _setLargeView(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: OrderDetailsScreen(
          order: _order(dbId: 1),
          store: _FakeStore(fail: true),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No items found.'), findsOneWidget);
  });

  testWidgets('Preview receipt needs a saved order', (tester) async {
    _setLargeView(tester);
    await tester.pumpWidget(
      MaterialApp(home: OrderDetailsScreen(order: _order())),
    );

    await tester.ensureVisible(find.text('Preview receipt'));
    await tester.tap(find.text('Preview receipt'));
    await tester.pump();

    expect(find.text('This order is not saved yet.'), findsOneWidget);
  });

  testWidgets('Download PDF needs a saved order', (tester) async {
    _setLargeView(tester);
    await tester.pumpWidget(
      MaterialApp(home: OrderDetailsScreen(order: _order())),
    );

    await tester.ensureVisible(find.text('Download PDF'));
    await tester.tap(find.text('Download PDF'));
    await tester.pump();

    expect(find.text('This order is not saved yet.'), findsOneWidget);
  });
}
