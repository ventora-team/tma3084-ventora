import '../data/menu_repository.dart';

class CategoryException implements Exception {
  CategoryException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Menu categories for the filter chips and the item form.
/// Unassigned is always last and can't be renamed, removed or reordered.
/// Items move there when their category is removed.
/// In-memory for now, like UnitRepository.
class CategoryRepository {
  CategoryRepository({required this.menu});

  final MenuRepository menu;

  // Static so every screen shares one list.
  static final List<String> _categories = List.of(kMenuCategories);

  static const _reserved = {'all', 'unassigned'};
  static const _maxLength = 50;
  static final _namePattern = RegExp(r'^[A-Za-z][A-Za-z ]*$');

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
    _categories.add(name);
  }

  /// Removes the category and moves its items to Unassigned.
  /// Call this only after the user has confirmed, because it changes items.
  Future<void> removeCategory(String name) async {
    if (!_categories.contains(name)) {
      throw CategoryException('"$name" is not in the list.');
    }
    await menu.moveItemsToCategory(name, kUnassignedCategory);
    _categories.remove(name);
  }

  /// Called by ReorderableListView's onReorderItem, which has already
  /// adjusted newIndex for the removed item, so no adjustment is needed here.
  void moveCategory(int oldIndex, int newIndex) {
    final item = _categories.removeAt(oldIndex);
    _categories.insert(newIndex, item);
  }
}
