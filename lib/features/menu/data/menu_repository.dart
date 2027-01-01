import 'package:flutter/foundation.dart' show visibleForTesting;

import 'supabase_menu_store.dart';

const kMenuCategories = ['Limited', 'Cake', 'Cookie', 'Special'];

const kUnassignedCategory = 'Unassigned';

/// Label for the single price of an item saved before sizes were added (FR-02).
const kStandardSizeLabel = 'Standard';

/// Pricing basis of a size (SRS v1.1 FR-06): a count pack, or a fixed weight pack.
const kPricingCount = 'count';
const kPricingWeight = 'weight';

/// One size of a product (product_sizes). Each size has its own price and points per pack.
class ProductSize {
  ProductSize({
    this.id,
    required this.label,
    required this.priceSen,
    this.pricingBasis = kPricingCount,
    this.packWeightG,
    this.pointsPerPack = 0,
    this.active = true,
    this.sortOrder = 0,
  });

  /// product_sizes.id. Null until the size is saved.
  int? id;
  String label;

  /// Price per pack in sen (integer money).
  int priceSen;

  /// kPricingCount or kPricingWeight.
  String pricingBasis;

  /// Weight of one pack in whole grams. Only for weight packs.
  int? packWeightG;

  /// Whole points per pack (FR-09). Not affected by price.
  int pointsPerPack;

  /// A switched-off size is hidden from the QR menu and cannot be ordered.
  bool active;
  int sortOrder;

  bool get isWeightPack => pricingBasis == kPricingWeight;
}

class MenuItem {
  MenuItem({
    required this.id,
    required this.name,
    required this.category,
    this.description = '',
    this.stock,
    List<ProductSize>? sizes,
    int? priceSen,
    int? sizeId,
    this.removeBy,
    this.unit = 'pcs',
    this.displayUnit = 'g',
    this.available = true,
    this.pointsValue = 0,
    this.photoPath,
  }) : sizes =
           sizes ??
           [
             if (priceSen != null)
               ProductSize(
                 id: sizeId,
                 label: kStandardSizeLabel,
                 priceSen: priceSen,
               ),
           ];

  /// products.id as text. Empty for an item not yet saved.
  final String id;

  String name;
  String category;
  String description;

  /// Kept in memory only until FR-07 adds batches.
  int? stock;

  /// The sizes of this product, in display order. Empty when no size is set.
  List<ProductSize> sizes;

  DateTime? removeBy;

  /// Unit from the units list (kg, pcs, ...). Kept until the units screens are replaced.
  String unit;

  /// g or kg, for showing weights on the menu and receipts (SRS v1.1 FR-06).
  String displayUnit;

  /// Legacy per-product points value (FR-09). Points are per size now; kept so the
  /// current menu form still works until the sizes form is built.
  int pointsValue;

  bool available;

  /// Path inside the menu-photos bucket, e.g. cake-mita-1735700000.jpg. Null when no photo.
  String? photoPath;

  /// First size, or null when there are none. Used by screens that still show one price.
  ProductSize? get primarySize => sizes.isEmpty ? null : sizes.first;

  /// product_sizes.id of the first size, if it is saved.
  int? get sizeId => primarySize?.id;

  /// Price in sen of the first size. Null when no size is set.
  int? get priceSen => primarySize?.priceSen;

  /// Sets the price of the first size. A null value removes all sizes.
  set priceSen(int? value) {
    if (value == null) {
      sizes.clear();
    } else if (sizes.isEmpty) {
      sizes.add(ProductSize(label: kStandardSizeLabel, priceSen: value));
    } else {
      sizes.first.priceSen = value;
    }
  }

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

  /// Inserts a size and returns its product_sizes.id.
  Future<int> insertSize(String productId, ProductSize size);
  Future<void> updateSize(ProductSize size);
  Future<void> deleteSize(int sizeId);
}

/// Menu logic: saving items, availability, category moves and the shared cache.
class MenuRepository {
  MenuRepository([MenuStore? store]) : _store = store ?? SupabaseMenuStore();

  final MenuStore _store;

  // Shared by every screen. Refreshed by fetchItems().
  static List<MenuItem> _items = [];

  // Size ids as they were in the database at the last fetch or save, per product.
  // Kept apart from _items because the form edits those same objects in place.
  static final Map<String, Set<int>> _knownSizeIds = {};

  /// Clears the shared cache. For tests only.
  @visibleForTesting
  static void resetCacheForTests() {
    _items = [];
    _knownSizeIds.clear();
  }

  Future<List<MenuItem>> fetchItems() async {
    final stockById = {for (final i in _items) i.id: i.stock};
    final fetched = await _store.fetchAll();
    _knownSizeIds.clear();
    for (final i in fetched) {
      i.stock = stockById[i.id];
      _knownSizeIds[i.id] = {
        for (final s in i.sizes)
          if (s.id != null) s.id!,
      };
    }
    _items = fetched;
    return List.unmodifiable(_items);
  }

  /// Creates or updates an item and all of its sizes.
  /// Sizes removed from the item are deleted. Sizes are saved in list order.
  Future<void> save(MenuItem item) async {
    final data = productData(item);
    var productId = item.id;
    if (productId.isEmpty) {
      productId = await _store.insertProduct(data);
    } else {
      await _store.updateProduct(productId, data);
    }

    final previous = _knownSizeIds[productId] ?? <int>{};
    final current = <int>{};
    for (var i = 0; i < item.sizes.length; i++) {
      final size = item.sizes[i];
      size.sortOrder = i;
      final id = size.id;
      if (id == null) {
        size.id = await _store.insertSize(productId, size);
      } else {
        await _store.updateSize(size);
      }
      current.add(size.id!);
    }

    for (final id in previous) {
      if (!current.contains(id)) {
        await _store.deleteSize(id);
      }
    }
    _knownSizeIds[productId] = current;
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
    'display_unit': item.displayUnit,
    'remove_by': item.removeBy == null ? null : dateOnly(item.removeBy!),
    'points_value': item.pointsValue,
    'photo_url': item.photoPath,
  };

  /// yyyy-mm-dd, as the `date` column expects.
  static String dateOnly(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}
