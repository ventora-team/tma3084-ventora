import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/alert.dart';

/// Source of the signed-in user's alerts.
abstract class AlertStore {
  Future<List<StaffAlert>> fetch();
}

/// Reads alerts through the `staff_alerts()` function (FR-21 v1).
class SupabaseAlertStore implements AlertStore {
  SupabaseAlertStore([SupabaseClient? client]) : _client = client;

  final SupabaseClient? _client;

  SupabaseClient get _supabase => _client ?? Supabase.instance.client;

  @override
  Future<List<StaffAlert>> fetch() async {
    final rows = await _supabase
        .rpc('staff_alerts')
        .timeout(const Duration(seconds: 15));
    return [
      for (final row in rows as List)
        StaffAlert.fromRow(row as Map<String, dynamic>),
    ];
  }
}
