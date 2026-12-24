import 'package:material_ui/material_ui.dart';

import 'package:mawar_cake_house/core/widgets/paper_card.dart';
import 'package:mawar_cake_house/features/orders/data/order_store.dart';
import 'package:mawar_cake_house/features/orders/presentation/order_widgets.dart';

import '../domain/money.dart';
import '../domain/order.dart';
import '../domain/order_rules.dart';

// Allergy options from the design. Mandatory before saving (FR-03).
const kAllergens = ['None', 'Nuts', 'Dairy', 'Eggs', 'Gluten', 'Other'];

/// Pops with the new order number once the order is saved.
class NewOrderScreen extends StatefulWidget {
  const NewOrderScreen({super.key, this.store});

  final OrderStore? store;

  @override
  State<NewOrderScreen> createState() => _NewOrderScreenState();
}

class _NewOrderScreenState extends State<NewOrderScreen> {
  late final OrderStore _store = widget.store ?? SupabaseOrderStore();

  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _design = TextEditingController();
  final _message = TextEditingController();
  final _quantity = TextEditingController(text: '1');
  final _other = TextEditingController();

  final Set<String> _allergens = {};

  List<OrderProduct> _products = const [];
  OrderProduct? _product;
  ProductSize? _size;
  DateTime? _date;
  TimeOfDay? _time;

  String _channel = 'whatsapp';
  String? _loadError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    try {
      final products = await _store.fetchProducts();

      if (!mounted) return;

      setState(() {
        _products = products;
        _loadError = products.isEmpty
            ? 'No available products with a price. Add one in Menu first.'
            : null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadError = orderErrorText(e));
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _design, _message, _quantity, _other]) {
      c.dispose();
    }

