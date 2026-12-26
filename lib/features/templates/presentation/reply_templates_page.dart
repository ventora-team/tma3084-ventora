import 'package:material_ui/material_ui.dart';

import '../domain/reply_template.dart';

/// Filter mode for the category chips on [ReplyTemplatesPage].
const _filterAll = -1;
const _filterUnassigned = -2;

/// Reply template list and management screen (FR-20, UI-17).
/// Owner and Admin can create, edit, and delete templates and categories.
/// Staff can only read and use templates.
class ReplyTemplatesPage extends StatefulWidget {
  const ReplyTemplatesPage({
    super.key,
    required this.templates,
    required this.canEdit,
    this.onUse,
  });

  final TemplateBox templates;
  final bool canEdit;
  final ValueChanged<String>? onUse;

  @override
  State<ReplyTemplatesPage> createState() => _ReplyTemplatesPageState();
}

class _ReplyTemplatesPageState extends State<ReplyTemplatesPage> {
  int _selectedFilter = _filterAll;
  bool _saving = false;

  void _say(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  Future<void> _showCategoryDialog([TemplateCategory? existing]) async {
    final controller = TextEditingController(text: existing?.name ?? '');
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(existing == null ? 'New category' : 'Rename category'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 60,
          decoration: const InputDecoration(
            labelText: 'Category name',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final value = controller.text.trim();
              if (value.isNotEmpty) Navigator.pop(context, value);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || !mounted) return;
    setState(() => _saving = true);
    try {
      if (existing == null) {
        await widget.templates.createCategory(name);
      } else {
        await widget.templates.renameCategory(existing.id, name);
      }
    } catch (_) {
      if (mounted) _say('Could not save category. Try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _confirmDeleteCategory(TemplateCategory category) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete "${category.name}"?'),
        content: const Text(
          'Templates in this category will be moved to Unassigned.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _saving = true);
    try {
      await widget.templates.deleteCategory(category.id);
      if (_selectedFilter == category.id && mounted) {
        setState(() => _selectedFilter = _filterAll);
      }
      if (mounted) _say('Category deleted. Templates moved to Unassigned.');
    } catch (_) {
      if (mounted) _say('Could not delete category. Try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _showTemplateDialog([ReplyTemplate? existing]) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final bodyCtrl = TextEditingController(text: existing?.body ?? '');
    int? categoryId = existing?.categoryId;
    final categories = widget.templates.categories;

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'New template' : 'Edit template'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: titleCtrl,
                  maxLength: 80,
                  decoration: const InputDecoration(
                    labelText: 'Title',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: bodyCtrl,
                  minLines: 3,
                  maxLines: 6,
                  maxLength: 1000,
                  decoration: const InputDecoration(
                    labelText: 'Reply text',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<int?>(
                  initialValue: categoryId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text(unassignedCategoryLabel),
                    ),
                    for (final c in categories)
                      DropdownMenuItem<int?>(value: c.id, child: Text(c.name)),
                  ],
                  onChanged: (value) =>
                      setDialogState(() => categoryId = value),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (titleCtrl.text.trim().isNotEmpty &&
                    bodyCtrl.text.trim().isNotEmpty) {
                  Navigator.pop(context, true);
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    final title = titleCtrl.text.trim();
    final body = bodyCtrl.text.trim();
    titleCtrl.dispose();
    bodyCtrl.dispose();
    if (saved != true || !mounted) return;
    setState(() => _saving = true);
    try {
      if (existing == null) {
        await widget.templates.createTemplate(
          title: title,
          body: body,
          categoryId: categoryId,
        );
      } else {
        await widget.templates.updateTemplate(
          id: existing.id,
          title: title,
          body: body,
          categoryId: categoryId,
        );
      }
    } catch (_) {
      if (mounted) _say('Could not save template. Try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _confirmDeleteTemplate(ReplyTemplate template) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete "${template.title}"?'),
        content: const Text('This template will be removed permanently.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _saving = true);
    try {
      await widget.templates.deleteTemplate(template.id);
    } catch (_) {
      if (mounted) _say('Could not delete template. Try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  List<ReplyTemplate> _filtered(List<ReplyTemplate> all) {
    if (_selectedFilter == _filterAll) return all;
    if (_selectedFilter == _filterUnassigned) {
      return [
        for (final t in all)
          if (t.isUnassigned) t,
      ];
    }
    return [
      for (final t in all)
        if (t.categoryId == _selectedFilter) t,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: widget.templates,
      builder: (context, _) {
        final box = widget.templates;
        final categories = box.categories;
        final items = _filtered(box.templates);

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (widget.canEdit) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: _saving ? null : () => _showTemplateDialog(),
                    icon: const Icon(Icons.add),
                    label: const Text('New template'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _saving ? null : () => _showCategoryDialog(),
                    icon: const Icon(Icons.create_new_folder_outlined),
                    label: const Text('New category'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
            ],
            if (box.loading || _saving) const LinearProgressIndicator(),
            if (box.loadError != null) ...[
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          box.loadError!,
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: box.load,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected: _selectedFilter == _filterAll,
                  onSelected: (_) =>
                      setState(() => _selectedFilter = _filterAll),
                ),
                ChoiceChip(
                  label: const Text(unassignedCategoryLabel),
                  selected: _selectedFilter == _filterUnassigned,
                  onSelected: (_) =>
                      setState(() => _selectedFilter = _filterUnassigned),
                ),
                for (final c in categories)
                  InputChip(
                    label: Text(c.name),
                    selected: _selectedFilter == c.id,
                    onSelected: (_) => setState(() => _selectedFilter = c.id),
                    onDeleted: widget.canEdit && !_saving
                        ? () => _confirmDeleteCategory(c)
                        : null,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: Text('No reply templates here yet.')),
              )
            else
              for (final t in items)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    t.title,
                                    style: theme.textTheme.titleSmall,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    box.categoryName(t.categoryId),
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            if (widget.onUse != null)
                              TextButton.icon(
                                onPressed: () => widget.onUse!(t.body),
                                icon: const Icon(Icons.north_west, size: 18),
                                label: const Text('Use'),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(t.body),
                        if (widget.canEdit) ...[
                          const SizedBox(height: 4),
                          Wrap(
                            alignment: WrapAlignment.end,
                            spacing: 8,
                            children: [
                              TextButton.icon(
                                onPressed: _saving
                                    ? null
                                    : () => _showTemplateDialog(t),
                                icon: const Icon(Icons.edit_outlined, size: 18),
                                label: const Text('Edit'),
                              ),
                              TextButton.icon(
                                onPressed: _saving
                                    ? null
                                    : () => _confirmDeleteTemplate(t),
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 18,
                                ),
                                label: const Text('Delete'),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }
}
