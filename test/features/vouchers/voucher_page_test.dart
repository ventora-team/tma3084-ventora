import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:mawar_cake_house/features/vouchers/voucher_page.dart';

bool failVoucherRequest = false;

final mockVouchers = [
  {
    'id': 1,
    'code': 'ACTIVE10',
    'discount_amount': 10,
    'points_cost': 100,
    'start_date': '2026-12-01',
    'end_date': '2026-12-31',
    'expires_at': null,
    'terms': 'Active voucher',
    'status': 'Active',
    'applies_to_all_products': true,
    'voucher_products': [],
  },
  {
    'id': 2,
    'code': 'PAUSE20',
    'discount_amount': 20,
    'points_cost': 200,
    'start_date': '2026-12-01',
    'end_date': '2026-12-31',
    'expires_at': null,
    'terms': 'Paused voucher',
    'status': 'Pause',
    'applies_to_all_products': true,
    'voucher_products': [],
  },
  {
    'id': 3,
    'code': 'EXPIRED30',
    'discount_amount': 30,
    'points_cost': 300,
    'start_date': '2026-12-01',
    'end_date': '2026-12-10',
    'expires_at': '2026-12-10T15:59:59Z',
    'terms': 'Expired voucher',
    'status': 'Active',
    'applies_to_all_products': true,
    'voucher_products': [],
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
        if (request.url.path.endsWith('/rest/v1/vouchers')) {
          if (failVoucherRequest) {
            return http.Response('Test error', 500);
          }

          return http.Response(
            jsonEncode(mockVouchers),
            200,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }

        return http.Response(
          '[]',
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
  });

  setUp(() {
    failVoucherRequest = false;
  });

  Future<void> openPage(WidgetTester tester, {bool isOwner = true}) async {
    await tester.pumpWidget(
      MaterialApp(
        home: isOwner ? const VoucherPage() : const VoucherPage.staff(),
      ),
    );

    await tester.pumpAndSettle();
  }

  testWidgets('displays loaded vouchers', (tester) async {
    await openPage(tester);

    expect(find.text('Voucher Management'), findsOneWidget);
    expect(find.text('CODE: ACTIVE10'), findsOneWidget);
    expect(find.text('CODE: PAUSE20'), findsOneWidget);
    expect(find.text('CODE: EXPIRED30'), findsOneWidget);
  });

  testWidgets('displays all voucher filters', (tester) async {
    await openPage(tester);

    expect(find.text('All'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);
    expect(find.text('Pause').first, findsOneWidget);
    expect(find.text('Expired'), findsOneWidget);
  });

  testWidgets('filters active vouchers', (tester) async {
    await openPage(tester);

    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();

    expect(find.text('CODE: ACTIVE10'), findsOneWidget);
    expect(find.text('CODE: PAUSE20'), findsNothing);
    expect(find.text('CODE: EXPIRED30'), findsNothing);
  });

  testWidgets('filters paused vouchers', (tester) async {
    await openPage(tester);

    await tester.tap(find.text('Pause').first);
    await tester.pumpAndSettle();

    expect(find.text('CODE: PAUSE20'), findsOneWidget);
    expect(find.text('CODE: ACTIVE10'), findsNothing);
  });

  testWidgets('filters expired vouchers', (tester) async {
    await openPage(tester);

    await tester.tap(find.text('Expired'));
    await tester.pumpAndSettle();

    expect(find.text('CODE: EXPIRED30'), findsOneWidget);
    expect(find.text('CODE: ACTIVE10'), findsNothing);
  });

  testWidgets('owner can see Pause and Edit actions', (tester) async {
    await openPage(tester);

    expect(find.text('Pause'), findsWidgets);
    expect(find.text('Edit'), findsNWidgets(3));
  });

  testWidgets('staff can view vouchers but cannot manage them', (tester) async {
    await openPage(tester, isOwner: false);

    expect(find.text('CODE: ACTIVE10'), findsOneWidget);
    expect(find.text('+ Add Voucher'), findsNothing);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Resume'), findsNothing);

    // Staff cannot pause active vouchers.
    final pauseButtons = tester.widgetList<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Pause'),
    );

    // Only the Pause filter should be visible, not the action button.
    expect(pauseButtons.length, 1);
  });

  testWidgets('displays empty state when no vouchers exist', (tester) async {
    mockVouchers.clear();

    await openPage(tester);

    expect(find.text('NO VOUCHERS AVAILABLE'), findsOneWidget);

    mockVouchers.addAll([
      {
        'id': 1,
        'code': 'ACTIVE10',
        'discount_amount': 10,
        'points_cost': 100,
        'start_date': '2026-12-01',
        'end_date': '2026-12-31',
        'expires_at': null,
        'terms': '',
        'status': 'Active',
        'applies_to_all_products': true,
        'voucher_products': [],
      },
    ]);
  });

  testWidgets('displays error state when loading fails', (tester) async {
    failVoucherRequest = true;

    await openPage(tester);

    expect(find.text('UNABLE TO LOAD VOUCHERS'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });
}
