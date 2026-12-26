import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mawar_cake_house/features/enquiries/domain/enquiry.dart';
import 'package:mawar_cake_house/features/enquiries/domain/whatsapp_link.dart';
import 'package:mawar_cake_house/features/enquiries/presentation/enquiries_page.dart';

void main() {
  final fixedNow = DateTime(2026, 12, 23, 12, 0);

  group('Enquiry reference format (FR-17)', () {
    test('formats and validates ENQ-YYYY-MM-XXXX', () {
      final ref = formatEnquiryReference(fixedNow, 7);
      expect(ref, 'ENQ-2026-12-0007');
      expect(isValidEnquiryReference(ref), isTrue);
      expect(isValidEnquiryReference('MCH-2026-12-0007'), isFalse);
      expect(isValidEnquiryReference('ENQ-2026-12-7'), isFalse);
    });
  });

  group('EnquiryBox rules (FR-17)', () {
    test('staff cannot reopen a resolved enquiry; owner/admin can', () async {
      final store = MemoryEnquiryStore(
        currentUserId: 'staff-1',
        now: () => fixedNow,
      );
      final box = EnquiryBox(store);
      final created = await box.createEnquiry(message: 'Custom cake quote?');
      await box.resolve(created.id);
      expect(box.enquiries.single.isResolved, isTrue);

      await expectLater(
        box.reopen(created.id, isManager: false, actorId: 'staff-1'),
        throwsStateError,
      );
      expect(box.enquiries.single.isResolved, isTrue);

      await box.reopen(created.id, isManager: true, actorId: 'owner-1');
      expect(box.enquiries.single.isOpen, isTrue);
      expect(box.enquiries.single.reopenedBy, 'owner-1');
    });

    test('deactivated staff open enquiries reassign to unassigned', () async {
      final store = MemoryEnquiryStore(
        staff: const [
          StaffAssignee(id: 'staff-1', name: 'Ali'),
          StaffAssignee(id: 'staff-2', name: 'Siti'),
        ],
        now: () => fixedNow,
      );
      final open = await store.createEnquiry(
        message: 'Open enquiry',
        assignedTo: 'staff-1',
      );
      final resolved = await store.createEnquiry(
        message: 'Done enquiry',
        assignedTo: 'staff-1',
      );
      await store.resolveEnquiry(resolved.id);

      store.deactivateStaff('staff-1');

      final enquiries = await store.fetchEnquiries();
      final openAfter = enquiries.firstWhere((e) => e.id == open.id);
      final resolvedAfter = enquiries.firstWhere((e) => e.id == resolved.id);
      expect(openAfter.assignedTo, isNull);
      expect(resolvedAfter.assignedTo, 'staff-1');
    });

    test(
      'only owner soft-deletes history to 30-day Trash and restores',
      () async {
        final store = MemoryEnquiryStore(
          currentUserId: 'staff-1',
          now: () => fixedNow,
        );
        final box = EnquiryBox(store);
        await box.addCommLog(
          channel: CommChannel.ai,
          summary: 'Drafted reply about chocolate cake',
          customerPhone: '012-3456789',
        );
        final entryId = box.commLog.single.id;

        await expectLater(
          box.softDeleteCommLog(
            entryId,
            isStrictOwner: false,
            ownerId: 'admin-1',
          ),
          throwsStateError,
        );
        expect(box.commLog.single.isDeleted, isFalse);

        await box.softDeleteCommLog(
          entryId,
          isStrictOwner: true,
          ownerId: 'owner-1',
        );
        expect(box.commLog.single.isDeleted, isTrue);
        expect(box.commLog.single.daysLeftInTrash(fixedNow), commLogTrashDays);

        await box.restoreCommLog(entryId, isStrictOwner: true);
        expect(box.commLog.single.isDeleted, isFalse);
      },
    );
  });

  group('EnquiriesPage widget (FR-17)', () {
    testWidgets('hides Reopen and Trash delete for staff', (tester) async {
      final store = MemoryEnquiryStore(
        currentUserId: 'staff-1',
        staff: const [StaffAssignee(id: 'staff-1', name: 'Ali')],
        now: () => fixedNow,
      );
      final box = EnquiryBox(store);
      final e = await box.createEnquiry(
        message: 'Is pandan layer available?',
        orderId: 42,
      );
      await box.resolve(e.id);
      await box.addCommLog(
        channel: CommChannel.template,
        summary: 'Sent availability reply',
        customerPhone: '013-9876543',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EnquiriesPage(
              enquiries: box,
              isManager: false,
              isStrictOwner: false,
              currentUserId: 'staff-1',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('ENQ-2026-12-0001'), findsOneWidget);
      expect(find.textContaining('12 months'), findsOneWidget);
      expect(find.text('Reopen'), findsNothing);
      expect(find.text('Assign'), findsNothing);

      await tester.tap(find.text('History'));
      await tester.pumpAndSettle();
      expect(find.text('Sent availability reply'), findsOneWidget);
      expect(find.text('Trash (30d)'), findsNothing);
      expect(find.byTooltip('Move to Trash'), findsNothing);
    });

    testWidgets('owner sees Reopen, Trash (30d), and can soft-delete', (
      tester,
    ) async {
      final store = MemoryEnquiryStore(
        currentUserId: 'staff-1',
        staff: const [StaffAssignee(id: 'staff-1', name: 'Ali')],
        now: () => fixedNow,
      );
      final box = EnquiryBox(store);
      final e = await box.createEnquiry(message: 'Bulk order enquiry');
      await box.resolve(e.id);
      await box.addCommLog(
        channel: CommChannel.ai,
        summary: 'Sent bulk quote note',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EnquiriesPage(
              enquiries: box,
              isManager: true,
              isStrictOwner: true,
              currentUserId: 'owner-1',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Reopen'), findsOneWidget);
      await tester.tap(find.text('Reopen'));
      await tester.pumpAndSettle();
      expect(box.enquiries.single.isOpen, isTrue);

      await tester.tap(find.text('History'));
      await tester.pumpAndSettle();
      expect(find.text('Trash (30d)'), findsOneWidget);
      await tester.tap(find.byTooltip('Move to Trash'));
      await tester.pumpAndSettle();
      expect(box.commLog.single.isDeleted, isTrue);
    });

    test('whatsapp link formats Malaysian numbers cleanly', () {
      expect(whatsappPhoneDigits('012-345 6789'), '60123456789');
      expect(whatsappPhoneDigits('+60 11-2233 4455'), '601122334455');
      expect(whatsappPhoneDigits(null), isNull);

      final uri = buildWhatsAppUri(phone: '012-345 6789', text: 'Hi test');
      expect(uri.toString(), 'https://wa.me/60123456789?text=Hi+test');
    });

    testWidgets('Open in WhatsApp launches wa.me and logs WhatsApp history', (
      tester,
    ) async {
      final store = MemoryEnquiryStore(
        currentUserId: 'staff-1',
        now: () => fixedNow,
      );
      final box = EnquiryBox(store);
      await box.createEnquiry(
        message: 'Any pandan cake?',
        customerName: 'Amina',
        customerPhone: '012-3456789',
      );
      Uri? launched;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EnquiriesPage(
              enquiries: box,
              isManager: false,
              isStrictOwner: false,
              currentUserId: 'staff-1',
              onOpenUrl: (uri) async {
                launched = uri;
                return true;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open in WhatsApp'));
      await tester.pumpAndSettle();

      expect(launched?.host, 'wa.me');
      expect(launched?.path, '/60123456789');
      expect(box.commLog.single.channel, CommChannel.whatsapp);
      expect(box.commLog.single.customerPhone, '012-3456789');
    });

    test(
      'clearLocal resets enquiries, commLog, staff, and loaded state',
      () async {
        final box = EnquiryBox(
          MemoryEnquiryStore(
            staff: const [StaffAssignee(id: 'staff-1', name: 'Ali')],
            now: () => fixedNow,
          ),
        );
        await box.load();
        await box.createEnquiry(message: 'Test');
        await box.addCommLog(channel: CommChannel.ai, summary: 'Reply');

        box.clearLocal();

        expect(box.enquiries, isEmpty);
        expect(box.commLog, isEmpty);
        expect(box.staff, isEmpty);
        expect(box.loaded, isFalse);
        expect(box.loading, isFalse);
        expect(box.loadError, isNull);
      },
    );
  });
}
