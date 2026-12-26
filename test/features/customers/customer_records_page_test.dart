import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mawar_cake_house/app/session.dart';
import 'package:mawar_cake_house/features/customers/presentation/customer_records_page.dart';

Future<void> _pump(WidgetTester tester) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(800, 1600);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    const MaterialApp(home: Scaffold(body: CustomerRecordsPage())),
  );
  await tester.pump();
}

void main() {
  tearDown(() => currentRole.value = Role.staff);

  testWidgets('owner sees look up and remove buttons', (tester) async {
    currentRole.value = Role.owner;
    await _pump(tester);

    expect(find.text('Look up'), findsOneWidget);
    expect(find.text('Remove customer data'), findsOneWidget);
  });

  testWidgets('staff sees look up but not remove', (tester) async {
    currentRole.value = Role.staff;
    await _pump(tester);

    expect(find.text('Look up'), findsOneWidget);
    expect(find.text('Remove customer data'), findsNothing);
  });

  testWidgets('look up with an empty phone asks for a number', (tester) async {
    currentRole.value = Role.owner;
    await _pump(tester);

    await tester.tap(find.text('Look up'));
    await tester.pump();

    expect(find.text('Enter a phone number.'), findsOneWidget);
  });

  testWidgets('cancelling the removal dialog changes nothing', (tester) async {
    currentRole.value = Role.owner;
    await _pump(tester);

    await tester.enterText(find.byType(TextField), '0123456789');
    await tester.tap(find.text('Remove customer data'));
    await tester.pumpAndSettle();

    expect(find.text("Remove this customer's data?"), findsOneWidget);

    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();

    expect(find.text("Remove this customer's data?"), findsNothing);
    expect(find.text('Customer data removed.'), findsNothing);
  });
}