    super.dispose();
  }

  int get _quantityValue => int.tryParse(_quantity.text.trim()) ?? 0;

  DateTime? get _pickup => _date == null || _time == null
      ? null
      : DateTime(
          _date!.year,
          _date!.month,
          _date!.day,
          _time!.hour,
          _time!.minute,
        );

  /// The first thing still missing, or null when the order can be saved.
  String? get _problem {
    if (!allergyAnswered(_allergens, _other.text)) {
      return 'Choose None or at least one allergy.';
    }

    if (_product == null || _size == null) {
      return 'Choose a flavour and size.';
    }

    if (_quantityValue <= 0) {
      return 'Enter a quantity above zero.';
    }

    final pickup = _pickup;

    if (pickup == null) {
      return 'Choose the collection date and time.';
    }

    if (!withinOperatingHours(pickup)) {
      return 'Pickup must be between 9:00 AM and 10:00 PM.';
    }

    final now = DateTime.now();

    if (pickup.isBefore(now)) {
      return 'Collection time cannot be in the past.';
    }

    if (_size!.priceSen <= 0) {
      return 'The selected size must have a valid price.';
    }

    return customerProblem(
      channel: _channel,
      name: _name.text,
      phone: _phone.text,
      pickupAt: pickup,
      now: now,
    );
  }

  void _toggleAllergen(String allergen, bool selected) {
    setState(() {
      // "None" is exclusive: choosing it clears the other options.
      if (allergen == 'None') {
        _allergens.clear();

        if (selected) {
          _allergens.add('None');
        }
      } else {
        _allergens.remove('None');

        if (selected) {
          _allergens.add(allergen);
        } else {
          _allergens.remove(allergen);
        }
      }
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? today,
      firstDate: today,
      lastDate: DateTime(now.year + 2),
    );

    if (picked != null) {
      setState(() => _date = picked);
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time ?? const TimeOfDay(hour: 12, minute: 0),
    );

    if (picked != null) {
      setState(() => _time = picked);
    }
  }

  Future<void> _save() async {
    final problem = _problem;

    if (problem != null || _saving) return;

    setState(() => _saving = true);

    try {
      final number = await _store.createOrder(
        NewOrder(
          customerName: _name.text.trim(),
          customerPhone: _phone.text.trim(),
          channel: _channel,
          pickupAt: _pickup!,
          allergies: _allergens
              .map((a) => a == 'Other' ? 'Other: ${_other.text.trim()}' : a)
              .join(', '),
          productId: _product!.id,
          sizeId: _size!.id,
          quantity: _quantityValue,
          design: _design.text.trim(),
          cakeMessage: _message.text.trim(),

          // Temporary compatibility with the existing NewOrder model.
          // The order-only Supabase RPC does not use this value.
          paymentMethod: 'cash',
        ),
      );

      if (!mounted) return;

      Navigator.of(context).pop(number);
    } catch (e) {
      if (!mounted) return;

      setState(() => _saving = false);

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(orderErrorText(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final problem = _problem;

    final subtotal = (_size?.priceSen ?? 0) * _quantityValue;

    final totals = subtotal > 0
        ? OrderTotals.calculate(subtotalSen: subtotal)
        : null;

    return Scaffold(
      appBar: AppBar(title: const Text('New order')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _section(
                  'Allergies · ask first',
                  _allergyFields(),
                  color: const Color(0xFFF8E4E9),
                  borderColor: const Color(0xFFD27A8E),
                ),
                _section('01 Customer details', _customerFields()),
                _section('02 Order specification', _orderFields()),
                if (totals != null)
                  _section('03 Order total', [
                    AmountRow('Subtotal', formatRinggit(subtotal)),
                    AmountRow(
                      'SST (${totals.sstPercent}%)',
                      formatRinggit(totals.sstSen),
                    ),
                    AmountRow('Total', formatRinggit(totals.grandTotalSen)),
                  ]),
                if (problem != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(problem, textAlign: TextAlign.center),
                  ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: problem == null && !_saving ? _save : null,
                  child: Text(_saving ? 'Saving...' : 'Save order'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _section(
    String title,
    List<Widget> children, {
    Color color = const Color(0xFFFBF7F2),
    Color borderColor = Colors.transparent,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: PaperCard(
      color: color,
      borderColor: borderColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
          for (final child in children) ...[const SizedBox(height: 8), child],
        ],
      ),
    ),
  );

  Widget _text(
    TextEditingController controller,
    String label, {
    TextInputType? keyboard,
  }) => TextField(
    controller: controller,
    keyboardType: keyboard,
    decoration: InputDecoration(labelText: label),
    onChanged: (_) => setState(() {}),
  );

  Widget _dropdown(
    String label,
    String value,
    Map<String, String> options,
    void Function(String) onPick,
  ) => DropdownButtonFormField<String>(
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final option in options.entries)
        DropdownMenuItem(value: option.key, child: Text(option.value)),
    ],
    onChanged: (value) {
      if (value != null) {
        setState(() => onPick(value));
      }
    },
  );

  List<Widget> _allergyFields() => [
    Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final allergen in kAllergens)
          FilterChip(
            label: Text(allergen),
            selected: _allergens.contains(allergen),
            onSelected: (selected) => _toggleAllergen(allergen, selected),
          ),
      ],
    ),
    if (_allergens.contains('Other'))
      _text(_other, 'Describe the other allergy'),
  ];

  List<Widget> _customerFields() => [
    _text(_name, 'Customer name'),
    _text(_phone, 'Phone number', keyboard: TextInputType.phone),
    _dropdown('Channel', _channel, kChannels, (value) => _channel = value),
  ];

  List<Widget> _orderFields() => [
    if (_loadError != null) ...[
      Text(_loadError!),
      TextButton(onPressed: _loadProducts, child: const Text('Retry')),
    ],
    DropdownButtonFormField<OrderProduct>(
      initialValue: _product,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Flavour'),
      items: [
        for (final product in _products)
          DropdownMenuItem(value: product, child: Text(product.name)),
      ],
      onChanged: (product) {
        setState(() {
          _product = product;
          _size = product?.sizes.first;
        });
      },
    ),
    DropdownButtonFormField<ProductSize>(
      key: ValueKey(_product?.id),
      initialValue: _size,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Size'),
      items: [
        for (final size in _product?.sizes ?? const <ProductSize>[])
          DropdownMenuItem(
            value: size,
            child: Text('${size.label} · ${formatRinggit(size.priceSen)}'),
          ),
      ],
      onChanged: (size) => setState(() => _size = size),
    ),
    _text(_quantity, 'Quantity', keyboard: TextInputType.number),
    _text(_design, 'Design note'),
    _text(_message, 'Cake message'),
    OutlinedButton(
      onPressed: _pickDate,
      child: Text(
        _date == null
            ? 'Choose collection date'
            : 'Collection ${formatDate(_date!)}',
      ),
    ),
    OutlinedButton(
      onPressed: _pickTime,
      child: Text(
        _time == null
            ? 'Choose collection time'
            : 'Time ${formatTime(_time!.hour, _time!.minute)}',
      ),
    ),
  ];
}
