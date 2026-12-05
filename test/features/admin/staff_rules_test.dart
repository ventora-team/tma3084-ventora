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
}
