import 'package:flutter_test/flutter_test.dart';
import 'package:mawar_cake_house/features/menu/data/menu_repository.dart';
import 'package:mawar_cake_house/features/menu/domain/category_repository.dart';

/// Only updateCategory is reached from these tests. Any other store call
/// returns an empty success.
class _StubStore implements MenuStore {
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

void main() {
  late CategoryRepository repo;

  setUp(() => repo = CategoryRepository(menu: MenuRepository(_StubStore())));

  // Categories are shared (static); remove anything a test added.
  tearDown(() async {
    for (final c in repo.managed.toList()) {
      if (!kMenuCategories.contains(c)) await repo.removeCategory(c);
    }
  });

  test('categories end with Unassigned; managed does not include it', () {
    expect(repo.categories.last, kUnassignedCategory);
    expect(repo.managed, isNot(contains(kUnassignedCategory)));
  });

  group('addCategory', () {
    test('adds the trimmed name at the end', () async {
      await repo.addCategory('  Pastry ');
      expect(repo.managed.last, 'Pastry');
    });

    test('rejects a blank name', () {
      expect(
        () => repo.addCategory('  '),
        throwsA(
          isA<CategoryException>().having(
            (e) => e.message,
            'message',
            'Enter a category name.',
          ),
        ),
      );
    });

    test('rejects a name longer than 50 characters', () {
      expect(
        () => repo.addCategory('A' * 51),
        throwsA(
          isA<CategoryException>().having(
            (e) => e.message,
            'message',
            'Use up to 50 characters.',
          ),
        ),
      );
    });

    test('rejects digits and symbols', () {
      expect(
        () => repo.addCategory('Cake2'),
        throwsA(
          isA<CategoryException>().having(
            (e) => e.message,
            'message',
            'Use letters and spaces only.',
          ),
        ),
      );
    });

    test('rejects reserved names, ignoring case', () {
      for (final name in ['all', 'UNASSIGNED']) {
        expect(
          () => repo.addCategory(name),
          throwsA(
            isA<CategoryException>().having(
              (e) => e.message,
              'message',
              '"$name" is reserved.',
            ),
          ),
        );
      }
    });

    test('rejects a duplicate, ignoring case', () {
      expect(
        () => repo.addCategory('cake'),
        throwsA(
          isA<CategoryException>().having(
            (e) => e.message,
            'message',
            '"cake" is already in the list.',
          ),
        ),
      );
    });
  });

  test('removeCategory rejects a name that is not in the list', () {
    expect(
      () => repo.removeCategory('Nope'),
      throwsA(
        isA<CategoryException>().having(
          (e) => e.message,
          'message',
          '"Nope" is not in the list.',
        ),
      ),
    );
  });

  test('removeCategory removes the category from the list', () async {
    await repo.addCategory('Pastry');
    await repo.removeCategory('Pastry');
    expect(repo.managed, isNot(contains('Pastry')));
  });

  test('moveCategory reorders the chips', () {
    repo.moveCategory(0, 1);
    expect(repo.managed, ['Cake', 'Limited', 'Cookie', 'Special']);
    repo.moveCategory(1, 0);
    expect(repo.managed, kMenuCategories);
  });
}
