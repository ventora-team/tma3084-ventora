import 'package:material_ui/material_ui.dart';

import '../domain/category_repository.dart';

Future<void> showManageCategories(
  BuildContext context,
  CategoryRepository repo,
) {
  return showDialog<void>(
    context: context,
    builder: (_) => _ManageCategoriesDialog(repo: repo),
  );
}

class _ManageCategoriesDialog extends StatefulWidget {
  const _ManageCategoriesDialog({required this.repo});

  final CategoryRepository repo;

  @override
  State<_ManageCategoriesDialog> createState() =>
      _ManageCategoriesDialogState();
}

class _ManageCategoriesDialogState extends State<_ManageCategoriesDialog> {
  final _newName = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _newName.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    try {
      await widget.repo.addCategory(_newName.text);
      _newName.clear();
      setState(() => _error = null);
    } on CategoryException catch (e) {
      setState(() => _error = e.message);
    }
  }

  Future<void> _remove(String name) async {
    try {
      await widget.repo.removeCategory(name);
      setState(() => _error = null);
    } on CategoryException catch (e) {
      setState(() => _error = e.message);
    }
  }

  void _move(int oldIndex, int newIndex) {
    widget.repo.moveCategory(oldIndex, newIndex);
    widget.repo.saveOrder();
    setState(() => _error = null);
  }

  @override
  Widget build(BuildContext context) {
    final cats = widget.repo.categories;
    return AlertDialog(
      title: const Text('Categories'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Drag to change the order. This is the order of the chips.',
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 280,
              child: ReorderableListView.builder(
                buildDefaultDragHandles: false,
                itemCount: cats.length,
                onReorderItem: _move,
                itemBuilder: (context, i) {
                  final c = cats[i];
                  return ListTile(
                    key: ValueKey(c),
                    contentPadding: EdgeInsets.zero,
                    leading: ReorderableDragStartListener(
                      index: i,
                      child: const Icon(Icons.drag_handle),
                    ),
                    title: Text(c),
                    trailing: IconButton(
                      tooltip: 'Remove $c',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _remove(c),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _newName,
              decoration: const InputDecoration(
                labelText: 'New category (e.g. Seasonal)',
              ),
              onSubmitted: (_) => _add(),
            ),
            const SizedBox(height: 8),
            FilledButton(onPressed: _add, child: const Text('Add category')),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Done'),
        ),
      ],
    );
  }
}
