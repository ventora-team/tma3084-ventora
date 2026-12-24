import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mawar_cake_house/features/notifications/data/supabase_alert_store.dart';
import 'package:mawar_cake_house/features/notifications/domain/alert.dart';
import 'package:mawar_cake_house/features/notifications/presentation/alerts_page.dart';

class _FakeAlertStore implements AlertStore {
  _FakeAlertStore(this.result);
  final Future<List<StaffAlert>> Function() result;

  @override
  Future<List<StaffAlert>> fetch() => result();
}

void main() {
  group('StaffAlert.fromRow', () {
    test('maps each known kind', () {
      final cases = {
        'low_stock': AlertKind.lowStock,
        'expiring_batch': AlertKind.expiringBatch,
        'ready_not_collected': AlertKind.readyNotCollected,
        'enquiry_reassigned': AlertKind.enquiryReassigned,
        'points_reservation_pending': AlertKind.pointsReservationPending,
      };
      cases.forEach((raw, kind) {
        final a = StaffAlert.fromRow({
          'kind': raw,
          'title': 'T',
          'detail': 'D',
        });
        expect(a.kind, kind);
        expect(a.title, 'T');
        expect(a.detail, 'D');
      });
    });

    test('rejects an unknown kind', () {
      expect(
        () => StaffAlert.fromRow({
          'kind': 'expired_batch',
          'title': 'T',
          'detail': 'D',
        }),
        throwsFormatException,
      );
    });
  });

  testWidgets('shows an empty message when there are no notifications', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: AlertsPage(store: _FakeAlertStore(() async => []))),
    );
    await tester.pumpAndSettle();
    expect(find.text('No notifications right now.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox()); // dispose the poll timer
  });

  testWidgets('lists notifications with title and detail', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AlertsPage(
          store: _FakeAlertStore(
            () async => [
              const StaffAlert(
                kind: AlertKind.lowStock,
                title: 'Brownies is low on stock',
                detail: 'Only 2 left in active batches.',
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Brownies is low on stock'), findsOneWidget);
    expect(find.text('Only 2 left in active batches.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('shows an error and a retry button when loading fails', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AlertsPage(
          store: _FakeAlertStore(() async => throw StateError('x')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Could not load notifications.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('reloads on the poll interval', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: AlertsPage(
          pollInterval: const Duration(minutes: 5),
          store: _FakeAlertStore(() async {
            calls++;
            return [];
          }),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(calls, 1);
    await tester.pump(const Duration(minutes: 5));
    await tester.pumpAndSettle();
    expect(calls, 2);
    await tester.pumpWidget(const SizedBox());
  });
}
