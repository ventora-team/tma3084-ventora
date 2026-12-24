import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/supabase_order_store.dart';
import '../domain/pending_payment.dart';

/// Staff check DuitNow and bank payments in their bank or merchant app, then
/// confirm them here (FR-05, verify_payment).
class VerifyPaymentsScreen extends StatefulWidget {
  const VerifyPaymentsScreen({super.key, this.store});

  /// Optional, for tests.
  final SupabaseOrderStore? store;

  @override
  State<VerifyPaymentsScreen> createState() => _VerifyPaymentsScreenState();
}

class _VerifyPaymentsScreenState extends State<VerifyPaymentsScreen> {
  SupabaseOrderStore get _store => widget.store ?? SupabaseOrderStore();

  late Future<List<PendingPayment>> _payments = _store.fetchPendingPayments();

  final Set<int> _busyIds = {};

  void _reload() {
    setState(() => _payments = _store.fetchPendingPayments());
  }

  Future<void> _verify(PendingPayment p) async {
    setState(() => _busyIds.add(p.id));
    try {
      await _store.verifyPayment(p.id);
      if (!mounted) return;
      setState(() => _busyIds.remove(p.id));
      _show('Verified ${p.orderNumber} · ${p.stageLabel}.');
      _reload();
    } catch (e) {
      if (!mounted) return;
      setState(() => _busyIds.remove(p.id));
      _show(
        e is PostgrestException
            ? e.message
            : 'Could not verify the payment. Try again.',
      );
    }
  }

  void _show(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Payments to verify')),
      body: FutureBuilder<List<PendingPayment>>(
        future: _payments,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Could not load payments'),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: _reload,
                    child: const Text('Try again'),
                  ),
                ],
              ),
            );
          }
          final items = snapshot.data ?? const <PendingPayment>[];
          if (items.isEmpty) {
            return const Center(
              child: Text('No payments waiting for verification'),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, i) {
              final p = items[i];
              final busy = _busyIds.contains(p.id);
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${p.orderNumber} · ${p.customer}',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${p.stageLabel} · ${p.methodLabel} · ${p.amountLabel}',
                            ),
                          ],
                        ),
                      ),
                      // A fixed width: the theme's button asks for infinite
                      // width, which cannot be laid out inside a Row.
                      SizedBox(
                        width: 110,
                        child: FilledButton(
                          onPressed: busy ? null : () => _verify(p),
                          child: const Text('Verify'),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
