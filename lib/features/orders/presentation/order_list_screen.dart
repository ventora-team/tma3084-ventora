import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/paper_card.dart';
import '../../../core/widgets/segment_bar.dart';
import '../data/order_store.dart';
import '../domain/money.dart';
import '../domain/order.dart';
import 'new_order_screen.dart';
import 'order_details_screen.dart';
import 'order_widgets.dart';

class OrderListScreen extends StatefulWidget {
  const OrderListScreen({super.key, this.store});

  final OrderStore? store;

  @override
  State<OrderListScreen> createState() => _OrderListScreenState();
}

class _OrderListScreenState extends State<OrderListScreen> {
  late final OrderStore _store = widget.store ?? SupabaseOrderStore();
  List<Order> _orders = const [];
  OrderStatus? _filter;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final orders = await _store.fetchOrders();
      if (!mounted) return;
      setState(() {
        _orders = orders;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = orderErrorText(e);
        _loading = false;
      });
    }
  }

  Future<void> _openNewOrder() async {
    final number = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => NewOrderScreen(store: _store)),
    );
    if (number == null || !mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('Order $number saved.')));
    await _load();
  }

  Future<void> _openDetails(Order order) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => OrderDetailsScreen(store: _store, order: order),
      ),
    );
    if (mounted) await _load();
  }

  Future<void> _advance(Order order) async {
    final next = order.status.next;
    if (next == null) return;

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

    try {
      await _store.setStatus(order.id, next);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(orderErrorText(e))));
    }

    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final o in _orders)
        if (_filter == null || o.status == _filter) o,
    ];

    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SegmentBar(
                  light: true,
                  labels: ['All', for (final s in OrderStatus.values) s.label],
                  selected: _filter?.label ?? 'All',
                  onSelected: (label) => setState(
                    () => _filter = label == 'All'
                        ? null
                        : OrderStatus.values.firstWhere(
                            (s) => s.label == label,
                          ),
                  ),
                ),
                const SizedBox(height: 12),
                if (_loading)
                  const Center(child: CircularProgressIndicator())
                else if (_error != null) ...[
                  Text(_error!, textAlign: TextAlign.center),
                  TextButton(onPressed: _load, child: const Text('Retry')),
                ] else if (shown.isEmpty)
                  const Center(child: Text('No orders yet'))
                else
                  for (final o in shown) ...[
                    _card(o),
                    const SizedBox(height: 12),
                  ],
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: _openNewOrder,
                  child: const Text('+ New order'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(Order o) {
    final next = o.status.next;

    return PaperCard(
      onTap: () => _openDetails(o),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Text(o.number),
              StatusPill(status: o.status),
            ],
          ),
          Text(
            o.title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          Text(o.customer),
          Row(
            children: [
              const Icon(Icons.calendar_today, size: 16),
              const SizedBox(width: 6),
              Flexible(child: Text(formatDate(o.pickupAt))),
            ],
          ),
          Text(
            o.balanceSen == 0
                ? 'Paid in full'
                : 'Balance ${formatRinggit(o.balanceSen)}',
          ),
          if (o.isUncollected(DateTime.now()))
            const Text('Not collected for over 24 hours'),
          if (next != null && o.blockReason == null)
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton(
                onPressed: () => _advance(o),
                child: Text(
                  next == OrderStatus.completed
                      ? 'Confirm pickup & complete'
                      : 'Mark ${next.label.toLowerCase()}',
                ),
              ),
            ),
        ],
      ),
    );
  }
}
