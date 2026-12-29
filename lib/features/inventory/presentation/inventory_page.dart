import 'package:material_ui/material_ui.dart';

import '../../../app/session.dart';
import '../../menu/data/menu_repository.dart';
import '../data/batch_store.dart';
import '../domain/inventory_repository.dart';

String _date(DateTime d) => '${d.day}/${d.month}/${d.year}';

String _qty(double q) =>
    q == q.roundToDouble() ? q.toInt().toString() : q.toStringAsFixed(1);

enum _Filter { all, low, expiring, out }

String _filterLabel(_Filter f) => switch (f) {
  _Filter.all => 'All',
  _Filter.low => 'Low Stock',
  _Filter.expiring => 'Expiring Soon',
  _Filter.out => 'Out of Stock',
};

class InventoryPage extends StatefulWidget {
  const InventoryPage({super.key});

  @override
  State<InventoryPage> createState() => _InventoryPageState();
}

class _InventoryPageState extends State<InventoryPage> {
  late final _repo = InventoryRepository(
    MenuRepository(),
    SupabaseBatchStore(),
  );
  _Filter _filter = _Filter.all;
  List<MenuItem> _items = const [];
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await _repo.fetchProducts();
      await _repo.load();
      if (!mounted) return;
      setState(() => _items = items);
    } catch (_) {
      // Inline message, not a SnackBar: a SnackBar here would queue ahead of
      // other messages on the same screen.
      if (!mounted) return;
      setState(() => _loadFailed = true);
    }
  }

  void _refresh() => setState(() {});

  bool _matches(MenuItem i) => switch (_filter) {
    _Filter.all => true,
    _Filter.low => _repo.isLowStock(i.id),
    _Filter.expiring => _repo.isExpiringSoon(i.id),
    _Filter.out => _repo.stockFor(i.id) <= 0,
  };

  @override
  Widget build(BuildContext context) {
    final visible = _items.where(_matches).toList();
    final inStock = visible.where((i) => _repo.stockFor(i.id) > 0).toList();
    final soldOut = visible.where((i) => _repo.stockFor(i.id) <= 0).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final f in _Filter.values)
              ChoiceChip(
                label: Text(_filterLabel(f)),
                selected: _filter == f,
                onSelected: (_) => setState(() => _filter = f),
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (_loadFailed)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('Could not load products.')),
          )
        else if (visible.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('No products match this filter.')),
          ),
        for (final i in inStock)
          _ProductCard(item: i, repo: _repo, onChanged: _refresh),
        if (soldOut.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 16, 4, 8),
            child: Text(
              'Sold out',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          for (final i in soldOut)
            _ProductCard(
              item: i,
              repo: _repo,
              onChanged: _refresh,
              dimmed: true,
            ),
        ],
      ],
    );
  }
}

class _ProductCard extends StatefulWidget {
  const _ProductCard({
    required this.item,
    required this.repo,
    required this.onChanged,
    this.dimmed = false,
  });

  final MenuItem item;
  final InventoryRepository repo;
  final VoidCallback onChanged;
  final bool dimmed;

  @override
  State<_ProductCard> createState() => _ProductCardState();
}

class _ProductCardState extends State<_ProductCard> {
  bool _showInactive = false;

  String get _status {
    final id = widget.item.id;
    if (widget.repo.stockFor(id) <= 0) return 'Sold out';
    if (widget.repo.isExpiringSoon(id)) return 'Expiring soon';
    if (widget.repo.isLowStock(id)) return 'Low stock';
    return 'In stock';
  }

  Future<void> _addBatch() async {
    final added = await showDialog<bool>(
      context: context,
      builder: (_) => _AddBatchDialog(repo: widget.repo, item: widget.item),
    );
    if (added == true) widget.onChanged();
  }

  Future<void> _removeBatch(InventoryBatch b) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove batch?'),
        content: Text(
          'This removes ${_qty(b.quantity)} ${widget.item.unit} '
          'from stock.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await widget.repo.removeBatch(b.id);
    widget.onChanged();
  }

  Future<void> _markEarly(InventoryBatch b, String status) async {
    try {
      await widget.repo.markEarly(b.id, status);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not mark the batch: $e')));
      return;
    }
    widget.onChanged();
  }

