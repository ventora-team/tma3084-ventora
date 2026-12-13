
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:mawar_cake_house/features/vouchers/voucher.dart';
import 'package:mawar_cake_house/features/vouchers/voucher_form_page.dart';

List<Map<String, dynamic>> mockProducts = [
  {'id': 1, 'name': 'Chocolate Cake'},
  {'id': 2, 'name': 'Cheese Cake'},
];

bool failProductsRequest = false;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});

    await Supabase.initialize(
      url: 'http://localhost:54321',
      publishableKey: 'test-key',
      httpClient: MockClient((request) async {
        if (request.url.path.endsWith('/rest/v1/products')) {
          if (failProductsRequest) {
            return http.Response(
              'Test error',
              500,
              request: request,
            );
          }

          return http.Response(
            jsonEncode(mockProducts),
            200,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }

        return http.Response(
          '[]',
          200,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }),
    );
  });

  setUp(() {
    failProductsRequest = false;
    mockProducts = [
      {'id': 1, 'name': 'Chocolate Cake'},
      {'id': 2, 'name': 'Cheese Cake'},
    ];
  });

  Voucher existingVoucher({
    String startDate = '01/12/2026',
    String endDate = '31/12/2026',
  }) {
    return Voucher(
      id: 10,
      code: 'OLD10',
      discount: '10',
      points: '100',
      startDate: startDate,
      endDate: endDate,
      terms: 'Existing terms',
      coveredProducts: 'All products',
      status: 'Pause',
    );
  }

  Future<void> openForm(
    WidgetTester tester, {
    Voucher? voucher,
    required ValueChanged<Voucher?> onResult,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () async {
                final result = await Navigator.push<Voucher>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => VoucherFormPage(voucher: voucher),
                  ),
                );

                onResult(result);
              },
              child: const Text('Open Form'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Form'));
    await tester.pumpAndSettle();
  }

  Future<void> fillValidFields(WidgetTester tester) async {
    await tester.enterText(find.byType(TextFormField).at(0), 'NEW20');
    await tester.enterText(find.byType(TextFormField).at(1), '20');
    await tester.enterText(find.byType(TextFormField).at(2), '200');
  }

  testWidgets('displays create voucher form', (tester) async {
    await openForm(tester, onResult: (_) {});

    expect(find.text('Voucher Management'), findsOneWidget);
    expect(find.text('VOUCHER CODE'), findsOneWidget);
    expect(find.text('DISCOUNT AMOUNT (RM)'), findsOneWidget);
    expect(find.text('POINTS COST'), findsOneWidget);
    expect(find.text('START DATE'), findsOneWidget);
    expect(find.text('END DATE'), findsOneWidget);
    expect(find.text('VOUCHER TERMS'), findsOneWidget);
    expect(find.text('COVERED PRODUCTS'), findsOneWidget);
    expect(find.text('Confirm'), findsOneWidget);
  });

  testWidgets('displays edit voucher form with existing values', (
    tester,
  ) async {
    await openForm(
      tester,
      voucher: existingVoucher(),
      onResult: (_) {},
    );

    expect(find.text('Edit Voucher'), findsOneWidget);
    expect(find.text('OLD10'), findsOneWidget);
    expect(find.text('01/12/2026'), findsOneWidget);
    expect(find.text('31/12/2026'), findsOneWidget);
  });

  testWidgets('validates required fields', (tester) async {
    await openForm(tester, onResult: (_) {});

    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(find.text('This field is required'), findsNWidgets(3));
  });

  testWidgets('rejects invalid discount amount', (tester) async {
    await openForm(tester, onResult: (_) {});

    await tester.enterText(find.byType(TextFormField).at(0), 'NEW20');
    await tester.enterText(find.byType(TextFormField).at(1), '0');
    await tester.enterText(find.byType(TextFormField).at(2), '200');

    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a valid amount'), findsOneWidget);
  });

  testWidgets('rejects invalid points cost', (tester) async {
    await openForm(tester, onResult: (_) {});

    await tester.enterText(find.byType(TextFormField).at(0), 'NEW20');
    await tester.enterText(find.byType(TextFormField).at(1), '20');
    await tester.enterText(find.byType(TextFormField).at(2), '-1');

    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a valid whole'), findsOneWidget);
  });

  testWidgets('requires start and end dates', (tester) async {
    await openForm(tester, onResult: (_) {});

    await fillValidFields(tester);

    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(
      find.text('Please select the start and end dates.'),
      findsOneWidget,
    );
  });

  testWidgets('rejects end date before start date', (tester) async {
    await openForm(
      tester,
      voucher: existingVoucher(
        startDate: '20/12/2026',
        endDate: '10/12/2026',
      ),
      onResult: (_) {},
    );

    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(
      find.text('End date cannot be before start date.'),
      findsOneWidget,
    );
  });

  testWidgets('loads available products when selected products is chosen', (
    tester,
  ) async {
    await openForm(
      tester,
      voucher: existingVoucher(),
      onResult: (_) {},
    );

    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Selected products').last);
    await tester.pumpAndSettle();

    expect(find.text('SELECT PRODUCTS'), findsOneWidget);
    expect(find.text('Chocolate Cake'), findsOneWidget);
    expect(find.text('Cheese Cake'), findsOneWidget);
  });

  testWidgets('shows message when no product is selected', (tester) async {
    await openForm(
      tester,
      voucher: existingVoucher(),
      onResult: (_) {},
    );

    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Selected products').last);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Confirm'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(
      find.text('Please select at least one product.'),
      findsOneWidget,
    );
  });

  testWidgets('shows empty message when no products exist', (tester) async {
    mockProducts = [];

    await openForm(
      tester,
      voucher: existingVoucher(),
      onResult: (_) {},
    );

    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Selected products').last);
    await tester.pumpAndSettle();

    expect(find.text('No products available.'), findsOneWidget);
  });

  testWidgets('creates voucher with selected product', (tester) async {
    Voucher? result;

    await openForm(
      tester,
      voucher: existingVoucher(),
      onResult: (value) => result = value,
    );

    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Selected products').last);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byType(CheckboxListTile).first);
    await tester.tap(find.byType(CheckboxListTile).first);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.appliesToAllProducts, false);
    expect(result!.productIds, [1]);
    expect(result!.coveredProducts, 'Selected products');
  });

  testWidgets('returns edited voucher with original ID and status', (
    tester,
  ) async {
    Voucher? result;

    await openForm(
      tester,
      voucher: existingVoucher(),
      onResult: (value) => result = value,
    );

    await tester.enterText(find.byType(TextFormField).at(0), 'UPDATED20');
    await tester.enterText(find.byType(TextFormField).at(1), '20');

    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.id, 10);
    expect(result!.code, 'UPDATED20');
    expect(result!.discount, '20');
    expect(result!.status, 'Pause');
  });
}
