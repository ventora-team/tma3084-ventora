import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mawar_cake_house/features/orders/domain/order_rules.dart';
import 'package:mawar_cake_house/features/orders/presentation/new_order_screen.dart';

Future<void> pumpOrder(WidgetTester t) async {
  t.view.physicalSize = const Size(800, 2400);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(const MaterialApp(home: NewOrderScreen()));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('Confirm is disabled until the form is complete', (t) async {
    await pumpOrder(t);
    // The screen opens on Walk-in with Pay in full, so the label is "Confirm and collect".
    final button = t.widget<FilledButton>(find.byType(FilledButton));
    expect(button.onPressed, isNull);
  });

  test('deposit is 30% and balance is 70% of the total', () {
    expect(depositOf(100), closeTo(30, 0.001));
    expect(balanceOf(100), closeTo(70, 0.001));
  });

  testWidgets('choosing Other asks for a description', (t) async {
    await pumpOrder(t);
    expect(find.text('Describe the other allergy'), findsNothing);
    await t.tap(find.widgetWithText(FilterChip, 'Other'));
    await t.pump();
    expect(find.text('Describe the other allergy'), findsOneWidget);
  });

  testWidgets('None clears the other allergy choices', (t) async {
    await pumpOrder(t);
    await t.tap(find.widgetWithText(FilterChip, 'Nuts'));
    await t.pump();
    await t.tap(find.widgetWithText(FilterChip, 'None'));
    await t.pump();
    final nuts = t.widget<FilterChip>(find.widgetWithText(FilterChip, 'Nuts'));
    expect(nuts.selected, isFalse);
  });
}
