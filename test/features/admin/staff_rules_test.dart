import 'package:flutter_test/flutter_test.dart';
import 'package:mawar_cake_house/features/admin/domain/staff_rules.dart';

void main() {
  group('usernameProblem', () {
    test('accepts lowercase letters, digits and underscore', () {
      expect(usernameProblem('staff_01'), isNull);
    });

    test('rejects uppercase, spaces and names under 3 characters', () {
      expect(usernameProblem('Staff'), isNotNull);
      expect(usernameProblem('has space'), isNotNull);
      expect(usernameProblem('ab'), isNotNull);
    });

    test('allows 30 characters and rejects 31', () {
      expect(usernameProblem('a'.padRight(30, 'a')), isNull);
      expect(usernameProblem('a'.padRight(31, 'a')), isNotNull);
    });
  });

  group('passwordProblem', () {
    test('rejects passwords under 8 characters', () {
      expect(passwordProblem('1234'), isNotNull);
      expect(passwordProblem('1234567'), isNotNull);
    });

    test('accepts 8 characters or more', () {
      expect(passwordProblem('12345678'), isNull);
    });
  });

  group('usernameTaken', () {
    test('finds a username already in the list', () {
      expect(usernameTaken('habib', ['nasriq', 'habib']), isTrue);
    });

    test('allows a new username', () {
      expect(usernameTaken('faqrullah', ['nasriq', 'habib']), isFalse);
    });
  });

  group('visibleStaff', () {
    test('leaves out the owner account', () {
      final rows = <Map<String, dynamic>>[
        {'username': 'owner', 'role': 'owner', 'active': true},
        {'username': 'nasriq', 'role': 'staff', 'active': true},
      ];
      expect(visibleStaff(rows).map((r) => r['username']).toList(), ['nasriq']);
    });
  });

  group('countActive', () {
    test('counts only active rows', () {
      final rows = <Map<String, dynamic>>[
        {'active': true},
        {'active': false},
        {'active': true},
      ];
      expect(countActive(rows), 2);
    });
  });

  group('initialsOf', () {
    test('takes the first two letters in capitals', () {
      expect(initialsOf('nasriq'), 'NA');
    });

    test('handles a one-letter name', () {
      expect(initialsOf('a'), 'A');
    });
  });

  group('displayName', () {
    test('marks inactive accounts', () {
      expect(displayName('habib', true), 'habib');
      expect(displayName('habib', false), 'habib (inactive)');
    });
  });

  group('dropdownRole', () {
    test('keeps assignable roles and falls back to staff', () {
      expect(dropdownRole('admin'), 'admin');
      expect(dropdownRole('owner'), 'staff');
    });
  });
}
