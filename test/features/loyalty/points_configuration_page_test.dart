
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mawar_cake_house/app/session.dart';
import 'package:mawar_cake_house/features/loyalty/points_configuration_page.dart';

final mockProducts = [
  {'id': 1, 'name': 'Chocolate Cake', 'points': 50},
  {'id': 2, 'name': 'Vanilla Cake', 'points': 30},
];

bool failProductRequest = false;

void main() {
    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      await Supabase.initialize(
      url: 'http://localhost:54321',
      publishableKey: 'test-key',
      httpClient: MockClient((request) async {
        if (request.url.path.endsWith('/rest/v1/products')) {
          if (failProductRequest) {
           return http.Response('Test error', 500, request: request);
          }

          if (request.method == 'PATCH') {
             return http.Response('', 204, request: request);
            }

                        return http.Response(
                jsonEncode(mockProducts),
                200,
                request: request,
                headers: {
                  'content-type': 'application/json',
                  'content-range': '0-1/2',
                },
          );
        }

        return http.Response('[]', 200);
      }),
    );
  });

  setUp(() {
    failProductRequest = false;
    currentRole.value = Role.owner;
  });

  Future<void> openPage(WidgetTester tester) async {
  await tester.pumpWidget(
    const MaterialApp(
      home: Scaffold(
        body: PointsConfigurationPage(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

  testWidgets('displays loaded products and points', (tester) async {
    await openPage(tester);

    expect(find.text('Points Configuration'), findsOneWidget);
    expect(find.text('Chocolate Cake'), findsOneWidget);
    expect(find.text('Vanilla Cake'), findsOneWidget);
    expect(find.text('50'), findsOneWidget);
    expect(find.text('30'), findsOneWidget);
  });

  testWidgets('owner can edit product points', (tester) async {
    await openPage(tester);

    await tester.enterText(find.byType(TextField).first, '100');
    await tester.tap(find.byIcon(Icons.save_outlined).first);
    await tester.pumpAndSettle();

    expect(find.text('Product points updated.'), findsOneWidget);
  });

  testWidgets('rejects negative points', (tester) async {
    await openPage(tester);

    await tester.enterText(find.byType(TextField).first, '-10');
    await tester.tap(find.byIcon(Icons.save_outlined).first);
    await tester.pumpAndSettle();

    expect(
      find.text('Enter a valid non-negative whole number.'),
      findsOneWidget,
    );
  });

  testWidgets('rejects non-numeric points', (tester) async {
    await openPage(tester);

    await tester.enterText(find.byType(TextField).first, 'abc');
    await tester.tap(find.byIcon(Icons.save_outlined).first);
    await tester.pumpAndSettle();

    expect(
      find.text('Enter a valid non-negative whole number.'),
      findsOneWidget,
    );
  });

  testWidgets('staff cannot edit product points', (tester) async {
    currentRole.value = Role.staff;

    await openPage(tester);

    expect(find.byIcon(Icons.save_outlined), findsNothing);
    expect(tester.widget<TextField>(find.byType(TextField).first).enabled, false);
  });

  testWidgets('displays empty state when no products exist', (tester) async {
    mockProducts.clear();

    await openPage(tester);

    expect(find.text('No products found.'), findsOneWidget);

    mockProducts.addAll([
      {'id': 1, 'name': 'Chocolate Cake', 'points': 50},
      {'id': 2, 'name': 'Vanilla Cake', 'points': 30},
    ]);
  });

  testWidgets('displays error state when loading fails', (tester) async {
    failProductRequest = true;

    await openPage(tester);

    expect(find.text('No products found.'), findsOneWidget);
  });
}
