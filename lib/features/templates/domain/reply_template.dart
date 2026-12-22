import 'package:flutter/foundation.dart';

import '../../ai/data/ai_service.dart';

/// Label shown when a template has no assigned category.
const unassignedCategoryLabel = 'Unassigned';

class TemplateCategory {
  const TemplateCategory({required this.id, required this.name});

  final int id;
  final String name;
}

class ReplyTemplate {
  const ReplyTemplate({
    required this.id,
    required this.title,
    required this.body,
    this.categoryId,
  });

  final int id;
  final String title;
  final String body;

  /// Null means the template is in [unassignedCategoryLabel].
  final int? categoryId;

  bool get isUnassigned => categoryId == null;
}

/// Built-in fallback templates matching [templateReplies].
const List<ReplyTemplate> defaultReplyTemplates = [
  ReplyTemplate(
    id: -1,
    title: 'General check-in',
    body: 'Hi, thank you for messaging Mawar Cake House! Let me check and get back to you shortly.',
  ),
  ReplyTemplate(
    id: -2,
    title: 'Cake unavailable',
    body: 'Sorry, that cake is not available today. Would you like to see what we have instead?',
  ),
  ReplyTemplate(
    id: -3,
    title: 'Order deposit reminder',
    body: 'Thank you for your order. A deposit confirms it, and we will message you when it is ready.',
  ),
];

/// Persistence boundary for reply templates and categories (FR-20).
abstract class TemplateStore {
  Future<List<TemplateCategory>> fetchCategories();
  Future<List<ReplyTemplate>> fetchTemplates();
  Future<TemplateCategory> createCategory(String name);
  Future<TemplateCategory> renameCategory(int id, String name);
  Future<void> deleteCategory(int id);
  Future<ReplyTemplate> createTemplate({
    required String title,
    required String body,
    int? categoryId,
  });
  Future<ReplyTemplate> updateTemplate({
    required int id,
    required String title,
    required String body,
    int? categoryId,
  });
  Future<void> deleteTemplate(int id);
}

/// In-memory store for tests and offline previews.
class MemoryTemplateStore implements TemplateStore {
  MemoryTemplateStore({
    List<TemplateCategory>? categories,
    List<ReplyTemplate>? templates,
  }) : _categories = List.of(categories ?? const []),
       _templates = List.of(templates ?? defaultReplyTemplates);

  final List<TemplateCategory> _categories;
  final List<ReplyTemplate> _templates;
  int _nextCategoryId = 1;
  int _nextTemplateId = 1;

  @override
  Future<List<TemplateCategory>> fetchCategories() async =>
      List.unmodifiable(_categories);

  @override
  Future<List<ReplyTemplate>> fetchTemplates() async =>
      List.unmodifiable(_templates);

  @override
  Future<TemplateCategory> createCategory(String name) async {
    final trimmed = name.trim();
    final created = TemplateCategory(id: _nextCategoryId++, name: trimmed);
    _categories.add(created);
    return created;
  }

  @override
  Future<TemplateCategory> renameCategory(int id, String name) async {
    final index = _categories.indexWhere((c) => c.id == id);
    if (index < 0) throw StateError('Category not found');
    final updated = TemplateCategory(id: id, name: name.trim());
    _categories[index] = updated;
    return updated;
  }

  @override
  Future<void> deleteCategory(int id) async {
    _categories.removeWhere((c) => c.id == id);
    for (var i = 0; i < _templates.length; i++) {
      final t = _templates[i];
      if (t.categoryId == id) {
        _templates[i] = ReplyTemplate(
          id: t.id,
          title: t.title,
          body: t.body,
          categoryId: null,
        );
      }
    }
  }

  @override
  Future<ReplyTemplate> createTemplate({
    required String title,
    required String body,
    int? categoryId,
  }) async {
    final created = ReplyTemplate(
      id: _nextTemplateId++,
      title: title.trim(),
      body: body.trim(),
      categoryId: categoryId,
    );
    _templates.add(created);
    return created;
  }

  @override
  Future<ReplyTemplate> updateTemplate({
    required int id,
    required String title,
    required String body,
    int? categoryId,
  }) async {
    final index = _templates.indexWhere((t) => t.id == id);
    if (index < 0) throw StateError('Template not found');
    final updated = ReplyTemplate(
      id: id,
      title: title.trim(),
      body: body.trim(),
      categoryId: categoryId,
    );
    _templates[index] = updated;
    return updated;
  }

  @override
  Future<void> deleteTemplate(int id) async {
    _templates.removeWhere((t) => t.id == id);
  }
}

/// Holds loaded reply templates and categories and notifies listeners on change.
class TemplateBox extends ChangeNotifier {
  TemplateBox([TemplateStore? store]) : _store = store ?? MemoryTemplateStore();

  final TemplateStore _store;
  final List<TemplateCategory> _categories = [];
  final List<ReplyTemplate> _templates = [];
  bool loading = false;
  bool loaded = false;
  String? loadError;

  List<TemplateCategory> get categories => List.unmodifiable(_categories);
  List<ReplyTemplate> get templates => List.unmodifiable(_templates);

  /// Bodies to show on ReplyPage when AI is unavailable.
  /// Falls back to the 3 built-in [templateReplies] when not loaded or empty.
  List<String> get bodiesOrFallback {
    if (_templates.isEmpty) return templateReplies;
    return [for (final t in _templates) t.body];
  }

  String categoryName(int? categoryId) {
    if (categoryId == null) return unassignedCategoryLabel;
    for (final c in _categories) {
      if (c.id == categoryId) return c.name;
    }
    return unassignedCategoryLabel;
  }

  Future<void> load() async {
    loading = true;
    loadError = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        _store.fetchCategories(),
        _store.fetchTemplates(),
      ]);
      _categories
        ..clear()
        ..addAll(results[0] as List<TemplateCategory>);
      _templates
        ..clear()
        ..addAll(results[1] as List<ReplyTemplate>);
      loaded = true;
    } catch (_) {
      loadError = 'Could not load reply templates. Using built-in replies.';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> createCategory(String name) async {
    final created = await _store.createCategory(name);
    _categories.add(created);
    notifyListeners();
  }

  Future<void> renameCategory(int id, String name) async {
    final updated = await _store.renameCategory(id, name);
    final i = _categories.indexWhere((c) => c.id == id);
    if (i >= 0) _categories[i] = updated;
    notifyListeners();
  }

  Future<void> deleteCategory(int id) async {
    await _store.deleteCategory(id);
    _categories.removeWhere((c) => c.id == id);
    for (var i = 0; i < _templates.length; i++) {
      final t = _templates[i];
      if (t.categoryId == id) {
        _templates[i] = ReplyTemplate(
          id: t.id,
          title: t.title,
          body: t.body,
          categoryId: null,
        );
      }
    }
    notifyListeners();
  }

  Future<void> createTemplate({
    required String title,
    required String body,
    int? categoryId,
  }) async {
    final created = await _store.createTemplate(
      title: title,
      body: body,
      categoryId: categoryId,
    );
    _templates.add(created);
    notifyListeners();
  }

  Future<void> updateTemplate({
    required int id,
    required String title,
    required String body,
    int? categoryId,
  }) async {
    final updated = await _store.updateTemplate(
      id: id,
      title: title,
      body: body,
      categoryId: categoryId,
    );
    final i = _templates.indexWhere((t) => t.id == id);
    if (i >= 0) _templates[i] = updated;
    notifyListeners();
  }

  Future<void> deleteTemplate(int id) async {
    await _store.deleteTemplate(id);
    _templates.removeWhere((t) => t.id == id);
    notifyListeners();
  }
}
