import 'supabase_menu_store.dart';

const kMenuCategories = ['Limited', 'Cake', 'Cookie', 'Special'];

const kUnassignedCategory = 'Unassigned';

/// Size label for the single price until FR-02 adds real sizes.
const kStandardSizeLabel = 'Standard';

class MenuItem {
  MenuItem({
    required this.id,
    required this.name,
    required this.category,
    this.description = '',
    this.stock,
    this.priceSen,
    this.removeBy,
    this.unit = 'pcs',
    this.available = true,
    this.sizeId,
    this.pointsValue = 0,
  });

  /// products.id as text. Empty for an item not yet saved.
  final String id;

  /// product_sizes.id of the Standard price row, if one exists.
  final int? sizeId;

  String name;
  String category;
  String description;

  /// Kept in memory only until FR-07 adds batches.
  int? stock;

  /// Price in sen (integer money).
  int? priceSen;
  DateTime? removeBy;

  /// Points earned per unit sold (FR-09). Whole points, 0 means none.
  int pointsValue;

  /// Unit from the units list (kg, pcs, ...).
  String unit;

  bool available;

  /// Price in ringgit for display. Null when no price is set.
  double? get price => priceSen == null ? null : priceSen! / 100;
}

/// Parses a ringgit amount typed by staff into sen. Null if empty or invalid.
int? parsePriceSen(String raw) {
  final value = double.tryParse(raw.trim());
  if (value == null || value < 0) return null;
  return (value * 100).round();
}

/// Formats sen as ringgit with two decimals, for the price field.
String formatPriceSen(int sen) => (sen / 100).toStringAsFixed(2);

/// Database operations for menu items. Implemented by SupabaseMenuStore;
/// tests use an in-memory fake.
abstract class MenuStore {
  Future<List<MenuItem>> fetchAll();
  Future<String> insertProduct(Map<String, dynamic> data);
  Future<void> updateProduct(String id, Map<String, dynamic> data);
  Future<void> updateCategory(String from, String to);
  Future<void> insertStandardSize(String productId, int priceSen);
  Future<void> updateSizePrice(int sizeId, int priceSen);
  Future<void> deleteSize(int sizeId);
}

/// Menu logic: saving items, availability, category moves and the shared cache.
class MenuRepository {
  MenuRepository([MenuStore? store]) : _store = store ?? SupabaseMenuStore();

  final MenuStore _store;

  // Shared by every screen. Refreshed by fetchItems().
  static List<MenuItem> _items = [];

  Future<List<MenuItem>> fetchItems() async {
    final stockById = {for (final i in _items) i.id: i.stock};
    final fetched = await _store.fetchAll();
    for (final i in fetched) {
      i.stock = stockById[i.id];
    }
    _items = fetched;
    return List.unmodifiable(_items);
  }

  /// Creates or updates an item and its Standard price.
  /// A blank price removes the Standard price row.
  Future<void> save(MenuItem item) async {
    final data = productData(item);
    var productId = item.id;
    if (productId.isEmpty) {
      productId = await _store.insertProduct(data);
    } else {
      await _store.updateProduct(productId, data);
    }

    final price = item.priceSen;
    final sizeId = item.sizeId;
    if (price == null) {
      if (sizeId != null) await _store.deleteSize(sizeId);
    } else if (sizeId == null) {
      await _store.insertStandardSize(productId, price);
    } else {
      await _store.updateSizePrice(sizeId, price);
    }
  }

  Future<void> setAvailable(MenuItem item, bool available) =>
      _store.updateProduct(item.id, {'available': available});

  /// Number of menu items in this category (from the last fetch).
  int countInCategory(String category) =>
      _items.where((i) => i.category == category).length;

  /// Moves every item in [from] to [to]. Used when a category is removed.
  Future<void> moveItemsToCategory(String from, String to) async {
    await _store.updateCategory(from, to);
    for (final i in _items) {
      if (i.category == from) i.category = to;
    }
  }

  /// True if any product uses this unit (from the last fetch).
  bool isUnitInUse(String unit) => _items.any((i) => i.unit == unit);

  /// Columns written to `products` for an item.
  static Map<String, dynamic> productData(MenuItem item) => {
    'name': item.name,
    'description': item.description,
    'category': item.category,
    'available': item.available,
    'unit': item.unit,
    'remove_by': item.removeBy == null ? null : dateOnly(item.removeBy!),
    'points_value': item.pointsValue,
  };

  /// yyyy-mm-dd, as the `date` column expects.
  static String dateOnly(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}
