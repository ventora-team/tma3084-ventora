import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../menu/data/menu_repository.dart';
import '../../loyalty/malaysian_phone.dart';
import '../../menu/data/supabase_menu_store.dart';
import '../data/supabase_order_store.dart';
import '../domain/money.dart';
import '../domain/order_rules.dart';

// Channels from the client meeting notes (15 Oct). Grab is stored as 'other'.
const kChannels = ['WhatsApp', 'TikTok', 'Facebook', 'Grab', 'Walk-in'];
// Allergy options from the design. Mandatory before confirming (FR-03).
const kAllergens = ['None', 'Nuts', 'Dairy', 'Eggs', 'Gluten', 'Other'];
// Payment methods (SRS FR-05). Cash is confirmed at once; the others wait for verification.
const kPayMethods = {
  'cash': 'Cash',
  'duitnow_qr': 'DuitNow QR',
  'bank_transfer': 'Bank transfer',
  'other': 'Other',
};

String _dbChannel(String label) => switch (label) {
  'WhatsApp' => 'whatsapp',
  'TikTok' => 'tiktok',
  'Facebook' => 'facebook',
  'Walk-in' => 'walk_in',
  _ => 'other',
};

/// One order line: a product, the size chosen, and the number of packs.
class _OrderLine {
  _OrderLine(this.product, this.size, this.quantity);

  MenuItem product;
  ProductSize size;

  /// Packs of this size (count or weight pack, SRS v1.1 FR-06).
  int quantity;
}

/// Sizes a customer can order: active and saved in the database.
List<ProductSize> _orderableSizes(MenuItem p) =>
    [for (final s in p.sizes) if (s.active && s.id != null) s];

class NewOrderScreen extends StatefulWidget {
  const NewOrderScreen({super.key});

  @override
  State<NewOrderScreen> createState() => _NewOrderScreenState();
}

class _NewOrderScreenState extends State<NewOrderScreen> {
  final _store = SupabaseOrderStore();
  late final Future<List<Map<String, dynamic>>> _vouchersFuture = _store
      .fetchActiveVouchers();
  final _menu = SupabaseMenuStore();
  final _customer = TextEditingController();
  final _phone = TextEditingController();
  final _other = TextEditingController();
  Map<String, dynamic>? _voucher;
  final _points = TextEditingController();
  Map<String, dynamic>? _loyalty;
  Timer? _phoneDebounce;

  /// Available products that have at least one orderable size.
  List<MenuItem> _products = const [];
  bool _loadingProducts = true;
  final List<_OrderLine> _lines = [];
  DateTime? _pickup;
  // Opens on Walk-in: collection is now and payment is full by default.
  String _channel = 'Walk-in';
  final Set<String> _allergens = {};

