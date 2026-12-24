import 'package:material_ui/material_ui.dart';

import '../../menu/data/menu_repository.dart';
import '../../menu/data/supabase_menu_store.dart';
import '../data/supabase_order_store.dart';
import '../domain/order_rules.dart';

// Channels from the client meeting notes (15 Oct). Grab is stored as 'other'.
const kChannels = ['WhatsApp', 'TikTok', 'Facebook', 'Grab', 'Walk-in'];
// Allergy options from the design. Mandatory before confirming (FR-03).
const kAllergens = ['None', 'Nuts', 'Dairy', 'Eggs', 'Gluten', 'Other'];

String _dbChannel(String label) => switch (label) {
  'WhatsApp' => 'whatsapp',
  'TikTok' => 'tiktok',
  'Facebook' => 'facebook',
  'Walk-in' => 'walk_in',
  _ => 'other',
};

class _OrderLine {
  _OrderLine(this.product, this.quantity);

  MenuItem product;
  int quantity;
}

class NewOrderScreen extends StatefulWidget {
  const NewOrderScreen({super.key});

  @override
  State<NewOrderScreen> createState() => _NewOrderScreenState();
}

class _NewOrderScreenState extends State<NewOrderScreen> {
  final _store = SupabaseOrderStore();
  final _menu = SupabaseMenuStore();
  final _customer = TextEditingController();
  final _phone = TextEditingController();
  final _other = TextEditingController();

  /// Available products that have a standard size price.
  List<MenuItem> _products = const [];
  bool _loadingProducts = true;
  final List<_OrderLine> _lines = [];
  DateTime? _pickup;
  String _channel = kChannels.first;
  final Set<String> _allergens = {};
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  @override
  void dispose() {
    _customer.dispose();
    _phone.dispose();
    _other.dispose();
    super.dispose();
  }

  Future<void> _loadProducts() async {
    try {
      final all = await _menu.fetchAll();
      if (!mounted) return;
      setState(() {
        _products = [
          for (final p in all)
            if (p.available && p.sizeId != null && p.priceSen != null) p,
        ];
        _loadingProducts = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingProducts = false);
    }
  }

  /// Estimate only. The server prices the order and calculates the final total.
  double get _estimate {
    var sen = 0;
    for (final l in _lines) {
      sen += (l.product.priceSen ?? 0) * l.quantity;
    }
    return sen / 100;
  }

  bool get _allergyAnswered => allergyAnswered(_allergens, _other.text);

  bool get _canConfirm =>
      _customer.text.trim().isNotEmpty &&
      _pickup != null &&
      _lines.isNotEmpty &&
      _allergyAnswered;

  void _toggleAllergen(String a, bool on) {
    setState(() {
      if (a == 'None') {
        // "None" is exclusive: choosing it clears the others.
        _allergens.clear();
        if (on) _allergens.add('None');
      } else {
        _allergens.remove('None');
        if (on) {
          _allergens.add(a);
        } else {
          _allergens.remove(a);
        }
      }
    });
  }

  Future<void> _pickDateTime() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _pickup ?? now,
      firstDate: now,
      lastDate: DateTime(now.year + 2),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 10, minute: 0),
    );
    if (time == null || !mounted) return;
    setState(() {
      _pickup = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  void _addLine() {
    if (_products.isEmpty) return;
    setState(() => _lines.add(_OrderLine(_products.first, 1)));
  }

  Future<void> _confirm() async {
    setState(() => _saving = true);
    final allergies = _allergens
        .map((a) => a == 'Other' ? 'Other: ${_other.text.trim()}' : a)
        .join(', ');
    try {
      await _store.createOrder(
        customerName: _customer.text.trim(),
        customerPhone: _phone.text.trim(),
        channel: _dbChannel(_channel),
        pickupAt: _pickup!,
        allergies: allergies,
        items: [
          for (final l in _lines)
            {
              'product_id': int.parse(l.product.id),
              'size_id': l.product.sizeId!,
              'quantity': l.quantity,
            },
        ],
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not save the order: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = _estimate;
    final deposit = depositOf(t);
    final balance = balanceOf(t);
    final theme = Theme.of(context);
    final p = _pickup;

    return Scaffold(
      appBar: AppBar(title: const Text('New order')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _customer,
            decoration: const InputDecoration(labelText: 'Customer name'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'Phone (+60)'),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _channel,
            decoration: const InputDecoration(labelText: 'Channel'),
            items: [
              for (final c in kChannels)
                DropdownMenuItem(value: c, child: Text(c)),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _channel = v);
            },
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _pickDateTime,
            icon: const Icon(Icons.calendar_today),
            label: Text(
              p == null
                  ? 'Choose collection date and time'
                  : 'Collection ${p.day}/${p.month}/${p.year} '
                        '${p.hour.toString().padLeft(2, '0')}:'
                        '${p.minute.toString().padLeft(2, '0')}',
            ),
          ),
          const SizedBox(height: 20),
          Text('Items', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          if (_loadingProducts)
            const Center(child: CircularProgressIndicator())
          else if (_products.isEmpty)
            const Text('No products with a price yet.')
          else ...[
            for (var i = 0; i < _lines.length; i++) _lineRow(i, _lines[i]),
            OutlinedButton.icon(
              onPressed: _addLine,
              icon: const Icon(Icons.add),
              label: const Text('Add item'),
            ),
          ],
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  _sumRow('Estimated total', t),
                  _sumRow('Deposit (30%)', deposit),
                  _sumRow('Balance', balance),
                  const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: Text(
                      'The server calculates the final total when the order is saved.',
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Allergies · ask first (required)',
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final a in kAllergens)
                FilterChip(
                  label: Text(a),
                  selected: _allergens.contains(a),
                  onSelected: (on) => _toggleAllergen(a, on),
                ),
            ],
          ),
          if (_allergens.contains('Other')) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _other,
              decoration: const InputDecoration(
                labelText: 'Describe the other allergy',
              ),
              onChanged: (_) => setState(() {}),
            ),
          ],
          if (!_allergyAnswered)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('Choose None or at least one allergy to continue.'),
            ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _canConfirm && !_saving ? _confirm : null,
            child: const Text('Confirm order'),
          ),
        ],
      ),
    );
  }

  Widget _lineRow(int index, _OrderLine line) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: DropdownButtonFormField<String>(
              initialValue: line.product.id,
              decoration: const InputDecoration(labelText: 'Product'),
              items: [
                for (final p in _products)
                  DropdownMenuItem(
                    value: p.id,
                    child: Text(
                      '${p.name} · RM ${((p.priceSen ?? 0) / 100).toStringAsFixed(2)}',
                    ),
                  ),
              ],
              onChanged: (v) {
                if (v == null) return;
                setState(() {
                  line.product = _products.firstWhere((p) => p.id == v);
                });
              },
            ),
          ),
          IconButton(
            tooltip: 'Less',
            icon: const Icon(Icons.remove),
            onPressed: line.quantity > 1
                ? () => setState(() => line.quantity--)
                : null,
          ),
          Text('${line.quantity}'),
          IconButton(
            tooltip: 'More',
            icon: const Icon(Icons.add),
            onPressed: () => setState(() => line.quantity++),
          ),
          IconButton(
            tooltip: 'Remove item',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => setState(() => _lines.removeAt(index)),
          ),
        ],
      ),
    );
  }

  Widget _sumRow(String label, double value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [Text(label), Text('RM ${value.toStringAsFixed(2)}')],
    ),
  );
}
