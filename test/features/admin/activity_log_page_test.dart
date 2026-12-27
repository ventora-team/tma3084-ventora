
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:mawar_cake_house/features/admin/presentation/activity_log_page.dart';

bool failActivityRequest = false;
List<Map<String, dynamic>> mockActivities = [];

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});

    await Supabase.initialize(
      url: 'http://localhost:54321',
      publishableKey: 'test-key',
      httpClient: MockClient((request) async {
        if (request.url.path.endsWith('/rest/v1/activity_log')) {
          if (failActivityRequest) {
            return http.Response(
              'Test error',
              500,
              request: request,
            );
          }

          return http.Response(
            jsonEncode(mockActivities),
            200,
            request: request,
            headers: {
              'content-type': 'application/json',
              'content-range': '0-${mockActivities.length - 1}/${mockActivities.length}',
            },
          );
        }

        return http.Response('[]', 200);
      }),
    );
  });

  setUp(() {
    failActivityRequest = false;
    mockActivities = [
      {
        'id': 1,
        'event_type': 'account',
        'summary': 'Staff account created',
        'created_at': '2026-12-20T10:30:00Z',
      },
      {
        'id': 2,
        'event_type': 'role',
        'summary': 'Staff role updated',
        'created_at': '2026-12-21T12:00:00Z',
      },
      {
        'id': 3,
        'event_type': 'password',
        'summary': 'Password changed',
        'created_at': '2026-12-22T08:15:00Z',
      },
    ];
  });

  Future<void> openPage(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: ActivityLogPage()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('displays activity log entries', (tester) async {
    await openPage(tester);

    expect(find.text('Staff account created'), findsOneWidget);
    expect(find.text('Staff role updated'), findsOneWidget);
    expect(find.text('Password changed'), findsOneWidget);
  });

  testWidgets('displays the correct icons for activity types', (
    tester,
  ) async {
    await openPage(tester);

    expect(find.byIcon(Icons.person_outline), findsOneWidget);
    expect(
      find.byIcon(Icons.admin_panel_settings_outlined),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.lock_outline), findsOneWidget);
  });

  testWidgets('displays empty state when there is no activity', (
    tester,
  ) async {
    mockActivities = [];

    await openPage(tester);

    expect(find.text('No activity yet.'), findsOneWidget);
  });

  testWidgets('displays error when activity loading fails', (
    tester,
  ) async {
    failActivityRequest = true;

    await openPage(tester);

    expect(find.text('Could not load activity.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('retry loads activity after an error', (tester) async {
    failActivityRequest = true;

    await openPage(tester);

    expect(find.text('Could not load activity.'), findsOneWidget);

    failActivityRequest = false;

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Staff account created'), findsOneWidget);
    expect(find.text('Could not load activity.'), findsNothing);
  });

  testWidgets('uses fallback icon for unknown activity type', (
    tester,
  ) async {
    mockActivities = [
      {
        'id': 4,
        'event_type': 'unknown',
        'summary': 'Other activity',
        'created_at': '2026-12-23T09:00:00Z',
      },
    ];

    await openPage(tester);

    expect(find.text('Other activity'), findsOneWidget);
    expect(find.byIcon(Icons.history), findsOneWidget);
  });
}
