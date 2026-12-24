import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mawar_cake_house/features/orders/data/order_store.dart';
import 'package:mawar_cake_house/features/orders/domain/order.dart';
import 'package:mawar_cake_house/features/orders/presentation/new_order_screen.dart';
import 'package:mawar_cake_house/features/orders/presentation/order_details_screen.dart';
import 'package:mawar_cake_house/features/orders/presentation/order_list_screen.dart';

class FakeStore implements OrderStore {
  List<Order> orders = [
    Order(
      id: 1,
      number: 'MCH-2026-12-0001',
      status: OrderStatus.preparing,
      pickupAt: DateTime(2026, 12, 30, 14),
      grandTotalSen: 1005,
      customerName: 'Aina',
    ),
  ];

  final calls = <String>[];

  @override
  Future<List<Order>> fetchOrders() async => orders;

  @override
  Future<List<OrderProduct>> fetchProducts() async => const [
    OrderProduct(1, 'Chocolate', [ProductSize(2, 'Standard', 10000)]),
  ];

  @override
  Future<String> createOrder(NewOrder order) async {
    calls.add('create');
    return 'MCH-2026-12-0002';
  }

  @override
  Future<void> setStatus(
    int orderId,
    OrderStatus to, {
    String note = '',
  }) async => calls.add(to.db);

  @override
  Future<void> reopen(int orderId) async => calls.add('reopen');

  @override
  Future<void> recordBalance(int orderId, String method) async =>
      calls.add('balance $method');

  @override
  Future<void> confirmPayment(int paymentId) async => calls.add('confirm');
}

Future<void> pump(WidgetTester t, Widget screen) async {
  t.view.physicalSize = const Size(800, 3000);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);

  await t.pumpWidget(MaterialApp(home: screen));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('Save is disabled until the form is complete', (t) async {
    await pump(t, NewOrderScreen(store: FakeStore()));

    final button = t.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Save order'),
    );

    expect(button.onPressed, isNull);
  });

  testWidgets('order total includes SST without recording a deposit', (
    t,
  ) async {
    await pump(t, NewOrderScreen(store: FakeStore()));

    await t.tap(find.text('Flavour'));
    await t.pumpAndSettle();

    await t.tap(find.text('Chocolate').last);
    await t.pumpAndSettle();

    expect(find.text('RM 106.00'), findsOneWidget);
    expect(find.text('RM 31.80'), findsNothing);
    expect(find.text('RM 74.20'), findsNothing);
  });

  testWidgets('choosing Other asks for a description', (t) async {
    await pump(t, NewOrderScreen(store: FakeStore()));

    expect(find.text('Describe the other allergy'), findsNothing);

    await t.tap(find.widgetWithText(FilterChip, 'Other'));
    await t.pump();

    expect(find.text('Describe the other allergy'), findsOneWidget);
  });

  testWidgets('None clears the other allergy choices', (t) async {
    await pump(t, NewOrderScreen(store: FakeStore()));

    await t.tap(find.widgetWithText(FilterChip, 'Nuts'));
    await t.pump();

    await t.tap(find.widgetWithText(FilterChip, 'None'));
    await t.pump();

    final nuts = t.widget<FilterChip>(find.widgetWithText(FilterChip, 'Nuts'));

    expect(nuts.selected, isFalse);
  });

  testWidgets('the list shows saved orders and advances them', (t) async {
    final store = FakeStore();

    await pump(t, OrderListScreen(store: store));

    expect(find.text('MCH-2026-12-0001'), findsWidgets);

    await t.tap(find.text('Mark ready'));
    await t.pumpAndSettle();

    expect(store.calls, ['ready']);
  });

  testWidgets('details records the balance payment', (t) async {
    final store = FakeStore();

    await pump(t, OrderDetailsScreen(store: store, order: store.orders.first));

    await t.tap(find.text('Record payment'));
    await t.pumpAndSettle();

    expect(store.calls, ['balance cash']);
  });
}
