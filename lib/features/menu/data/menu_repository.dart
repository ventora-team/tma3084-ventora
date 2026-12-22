import 'package:supabase_flutter/supabase_flutter.dart';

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

/// Reads and writes menu items in Supabase (`products` and `product_sizes`).
class MenuRepository {
  MenuRepository([SupabaseClient? client]) : _client = client;

  final SupabaseClient? _client;

  SupabaseClient get _supabase => _client ?? Supabase.instance.client;

  static const _timeout = Duration(seconds: 15);

  // Shared by every screen. Refreshed by fetchItems().
  static List<MenuItem> _items = [];

  Future<List<MenuItem>> fetchItems() async {
    final rows = await _supabase
        .from('products')
        .select(
          'id, name, description, category, available, unit, remove_by, '
          'product_sizes(id, label, price_sen)',
        )
        .order('id')
        .timeout(_timeout);

    final stockById = {for (final i in _items) i.id: i.stock};
    _items = [
      for (final row in rows)
        _fromRow(row)..stock = stockById[row['id'].toString()],
    ];
    return List.unmodifiable(_items);
  }

  /// Creates or updates an item and its Standard price.
  /// A blank price removes the Standard price row.
  Future<void> save(MenuItem item) async {
    final data = <String, dynamic>{
      'name': item.name,
      'description': item.description,
      'category': item.category,
      'available': item.available,
      'unit': item.unit,
      'remove_by': item.removeBy == null ? null : _dateOnly(item.removeBy!),
    };

    var productId = item.id;
    if (productId.isEmpty) {
      final row = await _supabase
          .from('products')
          .insert(data)
          .select('id')
          .single()
          .timeout(_timeout);
      productId = row['id'].toString();
    } else {
      await _supabase
          .from('products')
          .update(data)
          .eq('id', productId)
          .timeout(_timeout);
    }

    final price = item.priceSen;
    if (price == null) {
      if (item.sizeId != null) {
        await _supabase
            .from('product_sizes')
            .delete()
            .eq('id', item.sizeId!)
            .timeout(_timeout);
      }
    } else if (item.sizeId == null) {
      await _supabase
          .from('product_sizes')
          .insert({
            'product_id': productId,
            'label': kStandardSizeLabel,
            'price_sen': price,
            'sort_order': 0,
          })
          .timeout(_timeout);
    } else {
      await _supabase
          .from('product_sizes')
          .update({'price_sen': price})
          .eq('id', item.sizeId!)
          .timeout(_timeout);
    }
  }

  Future<void> setAvailable(MenuItem item, bool available) async {
    await _supabase
        .from('products')
        .update({'available': available})
        .eq('id', item.id)
        .timeout(_timeout);
  }

  /// Number of menu items in this category (from the last fetch).
  int countInCategory(String category) =>
      _items.where((i) => i.category == category).length;

  /// Moves every item in [from] to [to]. Used when a category is removed.
  Future<void> moveItemsToCategory(String from, String to) async {
    await _supabase
        .from('products')
        .update({'category': to})
        .eq('category', from)
        .timeout(_timeout);
    for (final i in _items) {
      if (i.category == from) i.category = to;
    }
  }

  /// True if any product uses this unit (from the last fetch).
  bool isUnitInUse(String unit) => _items.any((i) => i.unit == unit);

  static MenuItem _fromRow(Map<String, dynamic> row) {
    final sizes = (row['product_sizes'] as List?) ?? const [];
    Map<String, dynamic>? standard;
    for (final s in sizes) {
      if (s is Map && s['label'] == kStandardSizeLabel) {
        standard = Map<String, dynamic>.from(s);
        break;
      }
    }
    final removeRaw = row['remove_by'] as String?;
    return MenuItem(
      id: row['id'].toString(),
      sizeId: (standard?['id'] as num?)?.toInt(),
      name: row['name'] as String,
      category: row['category'] as String,
      description: row['description'] as String? ?? '',
      priceSen: (standard?['price_sen'] as num?)?.toInt(),
      removeBy: removeRaw == null ? null : DateTime.parse(removeRaw),
      unit: row['unit'] as String? ?? 'pcs',
      available: row['available'] as bool? ?? true,
    );
  }

  static String _dateOnly(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}
