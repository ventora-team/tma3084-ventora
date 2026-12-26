import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/supabase_order_store.dart';
import '../domain/money.dart';
import '../domain/order.dart';
import '../../receipts/receipt_data.dart';
import 'new_order_screen.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import '../../receipts/receipt_pdf.dart';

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

  /// The items on this order, loaded once from the database (empty if unavailable).
  late final Future<List<ReceiptLine>> _itemsFuture = _loadItems();

  Future<List<ReceiptLine>> _loadItems() async {
    final id = o.dbId;
    if (id == null) return const [];
    try {
      return (await _store.fetchReceipt(id)).lines;
    } catch (_) {
      return const [];
    }
  }

  OrderStatus? get _next {
    final i = OrderStatus.values.indexOf(o.status);
    return i < OrderStatus.values.length - 1 ? OrderStatus.values[i + 1] : null;
  }

  Future<Uint8List?> _receiptBytes() async {
    final id = o.dbId;
    if (id == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This order is not saved yet.')),
      );
      return null;
    }
    try {
      return await buildReceiptPdf(await _store.fetchReceipt(id));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not make the receipt: $e')),
        );
      }
      return null;
    }
  }

  /// Writes the receipt PDF into [dir] and returns the file path.
  Future<String> _writeReceipt(Uint8List bytes, Directory dir) async {
    await dir.create(recursive: true);
    final file = File('${dir.path}${Platform.pathSeparator}$_receiptName');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  /// Opens the receipt in the PDF viewer on this device, where staff can print it.
  Future<void> _previewReceipt() async {
    final bytes = await _receiptBytes();
    if (bytes == null) return;
    final path = await _writeReceipt(bytes, await getTemporaryDirectory());
    await OpenFilex.open(path);
  }

  /// Saves the receipt PDF to Downloads on Windows, or app storage on Android.
  Future<void> _downloadReceipt() async {
    final bytes = await _receiptBytes();
    if (bytes == null) return;
    final dir = Platform.isWindows
        ? Directory('${Platform.environment['USERPROFILE']}\\Downloads')
        : (await getExternalStorageDirectory() ??
              await getApplicationDocumentsDirectory());
    final path = await _writeReceipt(bytes, dir);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Receipt saved: $path')),
    );
  }

  String get _receiptName => 'receipt-${o.dbId ?? o.id}.pdf';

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

  /// Records a deposit (30%) or the rest of the payment (FR-05). The server
  /// checks the amounts and the order state; its message is shown if refused.
  Future<void> _recordPayment() async {
    final id = o.dbId;
    if (id == null) {
      _show('This order is not linked to the database.');
      return;
    }
    final choice = await showDialog<({String mode, String method})>(
      context: context,
      builder: (ctx) {
        var mode = 'deposit';
        var method = 'cash';
        return StatefulBuilder(
          builder: (ctx, setDialog) => AlertDialog(
            title: const Text('Record payment'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: mode,
                  decoration: const InputDecoration(labelText: 'Payment'),
                  items: const [
                    DropdownMenuItem(
                      value: 'deposit',
                      child: Text('Deposit 30%'),
                    ),
                    DropdownMenuItem(
                      value: 'full',
                      child: Text('Pay the rest / in full'),
                    ),
                  ],
                  onChanged: (v) => setDialog(() => mode = v ?? mode),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: method,
                  decoration: const InputDecoration(labelText: 'Method'),
                  items: [
                    for (final e in kPayMethods.entries)
                      DropdownMenuItem(value: e.key, child: Text(e.value)),
                  ],
                  onChanged: (v) => setDialog(() => method = v ?? method),
                ),
                const SizedBox(height: 12),
                const Text('Non-cash payments wait for staff to verify them.'),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Back'),
              ),
              FilledButton(
                onPressed: () =>
                    Navigator.pop(ctx, (mode: mode, method: method)),
                child: const Text('Record'),
              ),
            ],
          ),
        );
      },
    );
    if (choice == null) return;

    setState(() => _busy = true);
    try {
      await _store.recordPayment(
        orderId: id,
        mode: choice.mode,
        method: choice.method,
      );
      if (!mounted) return;
      // The first payment moves the order to Confirmed in the database, so
      // the screen must follow it, or the next step would be rejected.
      setState(() {
        if (o.status == OrderStatus.received) {
          o.status = OrderStatus.depositPaid;
        }
        _busy = false;
      });
      _show('Payment recorded.');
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
          Text('Items', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          FutureBuilder<List<ReceiptLine>>(
            future: _itemsFuture,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const LinearProgressIndicator();
              }
              final items = snap.data ?? const <ReceiptLine>[];
              if (items.isEmpty) return const Text('No items found.');
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      for (final i in items)
                        _row(
                          '${i.name} (${i.size}) x${i.quantity}',
                          formatRinggit(i.lineTotalSen),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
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
          Text('Receipt', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _previewReceipt,
                  icon: const Icon(Icons.receipt_long),
                  label: const Text('Preview receipt'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _downloadReceipt,
                  icon: const Icon(Icons.download),
                  label: const Text('Download PDF'),
                ),
              ),
            ],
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
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _busy ? null : _recordPayment,
            icon: const Icon(Icons.payments_outlined),
            label: const Text('Record payment'),
          ),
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
