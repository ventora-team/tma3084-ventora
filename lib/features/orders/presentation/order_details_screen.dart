import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../core/widgets/paper_card.dart';
import '../data/order_store.dart';
import '../domain/money.dart';
import '../domain/order.dart';
import 'order_widgets.dart';

class OrderDetailsScreen extends StatefulWidget {
  const OrderDetailsScreen({
    super.key,
    required this.store,
    required this.order,
  });

  final OrderStore store;
  final Order order;

  @override
  State<OrderDetailsScreen> createState() => _OrderDetailsScreenState();
}

class _OrderDetailsScreenState extends State<OrderDetailsScreen> {
  late Order o = widget.order;
  String _method = 'cash';
  bool _busy = false;

  void _say(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _run(Future<void> Function() change) async {
    setState(() => _busy = true);
    try {
      await change();
      final orders = await widget.store.fetchOrders();
      if (!mounted) return;
      o = orders.firstWhere((x) => x.id == o.id, orElse: () => o);
    } catch (e) {
      if (!mounted) return;
      _say(orderErrorText(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _advance(OrderStatus next) async {
    if (next == OrderStatus.completed) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Confirm customer pickup?'),
          content: const Text(
            'Only complete this order after the customer has collected '
            'the cake and the payment requirements have been met.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Not yet'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Confirm pickup'),
            ),
          ],
        ),
      );

      if (confirmed != true || !mounted) return;
    }

    await _run(() => widget.store.setStatus(o.id, next));
  }

  Future<void> _cancel() async {
    final reason = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel this order?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('A recorded deposit is kept by the shop.'),
            TextField(
              controller: reason,
              decoration: const InputDecoration(labelText: 'Reason'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep order'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cancel order'),
          ),
        ],
      ),
    );

    if (ok != true) return;

    await _run(
      () => widget.store.setStatus(
        o.id,
        OrderStatus.cancelled,
        note: reason.text.trim(),
      ),
    );

    reason.dispose();
  }

  Future<void> _copyReady() async {
    await Clipboard.setData(ClipboardData(text: o.readyMessage));
    if (!mounted) return;
    _say('Copied. Paste it into WhatsApp.');
  }

  @override
  Widget build(BuildContext context) {
    final next = o.status.next;
    final block = o.blockReason;
    final finished =
        o.status == OrderStatus.completed || o.status == OrderStatus.cancelled;

    return Scaffold(
      appBar: AppBar(title: Text(o.number)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _summary(),
              const SizedBox(height: 12),
              _progress(),
              const SizedBox(height: 12),
              _payment(),
              const SizedBox(height: 16),
              if (next != null) ...[
                if (block != null) Text(block, textAlign: TextAlign.center),
                FilledButton(
                  onPressed: _busy || block != null
                      ? null
                      : () => _advance(next),
                  child: Text(
                    next == OrderStatus.completed
                        ? 'Confirm pickup & complete order'
                        : 'Set status: ${next.label}',
                  ),
                ),
              ],
              if (o.status == OrderStatus.ready) ...[
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: _copyReady,
                  child: const Text('Copy ready message for WhatsApp'),
                ),
              ],
              if (finished) ...[
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () => _run(() => widget.store.reopen(o.id)),
                  child: const Text('Reopen order'),
                ),
              ],
              if (!finished)
                TextButton(
                  onPressed: _busy ? null : _cancel,
                  child: const Text('Cancel order'),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _summary() => PaperCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          o.title,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: StatusPill(status: o.status),
        ),
        Text('${o.customer} ${o.customerPhone}'.trim()),
        Text(kChannels[o.channel] ?? o.channel),
        Text(
          'Collection ${formatDate(o.pickupAt)} '
          '${formatTime(o.pickupAt.hour, o.pickupAt.minute)}',
        ),
        for (final l in o.lines) ...[
          Text('Quantity: ${l.quantity} (${l.product}, ${l.size})'),
          if (l.design.isNotEmpty) Text('Design: ${l.design}'),
          if (l.cakeMessage.isNotEmpty) Text('Message: ${l.cakeMessage}'),
        ],
        Text('Allergies: ${o.allergies.isEmpty ? '-' : o.allergies}'),
      ],
    ),
  );

  Widget _progress() => PaperCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Order progress'),
        const SizedBox(height: 8),
        if (o.status == OrderStatus.cancelled)
          const Text('This order was cancelled.')
        else
          OrderSteps(status: o.status),
      ],
    ),
  );

  Widget _payment() => PaperCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Payment',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        if (o.discountSen > 0)
          AmountRow('Voucher', '- ${formatRinggit(o.discountSen)}'),
        AmountRow('SST (${o.sstRate}%)', formatRinggit(o.sstSen)),
        AmountRow('Total', formatRinggit(o.grandTotalSen)),
        for (final p in o.payments) ...[
          AmountRow(
            '${p.stage == 'deposit' ? 'Deposit' : 'Balance payment'} '
                '(${kPaymentMethods[p.method] ?? p.method})',
            '${formatRinggit(p.amountSen)} · '
                '${p.isPending ? 'Pending verification' : p.status}',
          ),
          if (p.isPending && o.status != OrderStatus.cancelled)
            OutlinedButton(
              onPressed: _busy
                  ? null
                  : () => _run(() => widget.store.confirmPayment(p.id)),
              child: Text('Confirm ${p.stage} received'),
            ),
        ],
        const Divider(),
        AmountRow('Balance', formatRinggit(o.balanceSen)),
        if (o.canRecordBalance) ...[
          DropdownButtonFormField<String>(
            initialValue: _method,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Method'),
            items: [
              for (final m in kPaymentMethods.entries)
                DropdownMenuItem(value: m.key, child: Text(m.value)),
            ],
            onChanged: (v) => _method = v ?? _method,
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _busy
                ? null
                : () => _run(() => widget.store.recordBalance(o.id, _method)),
            child: const Text('Record payment'),
          ),
        ],
      ],
    ),
  );
}
