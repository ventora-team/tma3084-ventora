import 'package:flutter_test/flutter_test.dart';
import 'package:mawar_cake_house/features/menu/data/menu_repository.dart';

/// In-memory MenuStore. Records each call so tests can check what was written.
class FakeMenuStore implements MenuStore {
  FakeMenuStore([List<MenuItem>? items]) : items = items ?? [];

  List<MenuItem> items;
  final calls = <String>[];
  Map<String, dynamic>? lastProductData;
  int _nextId = 1;

  @override
  Future<List<MenuItem>> fetchAll() async => List.of(items);

  @override
  Future<String> insertProduct(Map<String, dynamic> data) async {
    calls.add('insertProduct');
    lastProductData = data;
    return '${_nextId++}';
  }

  @override
  Future<void> updateProduct(String id, Map<String, dynamic> data) async {
    calls.add('updateProduct:$id');
    lastProductData = data;
  }

  @override
  Future<void> updateCategory(String from, String to) async {
    calls.add('updateCategory:$from>$to');
  }

  int _nextSizeId = 100;

  @override
  Future<int> insertSize(String productId, ProductSize size) async {
    calls.add('insertSize:$productId:${size.priceSen}');
    return _nextSizeId++;
  }

  @override
  Future<void> updateSize(ProductSize size) async {
    calls.add('updateSize:${size.id}:${size.priceSen}');
  }

  @override
  Future<void> deleteSize(int sizeId) async {
    calls.add('deleteSize:$sizeId');
  }
}

