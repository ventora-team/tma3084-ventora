import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/alert.dart';

/// Source of the signed-in user's open notifications.
abstract class AlertStore {
  Future<List<StaffAlert>> fetch();
}

/// Reads open alerts from `public.notifications` (RLS: active staff only).
class SupabaseAlertStore implements AlertStore {
  SupabaseAlertStore([SupabaseClient? client]) : _client = client;

  final SupabaseClient? _client;

  SupabaseClient get _supabase => _client ?? Supabase.instance.client;

  @override
  Future<List<StaffAlert>> fetch() async {
    final rows = await _supabase
        .from('notifications')
        .select('kind, title, detail')
        .isFilter('resolved_at', null)
        .order('created_at', ascending: false)
        .timeout(const Duration(seconds: 15));
    return [for (final row in rows) StaffAlert.fromRow(row)];
  }
}
