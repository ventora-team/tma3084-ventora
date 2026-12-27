import 'package:material_ui/material_ui.dart';

import '../domain/money.dart';
import '../domain/order.dart';
import '../data/supabase_order_store.dart';
import 'new_order_screen.dart';
import 'order_details_screen.dart';
import 'verify_payments_screen.dart';

class OrderListScreen extends StatefulWidget {
  const OrderListScreen({super.key});

  @override
  State<OrderListScreen> createState() => _OrderListScreenState();
}

class _OrderListScreenState extends State<OrderListScreen> {
  final _repo = SupabaseOrderStore();
  late Future<List<Order>> _orders = _repo.fetchOrders();

  void _reload() {
    setState(() => _orders = _repo.fetchOrders());
  }

  Future<void> _openNewOrder() async {
    final added = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => const NewOrderScreen()));
    if (added == true) _reload();
  }

  Future<void> _openDetails(Order order) async {
    final cancelled = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => OrderDetailsScreen(order: order)),
    );
    // A cancelled order leaves the list, so fetch again. Other changes only
    // need a rebuild, because the order object is updated in place.
    if (cancelled == true) {
      _reload();
    } else if (mounted) {
      setState(() {});
    }
  }

  Future<void> _openVerify() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const VerifyPaymentsScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openNewOrder,
        icon: const Icon(Icons.add),
        label: const Text('New order'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _openVerify,
                icon: const Icon(Icons.verified_outlined),
                label: const Text('Payments to verify'),
              ),
            ),
          ),
          Expanded(child: _buildList()),
        ],
      ),
    );
  }

  Widget _buildList() {
    return FutureBuilder<List<Order>>(
      future: _orders,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return const Center(child: Text('Could not load orders'));
        }
        final orders = snapshot.data ?? const <Order>[];
        if (orders.isEmpty) {
          return const Center(child: Text('No orders yet'));
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          itemCount: orders.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, i) => _OrderCard(
            order: orders[i],
            onTap: () => _openDetails(orders[i]),
          ),
        );
      },
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.onTap});

  final Order order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = order.pickupDate;
    final allergy = !order.allergyAnswered
        ? 'Allergy not answered'
        : order.allergyNote.isEmpty
        ? 'No allergy'
        : 'Allergy: ${order.allergyNote}';
    final theme = Theme.of(context);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${order.id} · ${order.customer}',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Pickup ${p.day}/${p.month}/${p.year}\n'
                      'Deposit ${formatRinggit(order.depositSen).replaceFirst('RM ', '')} · '
                      'Balance ${formatRinggit(order.balanceSen).replaceFirst('RM ', '')}\n'
                      '$allergy',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _StatusPill(status: order.status),
                  const SizedBox(height: 4),
                  Text(formatRinggit(order.totalSen).replaceFirst('RM ', '')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});
  final OrderStatus status;

  Color get _color => switch (status) {
    OrderStatus.received => const Color(0xFFE8C872),
    OrderStatus.depositPaid => const Color(0xFFA8D4F0),
    OrderStatus.preparing => const Color(0xFF8EC5FF),
    OrderStatus.ready => const Color(0xFF9BDB9B),
    OrderStatus.collected => const Color(0xFFBDBDBD),
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: _color,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        status.label,
        style: const TextStyle(color: Color(0xFF1C1412), fontSize: 12),
      ),
    );
  }
}
