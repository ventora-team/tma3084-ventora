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
          'id, name, description, category, available, unit, remove_by, points_value, '
          'product_sizes(id, label, price_sen)',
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
  Future<void> insertStandardSize(String productId, int priceSen) async {
    await _supabase
        .from('product_sizes')
        .insert({
          'product_id': productId,
          'label': kStandardSizeLabel,
          'price_sen': priceSen,
          'sort_order': 0,
        })
        .timeout(_timeout);
  }

  @override
  Future<void> updateSizePrice(int sizeId, int priceSen) async {
    await _supabase
        .from('product_sizes')
        .update({'price_sen': priceSen})
        .eq('id', sizeId)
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
      pointsValue: (row['points_value'] as num?)?.toInt() ?? 0,
    );
  }
}
