import 'package:flutter_test/flutter_test.dart';
import 'package:mawar_cake_house/features/inventory/data/batch_store.dart';
import 'package:mawar_cake_house/features/inventory/domain/inventory_repository.dart';
import 'package:mawar_cake_house/features/menu/data/menu_repository.dart';

/// Only the menu fetch is used here, and these tests do not call it.
class _StubStore implements MenuStore {
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

void main() {
  final repo = InventoryRepository(
    MenuRepository(_StubStore()),
    MemoryBatchStore(),
  );
  final today = InventoryRepository.today();
  DateTime days(int n) => today.add(Duration(days: n));

  setUpAll(() => repo.load());

  test(
    'stateOf: a past replace-by date is expired, zero stock is sold out',
    () {
      final expired = InventoryBatch(
        id: 'x1',
        productId: 'T',
        quantity: 1,
        receivedOn: days(-5),
        replaceBy: days(-1),
      );
      final soldOut = InventoryBatch(
        id: 'x2',
        productId: 'T',
        quantity: 0,
        receivedOn: days(-1),
        replaceBy: days(5),
      );
      final active = InventoryBatch(
        id: 'x3',
        productId: 'T',
        quantity: 2,
        receivedOn: days(0),
        replaceBy: days(5),
      );
      expect(repo.stateOf(expired), BatchState.expired);
      expect(repo.stateOf(soldOut), BatchState.soldOut);
      expect(repo.stateOf(active), BatchState.active);
    },
  );

  test('stockFor adds the active batches of seeded product M1', () {
    // Seed: B1 (3) and B2 (23), both still in date.
    expect(repo.stockFor('M1'), 26);
  });

  test('activeBatches and inactiveBatches split by state', () {
    // M2 seed: B3 is past its replace-by date, B4 is active.
    expect(repo.activeBatches('M2').map((b) => b.id), ['B4']);
    expect(repo.inactiveBatches('M2').map((b) => b.id), ['B3']);
  });

  test('isExpiringSoon is true when a batch is due within 3 days', () {
    // B1 for M1 is due in 2 days; B4 for M2 is due in 20 days.
    expect(repo.isExpiringSoon('M1'), isTrue);
    expect(repo.isExpiringSoon('M2'), isFalse);
  });

  group('addBatch', () {
    test('rejects a quantity of zero or less', () {
      expect(
        () => repo.addBatch(
          productId: 'T9',
          quantity: 0,
          receivedOn: days(0),
          replaceBy: days(5),
        ),
        throwsA(
          isA<InventoryException>().having(
            (e) => e.message,
            'message',
            'Quantity must be more than 0.',
          ),
        ),
      );
    });

    test('rejects a replace-by date before the received date', () {
      expect(
        () => repo.addBatch(
          productId: 'T9',
          quantity: 2,
          receivedOn: days(3),
          replaceBy: days(1),
        ),
        throwsA(
          isA<InventoryException>().having(
            (e) => e.message,
            'message',
            'Replace-by must be on or after the received date.',
          ),
        ),
      );
    });

    test('adds stock that counts as low when 3 or less', () async {
      await repo.addBatch(
        productId: 'T9',
        quantity: 2,
        receivedOn: days(0),
        replaceBy: days(5),
      );
      expect(repo.stockFor('T9'), 2);
      expect(repo.isLowStock('T9'), isTrue);
    });

    test('removeBatch hides a batch from stock', () async {
      final batch = repo.activeBatches('T9').first;
      await repo.removeBatch(batch.id);
      expect(repo.stockFor('T9'), 0);
      expect(repo.activeBatches('T9'), isEmpty);
    });
  });
}
