import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/reply_template.dart';

/// Reads and writes reply templates and categories in Supabase (FR-20).
class SupabaseTemplateStore implements TemplateStore {
  SupabaseTemplateStore([SupabaseClient? client]) : _client = client;

  final SupabaseClient? _client;

  SupabaseClient get _supabase => _client ?? Supabase.instance.client;

  static const _timeout = Duration(seconds: 15);

  @override
  Future<List<TemplateCategory>> fetchCategories() async {
    final rows = await _supabase
        .from('template_categories')
        .select('id, name')
        .order('name', ascending: true)
        .timeout(_timeout);
    return [for (final r in rows) _categoryFromRow(r)];
  }

  @override
  Future<List<ReplyTemplate>> fetchTemplates() async {
    final rows = await _supabase
        .from('reply_templates')
        .select('id, title, body, category_id')
        .order('title', ascending: true)
        .timeout(_timeout);
    return [for (final r in rows) _templateFromRow(r)];
  }

  @override
  Future<TemplateCategory> createCategory(String name) async {
    final row = await _supabase
        .from('template_categories')
        .insert({'name': name.trim()})
        .select('id, name')
        .single()
        .timeout(_timeout);
    return _categoryFromRow(row);
  }

  @override
  Future<TemplateCategory> renameCategory(int id, String name) async {
    final row = await _supabase
        .from('template_categories')
        .update({'name': name.trim()})
        .eq('id', id)
        .select('id, name')
        .single()
        .timeout(_timeout);
    return _categoryFromRow(row);
  }

  @override
  Future<void> deleteCategory(int id) async {
    await _supabase
        .from('template_categories')
        .delete()
        .eq('id', id)
        .timeout(_timeout);
  }

  @override
  Future<ReplyTemplate> createTemplate({
    required String title,
    required String body,
    int? categoryId,
  }) async {
    final row = await _supabase
        .from('reply_templates')
        .insert({
          'title': title.trim(),
          'body': body.trim(),
          'category_id': categoryId,
        })
        .select('id, title, body, category_id')
        .single()
        .timeout(_timeout);
    return _templateFromRow(row);
  }

  @override
  Future<ReplyTemplate> updateTemplate({
    required int id,
    required String title,
    required String body,
    int? categoryId,
  }) async {
    final row = await _supabase
        .from('reply_templates')
        .update({
          'title': title.trim(),
          'body': body.trim(),
          'category_id': categoryId,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', id)
        .select('id, title, body, category_id')
        .single()
        .timeout(_timeout);
    return _templateFromRow(row);
  }

  @override
  Future<void> deleteTemplate(int id) async {
    await _supabase
        .from('reply_templates')
        .delete()
        .eq('id', id)
        .timeout(_timeout);
  }

  static TemplateCategory _categoryFromRow(Map<String, dynamic> row) =>
      TemplateCategory(
        id: (row['id'] as num).toInt(),
        name: row['name'] as String,
      );

  static ReplyTemplate _templateFromRow(Map<String, dynamic> row) =>
      ReplyTemplate(
        id: (row['id'] as num).toInt(),
        title: row['title'] as String,
        body: row['body'] as String,
        categoryId: (row['category_id'] as num?)?.toInt(),
      );
}
