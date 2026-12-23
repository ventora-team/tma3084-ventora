import 'package:flutter_test/flutter_test.dart';
import 'package:mawar_cake_house/features/inventory/domain/unit_repository.dart';

void main() {
  late UnitRepository repo;

  setUp(() => repo = UnitRepository(isInUse: (_) => false));

  // Units are shared (static), so put back the starting list after each test.
  tearDown(() async {
    for (final u in repo.units.toList()) {
      if (u != 'kg' && u != 'pcs') await repo.removeUnit(u);
    }
    for (final u in ['kg', 'pcs']) {
      if (!repo.units.contains(u)) await repo.addUnit(u);
    }
  });

  test('defaultUnitFor follows the category, else pcs', () {
    expect(defaultUnitFor('Cookie'), 'kg');
    expect(defaultUnitFor('Cake'), 'pcs');
    expect(defaultUnitFor('Unknown'), 'pcs');
  });

  test('fetchUnits returns the current units', () async {
    expect(await repo.fetchUnits(), containsAll(['kg', 'pcs']));
  });

  group('addUnit', () {
    test('trims and lowercases the code', () async {
      await repo.addUnit('  BOX ');
      expect(repo.units, contains('box'));
    });

    test('rejects an empty unit', () {
      expect(
        () => repo.addUnit('   '),
        throwsA(
          isA<UnitException>().having(
            (e) => e.message,
            'message',
            'Enter a unit, e.g. box.',
          ),
        ),
      );
    });

    test('rejects digits and more than 10 letters', () {
      for (final bad in ['box2', 'abcdefghijk']) {
        expect(
          () => repo.addUnit(bad),
          throwsA(
            isA<UnitException>().having(
              (e) => e.message,
              'message',
              'Use letters only, up to 10 characters.',
            ),
          ),
        );
      }
    });

    test('rejects a unit already in the list', () {
      expect(
        () => repo.addUnit('KG'),
        throwsA(
          isA<UnitException>().having(
            (e) => e.message,
            'message',
            '"kg" is already in the list.',
          ),
        ),
      );
    });
  });

  group('removeUnit', () {
    test('is blocked while a product uses the unit', () {
      final inUse = UnitRepository(isInUse: (u) => u == 'kg');
      expect(
        () => inUse.removeUnit('kg'),
        throwsA(
          isA<UnitException>().having(
            (e) => e.message,
            'message',
            '"kg" is used by a product. Change those products first.',
          ),
        ),
      );
    });

    test('removes an unused unit', () async {
      await repo.addUnit('box');
      await repo.removeUnit('box');
      expect(repo.units, isNot(contains('box')));
    });

    test('keeps at least one unit', () async {
      await repo.removeUnit('pcs');
      expect(
        () => repo.removeUnit('kg'),
        throwsA(
          isA<UnitException>().having(
            (e) => e.message,
            'message',
            'Keep at least one unit.',
          ),
        ),
      );
    });
  });
}
