
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:mawar_cake_house/features/loyalty/loyalty_page.dart';

bool failOrderRequest = false;
bool hasCustomerOrder = true;

final mockHistory = [
  {
    'id': 1,
    'order_id': 101,
    'points': 50,
    'expires_at': '2027-12-31T00:00:00Z',
    'reason': 'Purchase',
    'created_at': '2026-12-20T00:00:00Z',
  },
  {
    'id': 2,
    'order_id': null,
    'points': -20,
    'expires_at': null,
    'reason': 'Voucher redemption',
    'created_at': '2026-12-21T00:00:00Z',
  },
];

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});

    await Supabase.initialize(
      url: 'http://localhost:54321',
      publishableKey: 'test-key',
      httpClient: MockClient((request) async {
        final path = request.url.path;

        if (path.endsWith('/rest/v1/orders')) {
          if (failOrderRequest) {
            return http.Response(
              'Test error',
              500,
              request: request,
            );
          }

          return http.Response(
            jsonEncode(hasCustomerOrder ? [{'id': 101}] : []),
            200,
            request: request,
            headers: {
              'content-type': 'application/json',
              'content-range': hasCustomerOrder ? '0-0/1' : '*/0',
            },
          );
        }

        if (path.endsWith('/rest/v1/points_balance')) {
          return http.Response(
            jsonEncode({'balance': 120}),
            200,
            request: request,
            headers: {'content-type': 'application/json'},
          );
        }

        if (path.endsWith('/rest/v1/points_ledger')) {
          return http.Response(
            jsonEncode(mockHistory),
            200,
            request: request,
            headers: {
              'content-type': 'application/json',
              'content-range': '0-1/2',
            },
          );
        }

        if (path.endsWith('/rest/v1/loyalty_consents')) {
          return http.Response(
            jsonEncode({'consent_given': true}),
            200,
            request: request,
            headers: {'content-type': 'application/json'},
          );
        }

        return http.Response('[]', 200);
      }),
    );
  });

  setUp(() {
    failOrderRequest = false;
    hasCustomerOrder = true;
  });

  Future<void> openPage(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: LoyaltyPage()),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> searchCustomer(
    WidgetTester tester,
    String phone,
  ) async {
    await tester.enterText(find.byType(TextField), phone);
    await tester.tap(find.text('Find customer'));
    await tester.pumpAndSettle();
  }

  testWidgets('displays initial loyalty page', (tester) async {
    await openPage(tester);

    expect(find.text('Points Management'), findsOneWidget);
    expect(find.text('Customer phone number'), findsOneWidget);
    expect(find.text('Find customer'), findsOneWidget);
    expect(
      find.text('Customer details will appear here.'),
      findsOneWidget,
    );
    expect(find.text('NO HISTORY'), findsOneWidget);
  });

  testWidgets('rejects empty phone number', (tester) async {
    await openPage(tester);

    await tester.tap(find.text('Find customer'));
    await tester.pump();

    expect(
      find.text('Please enter a phone number.'),
      findsOneWidget,
    );
  });

  testWidgets('rejects invalid Malaysian phone number', (tester) async {
    await openPage(tester);

    await searchCustomer(tester, '012345');

    expect(
      find.text(
        'Enter a valid Malaysian mobile number, such as 0192684698 or +60192684698.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('displays no customer found when no order exists', (
    tester,
  ) async {
    hasCustomerOrder = false;

    await openPage(tester);
    await searchCustomer(tester, '0192684698');

    expect(find.text('NO CUSTOMER FOUND'), findsOneWidget);
    expect(
      find.text('No order was found for this phone number.'),
      findsOneWidget,
    );
    expect(find.text('NO HISTORY'), findsOneWidget);
  });

  testWidgets('displays customer balance and points history', (
    tester,
  ) async {
    await openPage(tester);
    await searchCustomer(tester, '0192684698');

    expect(find.text('120 pts'), findsOneWidget);
    expect(find.text('Loyalty Consent'), findsOneWidget);
    expect(find.text('Agreed'), findsOneWidget);

    expect(find.text('Order 101'), findsOneWidget);
    expect(find.text('Voucher redemption'), findsOneWidget);
    expect(find.text('Earned'), findsOneWidget);
    expect(find.text('Redeemed'), findsOneWidget);
    expect(find.text('+50 pts'), findsOneWidget);
    expect(find.text('-20 pts'), findsOneWidget);
  });

  testWidgets('displays error when customer lookup fails', (
    tester,
  ) async {
    failOrderRequest = true;

    await openPage(tester);
    await searchCustomer(tester, '0192684698');

    expect(find.text('ERROR'), findsOneWidget);
    expect(
      find.text(
        'Unable to retrieve customer data. Please try again.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('displays consent actions for a customer', (tester) async {
    await openPage(tester);
    await searchCustomer(tester, '0192684698');

    expect(find.text('Agree'), findsOneWidget);
    expect(find.text('Decline'), findsOneWidget);
  });

  testWidgets('shows consent error when saving without an authenticated user', (
    tester,
  ) async {
    await openPage(tester);
    await searchCustomer(tester, '0192684698');

    await tester.tap(find.text('Agree'));
    await tester.pumpAndSettle();

    expect(
      find.text('Unable to save customer consent.'),
      findsOneWidget,
    );
  });
}
