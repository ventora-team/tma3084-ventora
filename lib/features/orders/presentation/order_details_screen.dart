import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/supabase_order_store.dart';
import '../domain/order.dart';

class OrderDetailsScreen extends StatefulWidget {
  const OrderDetailsScreen({super.key, required this.order, this.store});

  final Order order;

  /// Optional, for tests. Defaults to the Supabase-backed store.
  final SupabaseOrderStore? store;

  @override
  State<OrderDetailsScreen> createState() => _OrderDetailsScreenState();
}

class _OrderDetailsScreenState extends State<OrderDetailsScreen> {
  Order get o => widget.order;

  SupabaseOrderStore get _store => widget.store ?? SupabaseOrderStore();

  bool _busy = false;

  OrderStatus? get _next {
    final i = OrderStatus.values.indexOf(o.status);
    return i < OrderStatus.values.length - 1 ? OrderStatus.values[i + 1] : null;
  }

  /// Saves a status change to the database (FR-04). The screen only changes
  /// after the database accepts it; rule errors from the server are shown.
  Future<void> _move(OrderStatus target) async {
    final id = o.dbId;
    if (id == null) {
      _show('This order is not linked to the database.');
      return;
    }
    setState(() => _busy = true);
    try {
      await _store.setOrderStatus(
        orderId: id,
        toStatus: SupabaseOrderStore.statusToDb(target),
      );
      if (!mounted) return;
      setState(() {
        o.status = target;
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _show(_errorText(e));
    }
  }

  /// Cancel needs a reason (FR-04 rule 7). The server forfeits the deposit.
  Future<void> _cancel() async {
    final id = o.dbId;
    if (id == null) {
      _show('This order is not linked to the database.');
      return;
    }
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) {
        final controller = TextEditingController();
        return AlertDialog(
          title: const Text('Cancel this order?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'The deposit is forfeited. No message is sent to the customer.',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Reason'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Back'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, controller.text.trim()),
              child: const Text('Cancel order'),
            ),
          ],
        );
      },
    );
    if (reason == null) return;
    if (reason.isEmpty) {
      _show('A reason is needed to cancel an order.');
      return;
    }

    setState(() => _busy = true);
    try {
      await _store.setOrderStatus(
        orderId: id,
        toStatus: 'cancelled',
        note: reason,
      );
      if (!mounted) return;
      // A cancelled order leaves the list, so return to it.
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _show(_errorText(e));
    }
  }

  String _errorText(Object e) => e is PostgrestException
      ? e.message
      : 'Could not update the order. Check the connection and try again.';

  void _show(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  String _money(double v) => 'RM ${v.toStringAsFixed(2)}';

  String get _readyMessage {
    final p = o.pickupDate;
    return 'Hi ${o.customer}, your order ${o.id} is ready for collection on '
        '${p.day}/${p.month}/${p.year}. Balance due: ${_money(o.balance)}. '
        'Thank you for choosing Mawar Cake House.';
  }

  Future<void> _copyReady() async {
    await Clipboard.setData(ClipboardData(text: _readyMessage));
    if (!mounted) return;
    _show('Copied. Paste it into WhatsApp.');
  }

  @override
  Widget build(BuildContext context) {
    final p = o.pickupDate;
    final theme = Theme.of(context);
    final next = _next;
    final isCollected = o.status == OrderStatus.collected;

    return Scaffold(
      appBar: AppBar(title: Text(o.id)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(o.customer, style: theme.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            '${o.channel} · ${o.size} · Pickup ${p.day}/${p.month}/${p.year}',
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  _row('Total', _money(o.total)),
                  _row('Deposit (30%)', _money(o.deposit)),
                  _row('Balance', _money(o.balance)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              title: const Text('Allergy'),
              subtitle: Text(
                o.allergens.isEmpty ? 'Not answered' : o.allergens.join(', '),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text('Status', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          for (final s in OrderStatus.values)
            ListTile(
              dense: true,
              leading: Icon(
                s == o.status
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
              ),
              title: Text(
                s.label,
                style: TextStyle(
                  fontWeight: s == o.status
                      ? FontWeight.bold
                      : FontWeight.normal,
                ),
              ),
            ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: (next == null || _busy) ? null : () => _move(next),
            child: Text(next == null ? 'Collected' : 'Move to: ${next.label}'),
          ),
          if (o.status == OrderStatus.ready) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _copyReady,
              icon: const Icon(Icons.copy),
              label: const Text('Copy ready message for WhatsApp'),
            ),
          ],
          if (isCollected) ...[
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _busy ? null : () => _move(OrderStatus.ready),
              child: const Text('Reopen to Ready'),
            ),
          ] else ...[
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _busy ? null : _cancel,
              child: const Text('Cancel order'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _row(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [Text(label), Text(value)],
    ),
  );
}
