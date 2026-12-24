import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/supabase_alert_store.dart';
import '../domain/alert.dart';

/// In-app notifications for staff and owner (FR-21). Read-only.
/// Reloads every 5 minutes while open, and when the app resumes (SDS 5.7).
class AlertsPage extends StatefulWidget {
  const AlertsPage({
    super.key,
    this.store,
    this.pollInterval = const Duration(minutes: 5),
  });

  /// Injected in tests. Defaults to Supabase.
  final AlertStore? store;
  final Duration pollInterval;

  @override
  State<AlertsPage> createState() => _AlertsPageState();
}

class _AlertsPageState extends State<AlertsPage> with WidgetsBindingObserver {
  late final AlertStore _store = widget.store ?? SupabaseAlertStore();
  Timer? _timer;

  /// Null until the first load succeeds.
  List<StaffAlert>? _alerts;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_reload());
    _timer = Timer.periodic(widget.pollInterval, (_) => unawaited(_reload()));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_reload());
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _reload() async {
    try {
      final alerts = await _store.fetch();
      if (!mounted) return;
      setState(() {
        _alerts = alerts;
        _failed = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = true);
    }
  }

  IconData _iconFor(AlertKind kind) => switch (kind) {
    AlertKind.lowStock => Icons.inventory_2_outlined,
    AlertKind.expiringBatch => Icons.schedule,
    AlertKind.readyNotCollected => Icons.shopping_bag_outlined,
    AlertKind.enquiryReassigned => Icons.swap_horiz,
    AlertKind.pointsReservationPending => Icons.stars_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final alerts = _alerts;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: () => unawaited(_reload()),
          ),
        ],
      ),
      body: alerts == null
          ? (_failed
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('Could not load notifications.'),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: () => unawaited(_reload()),
                          child: const Text('Try again'),
                        ),
                      ],
                    ),
                  )
                : const Center(child: CircularProgressIndicator()))
          : alerts.isEmpty
          ? const Center(child: Text('No notifications right now.'))
          : ListView.separated(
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
            ),
    );
  }
}
