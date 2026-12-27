import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mawar_cake_house/features/orders/domain/order.dart';
import 'package:mawar_cake_house/features/orders/presentation/order_details_screen.dart';

/// An order with no database id, so actions stop before calling the server.
Order _unsavedOrder() => Order(
  id: 'MCH-LOCAL',
  customer: 'Test',
  pickupDate: DateTime(2026, 12, 26),
  totalSen: 5000,
  status: OrderStatus.received,
);

void main() {
  testWidgets('Cancel order needs a database order', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(home: OrderDetailsScreen(order: _unsavedOrder())),
    );

    await tester.ensureVisible(find.text('Cancel order'));
    await tester.tap(find.text('Cancel order'));
    await tester.pump();

    expect(
      find.text('This order is not linked to the database.'),
      findsOneWidget,
    );
  });

  testWidgets('Record payment needs a database order', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(home: OrderDetailsScreen(order: _unsavedOrder())),
    );

    await tester.ensureVisible(find.text('Record payment'));
    await tester.tap(find.text('Record payment'));
    await tester.pump();

    expect(
      find.text('This order is not linked to the database.'),
      findsOneWidget,
    );
  });
}
