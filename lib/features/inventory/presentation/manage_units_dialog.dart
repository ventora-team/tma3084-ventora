import 'package:material_ui/material_ui.dart';

import '../domain/unit_repository.dart';

/// Opens the unit list. Call from the menu item form or the Inventory tab.
Future<void> showManageUnits(BuildContext context, UnitRepository repo) {
  return showDialog<void>(
    context: context,
    builder: (_) => _ManageUnitsDialog(repo: repo),
  );
}

class _ManageUnitsDialog extends StatefulWidget {
  const _ManageUnitsDialog({required this.repo});

  final UnitRepository repo;

  @override
  State<_ManageUnitsDialog> createState() => _ManageUnitsDialogState();
}

class _ManageUnitsDialogState extends State<_ManageUnitsDialog> {
  final _input = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.repo.addUnit(_input.text);
      if (!mounted) return;
      _input.clear();
    } on UnitException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(String code) async {
    try {
      await widget.repo.removeUnit(code);
      if (!mounted) return;
      setState(() => _error = null);
    } on UnitException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: const Text('Units'),
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final u in widget.repo.units)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(u),
                  IconButton(
                    tooltip: 'Remove $u',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _remove(u),
                  ),
                ],
              ),
            const SizedBox(height: 12),
            TextField(
              controller: _input,
              decoration: const InputDecoration(
                labelText: 'New unit (e.g. box)',
              ),
              onSubmitted: (_) => _add(),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _busy ? null : _add,
              child: const Text('Add unit'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: scheme.error)),
            ],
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