  Future<void> _restoreBatch(InventoryBatch b) async {
    try {
      await widget.repo.restoreBatch(b.id);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not restore the batch: $e')),
      );
      return;
    }
    widget.onChanged();
  }

  String _stateLabel(InventoryBatch b) => switch (widget.repo.stateOf(b)) {
    BatchState.expired => 'Expired',
    BatchState.markedEarly =>
      b.earlyStatus == 'unusable' ? 'Unusable' : 'Marked expired',
    _ => 'Sold out',
  };

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final stock = widget.repo.stockFor(item.id);
    final active = widget.repo.activeBatches(item.id);
    final inactive = widget.repo.inactiveBatches(item.id);

    final card = Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ExpansionTile(
        title: Text(
          item.name,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text('${_qty(stock)} ${item.unit} · $_status'),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (active.isEmpty) const Text('No batches in stock.'),
          for (final b in active)
            _BatchRow(
              batch: b,
              unit: item.unit,
              onRemove: () => _removeBatch(b),
              onMarkEarly: (status) => _markEarly(b, status),
            ),
          if (inactive.isNotEmpty) ...[
            TextButton(
              onPressed: () => setState(() => _showInactive = !_showInactive),
              child: Text(
                _showInactive
                    ? 'Hide sold-out and expired (${inactive.length})'
                    : 'Show sold-out and expired (${inactive.length})',
              ),
            ),
            if (_showInactive)
              for (final b in inactive)
                Opacity(
                  opacity: 0.5,
                  child: _BatchRow(
                    batch: b,
                    unit: item.unit,
                    label: _stateLabel(b),
                    onRemove: () => _removeBatch(b),
                    onRestore:
                        currentRole.value.isManager && b.earlyStatus != null
                        ? () => _restoreBatch(b)
                        : null,
                  ),
                ),
          ],
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _addBatch,
            icon: const Icon(Icons.add),
            label: const Text('Add batch'),
          ),
        ],
      ),
    );

    return widget.dimmed ? Opacity(opacity: 0.5, child: card) : card;
  }
}

class _BatchRow extends StatelessWidget {
  const _BatchRow({
    required this.batch,
    required this.unit,
    required this.onRemove,
    this.label,
    this.onMarkEarly,
    this.onRestore,
  });

  final InventoryBatch batch;
  final String unit;
  final String? label;
  final VoidCallback onRemove;

  /// Called with 'expired' or 'unusable'. Null hides the mark actions.
  final void Function(String status)? onMarkEarly;

  /// Null unless the batch is marked early and the user is Owner or Admin.
  final VoidCallback? onRestore;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      title: Text(
        '${_qty(batch.quantity)} $unit${label == null ? '' : ' · $label'}',
      ),
      subtitle: Text(
        'Received ${_date(batch.receivedOn)} · '
        'Replace by ${_date(batch.replaceBy)}',
      ),
      trailing: PopupMenuButton<String>(
        tooltip: 'Batch actions',
        onSelected: (choice) {
          switch (choice) {
            case 'expired':
              onMarkEarly?.call('expired');
            case 'unusable':
              onMarkEarly?.call('unusable');
            case 'restore':
              onRestore?.call();
            case 'remove':
              onRemove();
          }
        },
        itemBuilder: (_) => [
          if (onMarkEarly != null) ...[
            const PopupMenuItem(value: 'expired', child: Text('Mark expired')),
            const PopupMenuItem(
              value: 'unusable',
              child: Text('Mark unusable'),
            ),
          ],
          if (onRestore != null)
            const PopupMenuItem(value: 'restore', child: Text('Restore')),
          const PopupMenuItem(value: 'remove', child: Text('Remove batch')),
        ],
      ),
    );
  }
}

class _AddBatchDialog extends StatefulWidget {
  const _AddBatchDialog({required this.repo, required this.item});

  final InventoryRepository repo;
  final MenuItem item;

  @override
  State<_AddBatchDialog> createState() => _AddBatchDialogState();
}

class _AddBatchDialogState extends State<_AddBatchDialog> {
  final _amount = TextEditingController();
  late DateTime _received = InventoryRepository.today();
  DateTime? _replaceBy;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _pick({required bool received}) async {
    final initial = received ? _received : (_replaceBy ?? _received);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked == null) return;
    setState(() {
      if (received) {
        _received = picked;
      } else {
        _replaceBy = picked;
      }
    });
  }

  Future<void> _save() async {
    final q = double.tryParse(_amount.text.trim());
    if (q == null) {
      setState(() => _error = 'Enter a quantity.');
      return;
    }
    final replaceBy = _replaceBy;
    if (replaceBy == null) {
      setState(() => _error = 'Choose a replace-by date.');
      return;
    }
    try {
      await widget.repo.addBatch(
        productId: widget.item.id,
        quantity: q,
        receivedOn: _received,
        replaceBy: replaceBy,
      );
      if (mounted) Navigator.pop(context, true);
    } on InventoryException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final replaceBy = _replaceBy;
    return AlertDialog(
      title: Text('Add batch · ${widget.item.name}'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Quantity',
                suffixText: widget.item.unit,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => _pick(received: true),
              icon: const Icon(Icons.event),
              label: Text('Received: ${_date(_received)}'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => _pick(received: false),
              icon: const Icon(Icons.event_busy),
              label: Text(
                replaceBy == null
                    ? 'Replace by: choose date'
                    : 'Replace by: ${_date(replaceBy)}',
              ),
            ),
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
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save batch')),
      ],
    );
  }
}
