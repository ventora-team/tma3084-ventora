import 'package:flutter_test/flutter_test.dart';
import 'package:mawar_cake_house/features/inventory/data/batch_store.dart';
import 'package:mawar_cake_house/features/inventory/domain/inventory_repository.dart';
import 'package:mawar_cake_house/features/menu/data/menu_repository.dart';

/// Only the menu fetch is used here, and these tests do not call it.
class _StubStore implements MenuStore {
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

// MemoryBatchStore seed (FR-07): M1 has B1 (3, active) and B2 (23, active),
// so stock is 26. M2 has B3 (2, past replace-by) and B4 (12, active).
void main() {
  late InventoryRepository repo;

  setUp(() async {
    repo = InventoryRepository(
      MenuRepository(_StubStore()),
      MemoryBatchStore(),
    );
    await repo.load();
  });

  test('a batch marked unusable stops counting towards stock', () async {
    expect(repo.stockFor('M1'), 26);
    await repo.markEarly('B2', 'unusable');
    expect(repo.stockFor('M1'), 3);
    final b2 = repo.inactiveBatches('M1').single;
    expect(repo.stateOf(b2), BatchState.markedEarly);
    expect(b2.earlyStatus, 'unusable');
  });

  test('a marked batch can be restored before its date', () async {
    await repo.markEarly('B2', 'expired');
    await repo.restoreBatch('B2');
    expect(repo.stockFor('M1'), 26);
    expect(repo.inactiveBatches('M1'), isEmpty);
  });

  test('a batch past its replace-by date cannot be restored', () async {
    await repo.markEarly('B3', 'expired');
    expect(() => repo.restoreBatch('B3'), throwsA(isA<InventoryException>()));
  });

  test('only expired or unusable can be used as an early mark', () async {
    expect(
      () => repo.markEarly('B2', 'sold'),
      throwsA(isA<InventoryException>()),
    );
    expect(repo.stockFor('M1'), 26);
  });

  test('restoring a batch that is not marked is refused', () async {
    expect(() => repo.restoreBatch('B2'), throwsA(isA<InventoryException>()));
  });
}
