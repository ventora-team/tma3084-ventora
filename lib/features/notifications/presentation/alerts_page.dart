import 'package:material_ui/material_ui.dart';

import '../data/supabase_alert_store.dart';
import '../domain/alert.dart';

/// In-app alerts for staff and owner (FR-21 v1). Read-only.
class AlertsPage extends StatefulWidget {
  const AlertsPage({super.key, this.store});

  /// Injected in tests. Defaults to Supabase.
  final AlertStore? store;

  @override
  State<AlertsPage> createState() => _AlertsPageState();
}

class _AlertsPageState extends State<AlertsPage> {
  late final AlertStore _store = widget.store ?? SupabaseAlertStore();
  late Future<List<StaffAlert>> _future = _store.fetch();

  void _reload() => setState(() => _future = _store.fetch());

  IconData _iconFor(AlertKind kind) => switch (kind) {
    AlertKind.lowStock => Icons.inventory_2_outlined,
    AlertKind.expiringBatch => Icons.schedule,
    AlertKind.expiredBatch => Icons.warning_amber_outlined,
    AlertKind.readyNotCollected => Icons.shopping_bag_outlined,
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Alerts'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: _reload,
          ),
        ],
      ),
      body: FutureBuilder<List<StaffAlert>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Could not load alerts.'),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: _reload,
                    child: const Text('Try again'),
                  ),
                ],
              ),
            );
          }
          final alerts = snapshot.data ?? const <StaffAlert>[];
          if (alerts.isEmpty) {
            return const Center(child: Text('No alerts right now.'));
          }
          return ListView.separated(
            itemCount: alerts.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final a = alerts[i];
              return ListTile(
                leading: Icon(_iconFor(a.kind)),
                title: Text(a.title),
                subtitle: Text(a.detail),
              );
            },
          );
        },
      ),
    );
  }
}
