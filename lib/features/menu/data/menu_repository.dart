const kMenuCategories = ['Limited', 'Cake', 'Cookie', 'Special'];

const kUnassignedCategory = 'Unassigned';

class MenuItem {
  MenuItem({
    required this.id,
    required this.name,
    required this.category,
    this.description = '',
    this.stock,
    this.price,
    this.removeBy,
    this.unit = 'pcs',
    this.available = true,
  });

  final String id;
  String name;
  String category;
  String description;
  int? stock;
  double? price;
  DateTime? removeBy;

  /// Unit from the units list (kg, pcs, ...).
  String unit;

  // Staff and owner can both change availability (client answer, 10 Nov).
  bool available;
}

// Sample items only. Resets when the app restarts.
// TODO(OI-xx): menu item names, categories and prices come from the client.
// TODO(OI-xx): currency format not confirmed; amounts shown without a symbol.
class MenuRepository {
  static final List<MenuItem> _items = [
    MenuItem(
      id: 'M1',
      name: 'Sample chocolate cake',
      category: 'Cake',
      description: 'Sample description',
      stock: 10,
      price: 30,
      unit: 'pcs',
    ),
    MenuItem(
      id: 'M2',
      name: 'Sample chocolate cookie',
      category: 'Cookie',
      description: 'Sample description',
      stock: 24,
      price: 4.5,
      unit: 'kg',
    ),
    MenuItem(
      id: 'M3',
      name: 'Sample limited cake',
      category: 'Limited',
      description: 'Sample description',
      stock: 0,
      price: 45.5,
      unit: 'pcs',
      available: false,
    ),
  ];

  Future<List<MenuItem>> fetchItems() async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    return List.unmodifiable(_items);
  }

  String nextId() => 'M${_items.length + 1}';

  void save(MenuItem item) {
    if (!_items.contains(item)) _items.add(item);
  }

  /// Number of menu items in this category.
  int countInCategory(String category) =>
      _items.where((i) => i.category == category).length;

  /// Moves every item in [from] to [to]. Used when a category is removed.
  void moveItemsToCategory(String from, String to) {
    for (final i in _items) {
      if (i.category == from) i.category = to;
    }
  }

  /// True if any product uses this unit. Used by UnitRepository.
  bool isUnitInUse(String unit) => _items.any((i) => i.unit == unit);
}
