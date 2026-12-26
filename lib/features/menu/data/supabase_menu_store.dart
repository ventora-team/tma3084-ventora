import 'package:supabase_flutter/supabase_flutter.dart';

import 'menu_repository.dart';

/// Reads and writes menu items in Supabase (`products` and `product_sizes`).
class SupabaseMenuStore implements MenuStore {
  SupabaseMenuStore([SupabaseClient? client]) : _client = client;

  final SupabaseClient? _client;

  SupabaseClient get _supabase => _client ?? Supabase.instance.client;

  static const _timeout = Duration(seconds: 15);

  @override
  Future<List<MenuItem>> fetchAll() async {
    final rows = await _supabase
        .from('products')
        .select(
          'id, name, description, category, available, unit, display_unit, remove_by, '
          'points_value, product_sizes(id, label, price_sen, pricing_basis, '
          'pack_weight_g, points_per_pack, active, sort_order)',
        )
        .order('id')
        .timeout(_timeout);
    return [for (final row in rows) _fromRow(row)];
  }

  @override
  Future<String> insertProduct(Map<String, dynamic> data) async {
    final row = await _supabase
        .from('products')
        .insert(data)
        .select('id')
        .single()
        .timeout(_timeout);
    return row['id'].toString();
  }

  @override
  Future<void> updateProduct(String id, Map<String, dynamic> data) async {
    await _supabase
        .from('products')
        .update(data)
        .eq('id', id)
        .timeout(_timeout);
  }

  @override
  Future<void> updateCategory(String from, String to) async {
    await _supabase
        .from('products')
        .update({'category': to})
        .eq('category', from)
        .timeout(_timeout);
  }

  @override
  Future<int> insertSize(String productId, ProductSize size) async {
    final row = await _supabase
        .from('product_sizes')
        .insert(_sizeData(productId, size))
        .select('id')
        .single()
        .timeout(_timeout);
    return (row['id'] as num).toInt();
  }

  @override
  Future<void> updateSize(ProductSize size) async {
    final id = size.id;
    if (id == null) return;
    await _supabase
        .from('product_sizes')
        .update(_sizeData(null, size))
        .eq('id', id)
        .timeout(_timeout);
  }

  @override
  Future<void> deleteSize(int sizeId) async {
    await _supabase
        .from('product_sizes')
        .delete()
        .eq('id', sizeId)
        .timeout(_timeout);
  }

  /// Columns written to `product_sizes`. A weight pack stores its pack weight in grams;
  /// a count pack stores none.
  static Map<String, dynamic> _sizeData(String? productId, ProductSize s) =>
      <String, dynamic>{
        if (productId != null) 'product_id': productId,
        'label': s.label,
        'price_sen': s.priceSen,
        'pricing_basis': s.pricingBasis,
        'pack_weight_g': s.isWeightPack ? s.packWeightG : null,
        'points_per_pack': s.pointsPerPack,
        'active': s.active,
        'sort_order': s.sortOrder,
      };

  static ProductSize _sizeFromRow(Map<String, dynamic> s) => ProductSize(
        id: (s['id'] as num?)?.toInt(),
        label: s['label'] as String? ?? '',
        priceSen: (s['price_sen'] as num?)?.toInt() ?? 0,
        pricingBasis: s['pricing_basis'] as String? ?? kPricingCount,
        packWeightG: (s['pack_weight_g'] as num?)?.toInt(),
        pointsPerPack: (s['points_per_pack'] as num?)?.toInt() ?? 0,
        active: s['active'] as bool? ?? true,
        sortOrder: (s['sort_order'] as num?)?.toInt() ?? 0,
      );

  static MenuItem _fromRow(Map<String, dynamic> row) {
    final rawSizes = (row['product_sizes'] as List?) ?? const [];
    final sizes = [
      for (final s in rawSizes)
        if (s is Map) _sizeFromRow(Map<String, dynamic>.from(s)),
    ]..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    final removeRaw = row['remove_by'] as String?;
    return MenuItem(
      id: row['id'].toString(),
      name: row['name'] as String,
      category: row['category'] as String,
      description: row['description'] as String? ?? '',
      sizes: sizes,
      removeBy: removeRaw == null ? null : DateTime.parse(removeRaw),
      unit: row['unit'] as String? ?? 'pcs',
      displayUnit: row['display_unit'] as String? ?? 'g',
      available: row['available'] as bool? ?? true,
      pointsValue: (row['points_value'] as num?)?.toInt() ?? 0,
    );
  }
}
