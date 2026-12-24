import '../data/menu_repository.dart';

class CategoryException implements Exception {
  CategoryException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Stores menu categories (FR-06). See data/category_store.dart.
abstract class CategoryStore {
  /// Category names in chip order.
  Future<List<String>> fetchNames();

  /// Adds a category at the end of the list.
  Future<void> add(String name, int sortOrder);

  /// Removes the category and moves its products to Unassigned.
  Future<void> remove(String name);

  /// Saves the chip order, first name first.
  Future<void> saveOrder(List<String> names);
}

/// Menu categories for the filter chips and the item form.
/// Unassigned is always last and can't be renamed, removed or reordered.
/// Items move there when their category is removed.
/// Call [load] before reading; changes are saved through the store first.
class CategoryRepository {
  CategoryRepository({required this.menu, required CategoryStore store})
    : _store = store;

  final MenuRepository menu;
  final CategoryStore _store;

  final List<String> _categories = [];

  static const _reserved = {'all', 'unassigned'};
  static const _maxLength = 50;
  static final _namePattern = RegExp(r'^[A-Za-z][A-Za-z ]*$');

  /// Loads the category names from the store.
  Future<void> load() async {
    final names = await _store.fetchNames();
    _categories
      ..clear()
      ..addAll(names);
  }

  /// Categories the owner can add, remove and reorder, in chip order.
  List<String> get managed => List.unmodifiable(_categories);

  /// Every category a menu item can use, including Unassigned.
  List<String> get categories =>
      List.unmodifiable([..._categories, kUnassignedCategory]);

  /// Number of menu items that would move to Unassigned if this is removed.
  int itemCount(String name) => menu.countInCategory(name);

  Future<void> addCategory(String raw) async {
    final name = raw.trim();
    if (name.isEmpty) {
      throw CategoryException('Enter a category name.');
    }
    if (name.length > _maxLength) {
      throw CategoryException('Use up to $_maxLength characters.');
    }
    if (!_namePattern.hasMatch(name)) {
      throw CategoryException('Use letters and spaces only.');
    }
    final lower = name.toLowerCase();
    if (_reserved.contains(lower)) {
      throw CategoryException('"$name" is reserved.');
    }
    if (_categories.any((c) => c.toLowerCase() == lower)) {
      throw CategoryException('"$name" is already in the list.');
    }
    await _store.add(name, _categories.length);
    _categories.add(name);
  }

  /// Removes the category and moves its items to Unassigned.
  /// Call this only after the user has confirmed, because it changes items.
  Future<void> removeCategory(String name) async {
    if (!_categories.contains(name)) {
      throw CategoryException('"$name" is not in the list.');
    }
    await _store.remove(name);
    // Keeps the items already loaded on this screen in step with the database.
    await menu.moveItemsToCategory(name, kUnassignedCategory);
    _categories.remove(name);
  }

  /// Called by ReorderableListView's onReorderItem, which has already
  /// adjusted newIndex for the removed item, so no adjustment is needed here.
  /// Call [saveOrder] afterwards to keep the new order.
  void moveCategory(int oldIndex, int newIndex) {
    final item = _categories.removeAt(oldIndex);
    _categories.insert(newIndex, item);
  }

  /// Saves the current chip order.
  Future<void> saveOrder() => _store.saveOrder(List.of(_categories));
}
