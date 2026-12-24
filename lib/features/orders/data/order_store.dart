import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/order.dart';

/// Database operations for orders. Tests use an in-memory fake.
abstract class OrderStore {
  Future<List<Order>> fetchOrders();
  Future<List<OrderProduct>> fetchProducts();

  /// Saves the order without recording a payment.
  /// Returns the generated order number.
  Future<String> createOrder(NewOrder order);

  Future<void> setStatus(int orderId, OrderStatus to, {String note = ''});
  Future<void> reopen(int orderId);
  Future<void> recordBalance(int orderId, String method);
  Future<void> confirmPayment(int paymentId);
}

class SupabaseOrderStore implements OrderStore {
  // Looked up on use, so screens can be built before Supabase starts.
  SupabaseClient get _db => Supabase.instance.client;

  static const _timeout = Duration(seconds: 15);

  @override
  Future<List<Order>> fetchOrders() async {
    final rows = await _db
        .from('orders')
        .select(
          '*, '
          'order_items(quantity, unit_price_sen, design, cake_message, '
          'products(name), product_sizes(label)), '
          'payments(id, payment_stage, amount_sen, payment_method, status), '
          'order_history(to_status, occurred_at)',
        )
        .order('pickup_at')
        .timeout(_timeout);

    return [for (final row in rows) orderFromRow(row)];
  }

  @override
  Future<List<OrderProduct>> fetchProducts() async {
    final rows = await _db
        .from('products')
        .select('id, name, product_sizes(id, label, price_sen)')
        .eq('available', true)
        .order('name')
        .timeout(_timeout);

    return [
      for (final row in rows)
        if ((row['product_sizes'] as List).isNotEmpty)
          OrderProduct(row['id'] as int, row['name'] as String, [
            for (final s in row['product_sizes'] as List)
              ProductSize(
                s['id'] as int,
                s['label'] as String,
                s['price_sen'] as int,
              ),
          ]),
    ];
  }

  @override
  Future<String> createOrder(NewOrder o) async {
    final result = await _db
        .rpc(
          'create_order_with_voucher',
          params: {
            'p_customer_name': o.customerName,
            'p_customer_phone': o.customerPhone,
            'p_channel': o.channel,
            'p_pickup_at': o.pickupAt.toUtc().toIso8601String(),
            'p_allergies': o.allergies,
            'p_notes': '',
            'p_items': [
              {
                'product_id': o.productId,
                'size_id': o.sizeId,
                'quantity': o.quantity,
                'design': o.design,
                'cake_message': o.cakeMessage,
              },
            ],
            'p_voucher_id': null,
          },
        )
        .timeout(_timeout);

    return (result as Map)['order_number'] as String;
  }

  @override
  Future<void> setStatus(
    int orderId,
    OrderStatus to, {
    String note = '',
  }) async {
    await _db
        .rpc(
          'set_order_status',
          params: {'p_order_id': orderId, 'p_to': to.db, 'p_note': note},
        )
        .timeout(_timeout);
  }

  @override
  Future<void> reopen(int orderId) async {
    await _db
        .rpc('reopen_order', params: {'p_order_id': orderId})
        .timeout(_timeout);
  }

  @override
  Future<void> recordBalance(int orderId, String method) async {
    await _db
        .rpc(
          'record_balance_payment',
          params: {'p_order_id': orderId, 'p_method': method},
        )
        .timeout(_timeout);
  }

  @override
  Future<void> confirmPayment(int paymentId) async {
    await _db
        .rpc('confirm_payment', params: {'p_payment_id': paymentId})
        .timeout(_timeout);
  }
}

/// Builds an [Order] from an `orders` row with its embedded tables.
Order orderFromRow(Map<String, dynamic> row) {
  DateTime? readyAt;

  for (final h in (row['order_history'] as List?) ?? const []) {
    if (h['to_status'] != OrderStatus.ready.db) continue;

    final at = DateTime.parse(h['occurred_at'] as String).toLocal();

    if (readyAt == null || at.isAfter(readyAt)) {
      readyAt = at;
    }
  }

  return Order(
    id: row['id'] as int,
    number: row['order_number'] as String,
    status: OrderStatus.fromDb(row['status'] as String),
    pickupAt: DateTime.parse(row['pickup_at'] as String).toLocal(),
    grandTotalSen: (row['grand_total_sen'] ?? row['total_sen'] ?? 0) as int,
    customerName: row['customer_name'] as String? ?? '',
    customerPhone: row['customer_phone'] as String? ?? '',
    channel: row['channel'] as String,
    allergies: row['allergies'] as String? ?? '',
    discountSen: row['discount_sen'] as int? ?? 0,
    sstRate: row['sst_rate'] as int? ?? 0,
    sstSen: row['sst_sen'] as int? ?? 0,
    hasVoucher: row['voucher_id'] != null,
    readyAt: readyAt,
    lines: [
      for (final i in (row['order_items'] as List?) ?? const [])
        OrderLine(
          product: i['products']?['name'] as String? ?? 'Item',
          size: i['product_sizes']?['label'] as String? ?? '',
          quantity: i['quantity'] as int,
          unitPriceSen: i['unit_price_sen'] as int,
          design: i['design'] as String? ?? '',
          cakeMessage: i['cake_message'] as String? ?? '',
        ),
    ],
    payments: [
      for (final p in (row['payments'] as List?) ?? const [])
        Payment(
          id: p['id'] as int,
          stage: p['payment_stage'] as String,
          amountSen: p['amount_sen'] as int,
          method: p['payment_method'] as String,
          status: p['status'] as String,
        ),
    ],
  );
}

/// The database writes its rule messages for staff, so show them as they are.
String orderErrorText(Object error) => error is PostgrestException
    ? error.message
    : 'Could not reach the server. Check the connection and try again.';