void main() {
  setUp(MenuRepository.resetCacheForTests);

  group('parsePriceSen', () {
    test('converts ringgit to sen', () {
      expect(parsePriceSen('10'), 1000);
      expect(parsePriceSen('4.5'), 450);
      expect(parsePriceSen('45.50'), 4550);
    });

    test('trims spaces', () {
      expect(parsePriceSen('  12.30 '), 1230);
    });

    test('returns null for empty, negative or non-numeric input', () {
      expect(parsePriceSen(''), isNull);
      expect(parsePriceSen('-1'), isNull);
      expect(parsePriceSen('abc'), isNull);
    });

    test('zero is a valid price', () {
      expect(parsePriceSen('0'), 0);
    });
  });

  group('formatPriceSen', () {
    test('shows two decimal places', () {
      expect(formatPriceSen(1000), '10.00');
      expect(formatPriceSen(450), '4.50');
      expect(formatPriceSen(0), '0.00');
    });
  });

  group('MenuItem.price', () {
    test('is priceSen in ringgit', () {
      final item = MenuItem(
        id: '1',
        name: 'Cake',
        category: 'Cake',
        priceSen: 4550,
      );
      expect(item.price, 45.5);
    });

    test('is null when no price is set', () {
      final item = MenuItem(id: '1', name: 'Cake', category: 'Cake');
      expect(item.price, isNull);
    });
  });

  group('MenuRepository.save', () {
    test(
      'new item with a price inserts the product and a Standard size',
      () async {
        final store = FakeMenuStore();
        await MenuRepository(store).save(
          MenuItem(id: '', name: 'Cake', category: 'Cake', priceSen: 1000),
        );
        expect(store.calls, ['insertProduct', 'insertSize:1:1000']);
      },
    );

    test('new item without a price inserts only the product', () async {
      final store = FakeMenuStore();
      await MenuRepository(store)
          .save(MenuItem(id: '', name: 'Cake', category: 'Cake'));
      expect(store.calls, ['insertProduct']);
    });

    test(
      'existing item with a size updates the product and the size price',
      () async {
        final store = FakeMenuStore();
        await MenuRepository(store).save(
          MenuItem(
            id: '5',
            name: 'Cake',
            category: 'Cake',
            priceSen: 1200,
            sizeId: 9,
          ),
        );
        expect(store.calls, ['updateProduct:5', 'updateSize:9:1200']);
      },
    );

    test('clearing the price deletes the Standard size', () async {
      final store = FakeMenuStore([
        MenuItem(
          id: '5',
          name: 'Cake',
          category: 'Cake',
          priceSen: 1000,
          sizeId: 9,
        ),
      ]);
      final repo = MenuRepository(store);
      await repo.fetchItems();
      store.calls.clear();

      await repo.save(MenuItem(id: '5', name: 'Cake', category: 'Cake'));
      expect(store.calls, ['updateProduct:5', 'deleteSize:9']);
    });

    test('a size removed from the cached item is still deleted', () async {
      final store = FakeMenuStore([
        MenuItem(
          id: '5',
          name: 'Cake',
          category: 'Cake',
          sizes: [
            ProductSize(id: 9, label: 'Small', priceSen: 600),
            ProductSize(id: 10, label: 'Large', priceSen: 1000),
          ],
        ),
      ]);
      final repo = MenuRepository(store);
      final cached = (await repo.fetchItems()).first;
      store.calls.clear();

      // The form edits the same object the cache holds.
      cached.sizes.removeLast();
      await repo.save(cached);

      expect(store.calls, [
        'updateProduct:5',
        'updateSize:9:600',
        'deleteSize:10',
      ]);
    });

    test(
      'a new size on an existing item is inserted with its points',
      () async {
        final store = FakeMenuStore([
          MenuItem(
            id: '5',
            name: 'Cake',
            category: 'Cake',
            sizes: [ProductSize(id: 9, label: 'Small', priceSen: 600)],
          ),
        ]);
        final repo = MenuRepository(store);
        final cached = (await repo.fetchItems()).first;
        store.calls.clear();

        cached.sizes.add(
          ProductSize(label: 'Large', priceSen: 1000, pointsPerPack: 2),
        );
        await repo.save(cached);

        expect(store.calls, [
          'updateProduct:5',
          'updateSize:9:600',
          'insertSize:5:1000',
        ]);
        expect(cached.sizes.last.id, 100);
      },
    );

    test('setting a price on an item with no size inserts one', () async {
      final store = FakeMenuStore();
      await MenuRepository(
        store,
      ).save(MenuItem(id: '5', name: 'Cake', category: 'Cake', priceSen: 800));
      expect(store.calls, ['updateProduct:5', 'insertSize:5:800']);
    });

    test('item with no price and no size only updates the product', () async {
      final store = FakeMenuStore();
      await MenuRepository(store)
          .save(MenuItem(id: '5', name: 'Cake', category: 'Cake'));
      expect(store.calls, ['updateProduct:5']);
    });
  });

  group('MenuRepository.productData', () {
    test('writes the product columns, with remove_by as a date', () {
      final data = MenuRepository.productData(
        MenuItem(
          id: '',
          name: 'Cake',
          category: 'Cake',
          unit: 'kg',
          removeBy: DateTime(2027, 1, 5, 14, 30),
        ),
      );
      expect(data, {
        'name': 'Cake',
        'description': '',
        'category': 'Cake',
        'available': true,
        'unit': 'kg',
        'display_unit': 'g',
        'remove_by': '2027-01-05',
        'points_value': 0,
        'photo_url': null,
      });
    });

    test('writes remove_by as null when there is no date', () {
      final data = MenuRepository.productData(
        MenuItem(id: '', name: 'Cake', category: 'Cake'),
      );
      expect(data['remove_by'], isNull);
    });
  });

  group('MenuRepository cache and actions', () {
    test('setAvailable updates only the availability column', () async {
      final store = FakeMenuStore();
      final item = MenuItem(id: '5', name: 'Cake', category: 'Cake');
      await MenuRepository(store).setAvailable(item, false);
      expect(store.calls, ['updateProduct:5']);
      expect(store.lastProductData, {'available': false});
    });

    test('fetchItems keeps stock already entered for an item', () async {
      final store = FakeMenuStore([
        MenuItem(id: '7', name: 'Cake', category: 'Cake'),
      ]);
      final repo = MenuRepository(store);
      final first = await repo.fetchItems();
      first.first.stock = 4;

      // Fresh objects from the store, as a real reload would give.
      store.items = [MenuItem(id: '7', name: 'Cake', category: 'Cake')];
      final second = await repo.fetchItems();
      expect(second.first.stock, 4);
    });

    test('countInCategory and isUnitInUse use the last fetch', () async {
      final store = FakeMenuStore([
        MenuItem(id: '1', name: 'A', category: 'Cake', unit: 'kg'),
        MenuItem(id: '2', name: 'B', category: 'Cake', unit: 'pcs'),
        MenuItem(id: '3', name: 'C', category: 'Cookie', unit: 'pcs'),
      ]);
      final repo = MenuRepository(store);
      await repo.fetchItems();
      expect(repo.countInCategory('Cake'), 2);
      expect(repo.countInCategory('Limited'), 0);
      expect(repo.isUnitInUse('kg'), isTrue);
      expect(repo.isUnitInUse('box'), isFalse);
    });

    test(
      'moveItemsToCategory updates the store and the cached items',
      () async {
        final store = FakeMenuStore([
          MenuItem(id: '1', name: 'A', category: 'Cake'),
          MenuItem(id: '2', name: 'B', category: 'Cookie'),
        ]);
        final repo = MenuRepository(store);
        await repo.fetchItems();
        await repo.moveItemsToCategory('Cake', kUnassignedCategory);

        expect(store.calls, ['updateCategory:Cake>Unassigned']);
        expect(repo.countInCategory('Cake'), 0);
        expect(repo.countInCategory(kUnassignedCategory), 1);
      },
    );
  });
}
