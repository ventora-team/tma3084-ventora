import 'package:flutter_test/flutter_test.dart';
import 'package:mawar_cake_house/app/session.dart';
import 'package:mawar_cake_house/features/admin/presentation/admin_page.dart';

void main() {
  group('canOpenAdminSection (FR-12: Activity Log is Owner only)', () {
    test('owner can open the Activity Log', () {
      expect(canOpenAdminSection('Activity Log', Role.owner), isTrue);
    });

    test('admin cannot open the Activity Log', () {
      expect(canOpenAdminSection('Activity Log', Role.admin), isFalse);
    });

    test('staff cannot open the Activity Log', () {
      expect(canOpenAdminSection('Activity Log', Role.staff), isFalse);
    });

    test('admin and staff can still open the other sections', () {
      for (final s in adminSections) {
        if (s.$1 == 'Activity Log') continue;
        expect(canOpenAdminSection(s.$1, Role.admin), isTrue, reason: s.$1);
        expect(canOpenAdminSection(s.$1, Role.staff), isTrue, reason: s.$1);
      }
    });
  });
}
