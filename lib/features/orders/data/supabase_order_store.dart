import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/order.dart';
import '../domain/pending_payment.dart';
import '../../receipts/receipt_data.dart';

/// Reads and writes orders in `public.orders` (FR-01, FR-04, FR-05).
/// Database statuses are mapped to the app's OrderStatus values.
class SupabaseOrderStore {
  SupabaseOrderStore([SupabaseClient? client]) : _client = client;

  final SupabaseClient? _client;

  SupabaseClient get _supabase => _client ?? Supabase.instance.client;

  Future<List<Order>> fetchOrders() async {
    final rows = await _supabase
        .from('orders')
        .select(
          'id, order_number, customer_name, channel, pickup_at, created_at, '
          'status, grand_total_sen, allergies',
        )
        .neq('status', 'cancelled')
        .order('pickup_at', ascending: true)
        .timeout(const Duration(seconds: 15));
    return [for (final row in rows) _fromRow(row)];
  }

  /// Creates an order through create_order_with_voucher. The server prices the
  /// items and calculates the total (SRS FR-01, SDS 5.3). Each item is
  /// {product_id, size_id, quantity}. Returns the new order's database id.
  Future<int> createOrder({
    required String customerName,
    required String customerPhone,
    required String channel,
    DateTime? pickupAt,
    required String allergies,
    required List<Map<String, int>> items,
    int? voucherId,
    int points = 0,
  }) async {
    final result = await _supabase
        .rpc(
          'create_order_with_voucher',
          params: {
            'p_customer_name': customerName,
            'p_customer_phone': customerPhone,
            'p_channel': channel,
            'p_pickup_at': pickupAt?.toUtc().toIso8601String(),
            'p_allergies': allergies,
            'p_notes': '',
            'p_items': items,
            'p_voucher_id': voucherId,
            'p_points': points,
          },
        )
        .timeout(const Duration(seconds: 15));
    return (result as Map)['order_id'] as int;
  }

  /// Walk-in quick sale: one server call creates the order, records the full cash
  /// payment and marks it Collected (create_walk_in_sale).
  Future<int> createWalkInSale({
    required String customerName,
    required String customerPhone,
    required String allergies,
    required List<Map<String, int>> items,
    int? voucherId,
    int points = 0,
  }) async {
    final result = await _supabase
        .rpc(
          'create_walk_in_sale',
          params: {
            'p_customer_name': customerName,
            'p_customer_phone': customerPhone,
            'p_allergies': allergies,
            'p_items': items,
            'p_voucher_id': voucherId,
            'p_points': points,
          },
        )
        .timeout(const Duration(seconds: 20));
    return (result as Map)['order_id'] as int;
  }

  /// Staff points lookup (FR-09): name, balance and whether they can redeem.
  Future<Map<String, dynamic>> lookupPoints(String phone) async {
    final result = await _supabase
        .rpc('points_lookup', params: {'p_phone': phone})
        .timeout(const Duration(seconds: 15));
    return Map<String, dynamic>.from(result as Map);
  }

  /// Everything a receipt shows (FR-15), in one query plus the points earned.
  Future<ReceiptData> fetchReceipt(int orderId) async {
    final row = await _supabase
        .from('orders')
        .select(
          'order_number, customer_name, customer_phone, pickup_at, channel, '
          'subtotal_sen, discount_sen, sst_rate, sst_sen, grand_total_sen, points_applied, '
          'vouchers(code), '
          'order_items(quantity, unit_price_sen, products(name), product_sizes(label)), '
          'payments(payment_stage, amount_sen, payment_method, status)',
        )
        .eq('id', orderId)
        .single()
        .timeout(const Duration(seconds: 15));

    final earnedRows = await _supabase
        .from('points_lots')
        .select('points')
        .eq('earned_order_id', orderId)
        .eq('voided', false)
        .timeout(const Duration(seconds: 15));
    final pointsEarned = [
      for (final e in earnedRows) (e['points'] as num).toInt(),
    ].fold<int>(0, (a, b) => a + b);

    final voucher = row['vouchers'] as Map?;
    return ReceiptData(
      orderNumber: row['order_number'] as String,
      customerName: (row['customer_name'] as String?) ?? '',
      customerPhone: (row['customer_phone'] as String?) ?? '',
      pickupAt: DateTime.parse(row['pickup_at'] as String).toLocal(),
      channel: row['channel'] as String,
      lines: [
        for (final item in (row['order_items'] as List))
          ReceiptLine(
            name: ((item['products'] as Map?)?['name'] as String?) ?? '',
            size: ((item['product_sizes'] as Map?)?['label'] as String?) ?? '',
            quantity: (item['quantity'] as num).toInt(),
            unitPriceSen: (item['unit_price_sen'] as num).toInt(),
          ),
      ],
      subtotalSen: (row['subtotal_sen'] as num).toInt(),
      voucherCode: (voucher?['code'] as String?) ?? '',
      voucherDiscountSen: (row['discount_sen'] as num?)?.toInt() ?? 0,
      sstRate: (row['sst_rate'] as num?)?.toInt() ?? 6,
      sstSen: (row['sst_sen'] as num?)?.toInt() ?? 0,
      grandTotalSen: (row['grand_total_sen'] as num).toInt(),
      pointsUsed: (row['points_applied'] as num?)?.toInt() ?? 0,
      pointsEarned: pointsEarned,
      payments: [
        for (final p in (row['payments'] as List))
          ReceiptPayment(
            stage: p['payment_stage'] as String,
            amountSen: (p['amount_sen'] as num).toInt(),
            method: p['payment_method'] as String,
            status: p['status'] as String,
          ),
      ],
    );
  }

