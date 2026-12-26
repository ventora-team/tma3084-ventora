import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../app/session.dart';

/// Owner and Admin personal data requests (SRS 3.2 FR-16). Staff do not see this page.
/// Each look-up and removal is written to the activity log by the database function.
class CustomerRecordsPage extends StatefulWidget {
  const CustomerRecordsPage({super.key});

  @override
  State<CustomerRecordsPage> createState() => _CustomerRecordsPageState();
}

class _CustomerRecordsPageState extends State<CustomerRecordsPage> {
  final _phone = TextEditingController();
  bool _busy = false;
  Map<String, dynamic>? _details;
  String? _message;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _request(String action) async {
    final phone = _phone.text.trim();
    if (phone.isEmpty) {
      setState(() => _message = 'Enter a phone number.');
      return;
    }

    if (action == 'delete') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text("Remove this customer's data?"),
          content: const Text(
            'Name and phone are removed from their orders. Order amounts and '
            'payments are kept. This cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Back'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Remove'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final result = await Supabase.instance.client.rpc(
        'customer_data_request',
        params: {'p_phone': phone, 'p_action': action},
      );
      if (!mounted) return;
      setState(() {
        _busy = false;
        if (action == 'view') {
          _details = Map<String, dynamic>.from(result as Map);
        } else {
          _details = null;
          _message = 'Customer data removed.';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = e is PostgrestException ? e.message : 'Could not complete the request. Check the connection and try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canRemove = currentRole.value.isManager;
    final details = _details;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Customer records', style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        const Text(
          'Enter the phone number as it was saved, for example 0123456789.',
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(labelText: 'Phone number'),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: _busy ? null : () => _request('view'),
          child: const Text('Look up'),
        ),
        if (canRemove) ...[
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _busy ? null : () => _request('delete'),
            child: const Text('Remove customer data'),
          ),
        ],
        if (_busy)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: LinearProgressIndicator(),
          ),
        if (_message != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(_message!),
          ),
        if (details != null) ...[
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Name: ${details['name'] ?? '-'}'),
                  Text('Phone: ${details['phone']}'),
                  Text('Orders: ${details['orders']}'),
                  Text('Points balance: ${details['points_balance']}'),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