  /// 'none' (not paid yet), 'deposit' (future pickups only) or 'full'.
  String _payMode = 'full';
  String _payMethod = 'cash';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _pickup = DateTime.now();
    _loadProducts();
  }

  @override
  void dispose() {
    _customer.dispose();
    _phone.dispose();
    _phoneDebounce?.cancel();
    _points.dispose();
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
            if (p.available && _orderableSizes(p).isNotEmpty) p,
        ];
        _loadingProducts = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingProducts = false);
    }
  }

  int get _subtotalSen {
    var sen = 0;
    for (final l in _lines) {
      sen += l.size.priceSen * l.quantity;
    }
    return sen;
  }

  /// Voucher discount in sen for the estimate. Only vouchers that cover all
  /// products; the server prices scoped vouchers when the order is saved.
  int get _voucherDiscountSen {
    final v = _voucher;
    if (v == null || v['applies_to_all_products'] != true) return 0;
    final subtotal = _subtotalSen;
    final amount = (v['discount_amount'] as num).toDouble();
    final discount = v['discount_kind'] == 'percent'
        ? roundHalfUp((subtotal * amount).round(), 100)
        : (amount * 100).round();
    return discount > subtotal ? subtotal : discount;
  }

  /// Points typed by staff (FR-09).
  int get _pointsRequested => int.tryParse(_points.text.trim()) ?? 0;

  /// Points the customer has, from the last check (null until checked).
  int? get _pointsBalance => _loyalty?['found'] == true
      ? (_loyalty?['balance'] as num?)?.toInt() ?? 0
      : null;

  /// Points applied: the request, capped at the balance and at 10% of the grand total.
  int get _pointsApplied {
    final t = _totals;
    if (t == null) return 0;
    final cap = t.grandTotalSen ~/ 100;
    final balance = _pointsBalance ?? 0;
    var applied = _pointsRequested;
    if (applied > cap) applied = cap;
    if (applied > balance) applied = balance;
    return applied < 0 ? 0 : applied;
  }

  /// Same rules as the server: net after voucher, SST on net, deposit on grand total.
  /// Null until there is at least one item (OrderTotals needs a subtotal above zero).
  OrderTotals? get _totals => _subtotalSen > 0
      ? OrderTotals.calculate(
          subtotalSen: _subtotalSen,
          voucherDiscountSen: _voucherDiscountSen,
        )
      : null;

  bool get _allergyAnswered => allergyAnswered(_allergens, _other.text);

  bool get _isWalkIn => _channel == 'Walk-in';

  /// A pickup after today needs a phone number (SRS FR-16, DB rule).
  bool get _pickupAfterToday {
    final p = _pickup;
    if (p == null) return false;
    final now = DateTime.now();
    return p.isAfter(DateTime(now.year, now.month, now.day + 1));
  }

  /// A deposit applies only to a pickup after today (SRS FR-05).
  String get _effectivePayMode =>
      (_payMode == 'deposit' && !_pickupAfterToday) ? 'none' : _payMode;

  /// What is still needed before Confirm, or null when the order can be saved.
  /// Walk-in sales need no name, phone or pickup time (SRS FR-16, FR-01).
  String? get _missingInfo {
    if (!_isWalkIn) {
      if (_customer.text.trim().isEmpty) return 'Customer name';
      if (_pickup == null) return 'Collection date and time';
      if (_pickupAfterToday && _phone.text.trim().isEmpty) {
        return 'Phone number (needed for a pickup after today)';
      }
    }
    if (_pointsRequested > 0 && _phone.text.trim().isEmpty) {
      return 'Phone number (needed to use points)';
    }
    if (_pointsRequested > 0 && _pointsBalance == null) {
      return 'Enter a valid Malaysian phone number to use points';
    }
    if (_pointsRequested > 0 && _pointsApplied < 100) {
      return 'At least 100 points can be used for this order';
    }
    if (_lines.isEmpty) return 'At least one item';
    if (!_allergyAnswered) return 'Allergy answer';
    return null;
  }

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

  /// Points customer (FR-09): staff check the +60 phone, then type the points to use.
  Widget _buildPointsField() {
    final l = _loyalty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _points,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Points to use (optional)',
                  helperText: _pointsRequested > _pointsApplied
                      ? 'Only $_pointsApplied points can be used '
                            '(balance or 10% limit).'
                      : null,
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              onPressed: _pointsBalance == null
                  ? null
                  : () => setState(() => _points.text = '$_pointsBalance'),
              child: const Text('Use all points'),
            ),
          ],
        ),
        if (l != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_loyaltySummary(l)),
          ),
      ],
    );
  }

  /// Looks up points by itself once the phone is a valid Malaysian mobile (after a short pause).
  void _onPhoneChanged() {
    setState(() {});
    _phoneDebounce?.cancel();
    final phone = canonicalMalaysianPhone(_phone.text);
    if (phone == null) {
      setState(() => _loyalty = null);
      return;
    }
    _phoneDebounce = Timer(
      const Duration(milliseconds: 500),
      () => _lookupPoints(phone),
    );
  }

  Future<void> _lookupPoints(String phone) async {
    try {
      final result = await _store.lookupPoints(phone);
      // Ignore the answer if the phone number changed while it was loading.
      if (!mounted || canonicalMalaysianPhone(_phone.text) != phone) return;
      setState(() => _loyalty = result);
    } catch (_) {
      if (!mounted) return;
      setState(() => _loyalty = null);
    }
  }

  String _loyaltySummary(Map<String, dynamic> l) {
    if (l['found'] != true) {
      return 'No order on record for this phone number, so points cannot be used.';
    }
    final name = (l['name'] as String?) ?? '';
    final balance = (l['balance'] as num?)?.toInt() ?? 0;
    final canRedeem = l['can_redeem'] == true;
    return '${name.isEmpty ? 'Customer' : name} · $balance points · '
        '${canRedeem ? 'can use points' : 'needs at least 100 points to use'}';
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
      initialTime: TimeOfDay.fromDateTime(_pickup ?? DateTime.now()),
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
      // A deposit needs a pickup after today; otherwise drop it.
      if (!_pickupAfterToday && _payMode == 'deposit') _payMode = 'none';
    });
  }

  void _addLine() {
    if (_products.isEmpty) return;
    final first = _products.first;
    setState(
      () => _lines.add(_OrderLine(first, _orderableSizes(first).first, 1)),
    );
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  /// Walk-in paid in cash in full: one tap completes the sale (see create_walk_in_sale).
  bool get _isQuickSale =>
      _isWalkIn && _effectivePayMode == 'full' && _payMethod == 'cash';

  String get _allergiesText => _allergens
      .map((a) => a == 'Other' ? 'Other: ${_other.text.trim()}' : a)
      .join(', ');

  Future<void> _confirmQuickSale() async {
    setState(() => _saving = true);
    try {
      await _store.createWalkInSale(
        customerName: _customer.text.trim(),
        customerPhone: _phone.text.trim(),
        allergies: _allergiesText,
        voucherId: _voucher?['id'] as int?,
        points: _pointsApplied,
        items: [
          for (final l in _lines)
            {
              'product_id': int.parse(l.product.id),
              'size_id': l.size.id!,
              'quantity': l.quantity,
            },
        ],
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _snack('Could not complete the sale: $e');
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  Future<void> _confirm() async {
    if (_isQuickSale) return _confirmQuickSale();
    setState(() => _saving = true);
    final allergies = _allergens
        .map((a) => a == 'Other' ? 'Other: ${_other.text.trim()}' : a)
        .join(', ');

    int? orderId;
    try {
      orderId = await _store.createOrder(
        customerName: _customer.text.trim(),
        voucherId: _voucher?['id'] as int?,
        customerPhone: _phone.text.trim(),
        channel: _dbChannel(_channel),
        points: _pointsApplied,
        // Walk-in with no pickup time: the server uses now.
        pickupAt: _pickup,
        allergies: allergies,
        items: [
          for (final l in _lines)
            {
              'product_id': int.parse(l.product.id),
              'size_id': l.size.id!,
              'quantity': l.quantity,
            },
        ],
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _snack('Could not save the order: $e');
      return;
    }

    final mode = _effectivePayMode;
    if (mode != 'none') {
      try {
        await _store.recordPayment(
          orderId: orderId,
          mode: mode,
          method: _payMethod,
        );
      } catch (e) {
        // The order is saved. Staff can record the payment from the order later.
        if (mounted) {
          _snack('Order saved, but the payment was not recorded: $e');
        }
      }
    }

    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final totals = _totals;
    final theme = Theme.of(context);
    final p = _pickup;
    final missing = _missingInfo;
    final mode = _effectivePayMode;

    return Scaffold(
      appBar: AppBar(title: const Text('New order')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _customer,
            decoration: InputDecoration(
              labelText: _isWalkIn
                  ? 'Customer name (optional)'
                  : 'Customer name',
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              labelText: _isWalkIn ? 'Phone (+60, optional)' : 'Phone (+60)',
            ),
            onChanged: (_) => _onPhoneChanged(),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _channel,
            decoration: const InputDecoration(labelText: 'Channel'),
            items: [
              for (final c in kChannels)
                DropdownMenuItem(value: c, child: Text(c)),
            ],
            onChanged: (v) {
              if (v == null) return;
              setState(() {
                final wasWalkIn = _isWalkIn;
                _channel = v;
                // Walk-in: collection defaults to now, so staff need not set it.
                if (_isWalkIn) {
                  _pickup = DateTime.now();
                  // Walk-in sales are paid at the counter, so default to full payment.
                  _payMode = 'full';
                } else if (wasWalkIn) {
                  _pickup = null;
                  _payMode = 'none';
                }
              });
            },
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _pickDateTime,
            icon: const Icon(Icons.calendar_today),
            label: Text(
              p == null
                  ? (_isWalkIn
                        ? 'Collection time (optional: now)'
                        : 'Choose collection date and time')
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
            if (_lines.isEmpty)
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text('No items yet.'),
              ),
            for (var i = 0; i < _lines.length; i++) _lineRow(i, _lines[i]),
            OutlinedButton.icon(
              onPressed: _addLine,
              icon: const Icon(Icons.add),
              label: const Text('Add item'),
            ),
          ],
          const SizedBox(height: 12),
          _buildVoucherField(),
          const SizedBox(height: 16),
          _buildPointsField(),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _sumRow('Subtotal', totals?.subtotalSen),
                  if (_voucherDiscountSen > 0)
                    _sumRow('Less voucher', _voucherDiscountSen),
                  _sumRow('SST (${totals?.sstPercent ?? 6}%)', totals?.sstSen),
                  const Divider(height: 20),
                  _sumRow('Grand total', totals?.grandTotalSen, bold: true),
                  if (_pointsApplied > 0) ...[
                    _sumRow(
                      'Points used ($_pointsApplied pts)',
                      _pointsApplied * 10,
                    ),
                    _sumRow(
                      'To pay',
                      totals == null
                          ? null
                          : totals.grandTotalSen - _pointsApplied * 10,
                    ),
                  ],
                  if (mode == 'deposit') ...[
                    const SizedBox(height: 8),
                    _sumRow('Deposit (30%)', totals?.depositSen),
                    _sumRow(
                      'Balance',
                      totals == null
                          ? null
                          : totals.grandTotalSen -
                                totals.depositSen -
                                _pointsApplied * 10,
                    ),
                  ],
                  const SizedBox(height: 8),
                  const Text(
                    'Estimate. The server calculates the final total when the order is saved.',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text('Payment', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: mode,
            decoration: const InputDecoration(labelText: 'Payment now'),
            items: [
              const DropdownMenuItem(
                value: 'none',
                child: Text('Not paid yet (stays Pending Confirmation)'),
              ),
              if (_pickupAfterToday)
                const DropdownMenuItem(
                  value: 'deposit',
                  child: Text('Deposit 30%'),
                ),
              const DropdownMenuItem(value: 'full', child: Text('Pay in full')),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _payMode = v);
            },
          ),
          if (mode != 'none') ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _payMethod,
              decoration: const InputDecoration(labelText: 'Method'),
              items: [
                for (final e in kPayMethods.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _payMethod = v);
              },
            ),
            if (_payMethod != 'cash')
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Non-cash payments wait for staff to verify them in the bank or merchant app.',
                ),
              ),
          ],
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
          const SizedBox(height: 24),
          if (missing != null && !_saving)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text('Still needed: $missing'),
            ),
          FilledButton(
            onPressed: missing == null && !_saving ? _confirm : null,
            child: Text(_isQuickSale ? 'Confirm and collect' : 'Confirm order'),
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
            child: Column(
              children: [
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: line.product.id,
                  decoration: const InputDecoration(labelText: 'Product'),
                  items: [
                    for (final p in _products)
                      DropdownMenuItem(value: p.id, child: Text(p.name)),
                  ],
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() {
                      final p = _products.firstWhere((p) => p.id == v);
                      line.product = p;
                      line.size = _orderableSizes(p).first;
                    });
                  },
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  key: ValueKey('size-${line.product.id}'),
                  isExpanded: true,
                  initialValue: line.size.id,
                  decoration: const InputDecoration(labelText: 'Size'),
                  items: [
                    for (final s in _orderableSizes(line.product))
                      DropdownMenuItem(
                        value: s.id,
                        child: Text(
                          '${s.label} · RM ${formatPriceSen(s.priceSen)}',
                        ),
                      ),
                  ],
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() {
                      line.size = _orderableSizes(
                        line.product,
                      ).firstWhere((s) => s.id == v);
                    });
                  },
                ),
              ],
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

  /// Shows "—" when there is no value yet.
  Widget _buildVoucherField() {
    final v = _voucher;
    final scoped = v != null && v['applies_to_all_products'] != true;
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _vouchersFuture,
      builder: (context, snapshot) {
        final vouchers = snapshot.data ?? const <Map<String, dynamic>>[];
        return Padding(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DropdownButtonFormField<int?>(
                initialValue: v?['id'] as int?,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Voucher',
                  helperText:
                      snapshot.connectionState == ConnectionState.waiting
                      ? 'Loading vouchers…'
                      : null,
                ),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('No voucher'),
                  ),
                  for (final item in vouchers)
                    DropdownMenuItem<int?>(
                      value: item['id'] as int,
                      child: Text(
                        _voucherLabel(item),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (id) => setState(() {
                  _voucher = id == null
                      ? null
                      : vouchers.firstWhere((item) => item['id'] == id);
                }),
              ),
              if (v != null && !scoped) Text('Voucher ${v['code']} applied.'),
              if (scoped)
                Text(
                  'Voucher ${v['code']} applies to selected items. '
                  'The discount is checked when the order is saved.',
                ),
            ],
          ),
        );
      },
    );
  }

  String _voucherLabel(Map<String, dynamic> v) {
    final amount = (v['discount_amount'] as num).toDouble();
    final value = v['discount_kind'] == 'percent'
        ? '${amount.toStringAsFixed(amount % 1 == 0 ? 0 : 1)}% off'
        : 'RM ${amount.toStringAsFixed(2)} off';
    final scope = v['applies_to_all_products'] == true
        ? 'all products'
        : 'selected items';
    return '${v['code']} · $value · $scope';
  }

  /// One summary line. [sen] is in sen; null shows a dash until items are added.
  Widget _sumRow(String label, int? sen, {bool bold = false}) {
    final style = bold ? const TextStyle(fontWeight: FontWeight.bold) : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: style),
          Text(sen == null ? '—' : formatRinggit(sen), style: style),
        ],
      ),
    );
  }
}
