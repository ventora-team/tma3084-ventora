import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/category_repository.dart';
import 'menu_repository.dart';

/// Reads and writes `public.menu_categories` (FR-06).
class SupabaseCategoryStore implements CategoryStore {
  SupabaseCategoryStore([SupabaseClient? client]) : _client = client;

  final SupabaseClient? _client;

  SupabaseClient get _supabase => _client ?? Supabase.instance.client;

  static const _timeout = Duration(seconds: 15);

  @override
  Future<List<String>> fetchNames() async {
    final rows = await _supabase
        .from('menu_categories')
        .select('name')
        .order('sort_order', ascending: true)
        .timeout(_timeout);
    return [for (final row in rows) row['name'] as String];
  }

  @override
  Future<void> add(String name, int sortOrder) async {
    await _supabase
        .from('menu_categories')
        .insert({'name': name, 'sort_order': sortOrder})
        .timeout(_timeout);
  }

  @override
  Future<void> remove(String name) async {
    await _supabase
        .rpc('remove_menu_category', params: {'p_name': name})
        .timeout(_timeout);
  }

  @override
  Future<void> saveOrder(List<String> names) async {
    for (var i = 0; i < names.length; i++) {
      await _supabase
          .from('menu_categories')
          .update({'sort_order': i})
          .eq('name', names[i])
          .timeout(_timeout);
    }
  }
}

/// Categories kept in memory, for tests. Starts with the standard list.
class MemoryCategoryStore implements CategoryStore {
  MemoryCategoryStore() : _names = List.of(kMenuCategories);

  final List<String> _names;

  @override
  Future<List<String>> fetchNames() async => List.of(_names);

  @override
  Future<void> add(String name, int sortOrder) async => _names.add(name);

  @override
  Future<void> remove(String name) async => _names.remove(name);

  @override
  Future<void> saveOrder(List<String> names) async {
    _names
      ..clear()
      ..addAll(names);
  }
}
