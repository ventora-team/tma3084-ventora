import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/order.dart';

/// Reads orders from `public.orders` (FR-01, FR-04, FR-05).
/// Database statuses are mapped to the app's OrderStatus values.
class SupabaseOrderStore {
  SupabaseOrderStore([SupabaseClient? client]) : _client = client;

  final SupabaseClient? _client;

  SupabaseClient get _supabase => _client ?? Supabase.instance.client;

  Future<List<Order>> fetchOrders() async {
    final rows = await _supabase
        .from('orders')
        .select(
          'id, order_number, customer_name, channel, pickup_at, status, '
          'grand_total_sen, allergies',
        )
        .neq('status', 'cancelled')
        .order('pickup_at', ascending: true)
        .timeout(const Duration(seconds: 15));
    return [for (final row in rows) _fromRow(row)];
  }

  static Order _fromRow(Map<String, dynamic> row) {
    final allergies = (row['allergies'] as String? ?? '').trim();
    return Order(
      id: (row['order_number'] as String?) ?? '${row['id']}',
      customer: row['customer_name'] as String,
      pickupDate: DateTime.parse(row['pickup_at'] as String).toLocal(),
      total: (row['grand_total_sen'] as num? ?? 0) / 100,
      status: statusFromDb(row['status'] as String),
      channel: _channelLabel(row['channel'] as String),
      allergens: allergies.isEmpty
          ? const []
          : allergies.split(',').map((a) => a.trim()).toList(),
    );
  }

  /// Database status to app status. Cancelled orders are left out of the list for now.
  static OrderStatus statusFromDb(String status) => switch (status) {
    'pending_confirmation' => OrderStatus.received,
    'confirmed' => OrderStatus.depositPaid,
    'preparing' => OrderStatus.preparing,
    'ready' => OrderStatus.ready,
    'completed' => OrderStatus.collected,
    _ => OrderStatus.received,
  };

  static String _channelLabel(String channel) => switch (channel) {
    'walk_in' => 'Walk-in',
    'whatsapp' => 'WhatsApp',
    'phone' => 'Phone',
    'tiktok' => 'TikTok',
    'facebook' => 'Facebook',
    _ => 'Other',
  };
}