  /// Vouchers that can be used today, for the New order dropdown (FR-10).
  Future<List<Map<String, dynamic>>> fetchActiveVouchers() async {
    final rows = await _supabase
        .from('vouchers')
        .select(
          'id, code, discount_amount, discount_kind, start_date, end_date, expires_at, status, applies_to_all_products',
        )
        .eq('status', 'Active')
        .order('code')
        .timeout(const Duration(seconds: 15));
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return [
      for (final row in rows)
        if (_usableToday(row, today, now)) Map<String, dynamic>.from(row),
    ];
  }

  bool _usableToday(Map<String, dynamic> row, DateTime today, DateTime now) {
    final start = DateTime.parse(row['start_date'] as String);
    final end = DateTime.parse(row['end_date'] as String);
    final expires = row['expires_at'] == null
        ? null
        : DateTime.parse(row['expires_at'] as String);
    return !today.isBefore(start) &&
        !today.isAfter(end) &&
        (expires == null || now.isBefore(expires));
  }

  /// Records a deposit (30%) or a full payment on an order (FR-05).
  /// mode: 'deposit' or 'full'. method: 'cash', 'duitnow_qr', 'bank_transfer' or 'other'.
  Future<Map<String, dynamic>> recordPayment({
    required int orderId,
    required String mode,
    required String method,
  }) async {
    final result = await _supabase
        .rpc(
          'record_payment',
          params: {
            'p_order_id': orderId,
            'p_mode': mode,
            'p_payment_method': method,
          },
        )
        .timeout(const Duration(seconds: 15));
    return Map<String, dynamic>.from(result as Map);
  }

  /// Moves an order to a database status through set_order_status (FR-04).
  /// The server checks the allowed steps, the deposit and the balance, and
  /// writes the history entry. Returns the status now stored.
  Future<String> setOrderStatus({
    required int orderId,
    required String toStatus,
    String note = '',
  }) async {
    final result = await _supabase
        .rpc(
          'set_order_status',
          params: {
            'p_order_id': orderId,
            'p_to_status': toStatus,
            'p_note': note,
          },
        )
        .timeout(const Duration(seconds: 15));
    return result as String;
  }

  /// App status to database status, for moving an order to that status.
  static String statusToDb(OrderStatus status) => switch (status) {
    OrderStatus.received => 'pending_confirmation',
    OrderStatus.depositPaid => 'confirmed',
    OrderStatus.preparing => 'preparing',
    OrderStatus.ready => 'ready',
    OrderStatus.collected => 'completed',
  };

  /// Payments waiting for staff to check in the bank or merchant app (FR-05).
  Future<List<PendingPayment>> fetchPendingPayments() async {
    final rows = await _supabase
        .from('payments')
        .select(
          'id, payment_stage, amount_sen, payment_method, '
          'orders(order_number, customer_name)',
        )
        .eq('status', 'pending_verification')
        .order('id', ascending: true)
        .timeout(const Duration(seconds: 15));
    return [
      for (final row in rows)
        PendingPayment(
          id: row['id'] as int,
          orderNumber:
              ((row['orders'] as Map?)?['order_number'] as String?) ?? '-',
          customer:
              ((row['orders'] as Map?)?['customer_name'] as String?) ??
              'Walk-in customer',
          stage: row['payment_stage'] as String,
          amountSen: (row['amount_sen'] as num).toInt(),
          method: row['payment_method'] as String,
        ),
    ];
  }

  /// Marks a DuitNow or bank payment as verified (FR-05). Staff only.
  Future<void> verifyPayment(int paymentId) async {
    await _supabase
        .rpc('verify_payment', params: {'p_payment_id': paymentId})
        .timeout(const Duration(seconds: 15));
  }

  static Order _fromRow(Map<String, dynamic> row) {
    final allergies = (row['allergies'] as String? ?? '').trim();
    return Order(
      dbId: row['id'] as int?,
      id: (row['order_number'] as String?) ?? '${row['id']}',
      customer: (row['customer_name'] as String?) ?? 'Walk-in customer',
      // Walk-in orders have no pickup time, so show the day they were created.
      pickupDate: DateTime.parse(
        (row['pickup_at'] ?? row['created_at']) as String,
      ).toLocal(),
      totalSen: (row['grand_total_sen'] as num? ?? 0).toInt(),
      status: statusFromDb(row['status'] as String),
      channel: _channelLabel(row['channel'] as String),
      allergens: allergies.isEmpty
          ? const []
          : allergies.split(',').map((a) => a.trim()).toList(),
    );
  }

  /// Database status to app status. Cancelled orders are left out of the list.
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
