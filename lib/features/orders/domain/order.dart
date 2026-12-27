import 'order_rules.dart';

enum OrderStatus { received, depositPaid, preparing, ready, collected }

extension OrderStatusLabel on OrderStatus {
  String get label => switch (this) {
    OrderStatus.received => 'Pending Confirmation',
    OrderStatus.depositPaid => 'Confirmed',
    OrderStatus.preparing => 'Preparing',
    OrderStatus.ready => 'Ready',
    OrderStatus.collected => 'Completed',
  };
}

class Order {
  Order({
    required this.id,
    required this.customer,
    required this.pickupDate,
    required this.totalSen,
    required this.status,
    this.channel = 'WhatsApp',
    this.size = 'Medium',
    this.allergens = const [],
    this.dbId,
  });

  final String id;

  // Database id in public.orders, used for status changes (FR-04).
  final int? dbId;
  final String customer;
  final DateTime pickupDate;

  /// Grand total in sen (integer money, SRS BR-02).
  final int totalSen;
  final String channel;
  final String size;
  final List<String> allergens;

  // Status changes as the order moves through the steps (slide 5).
  OrderStatus status;

  // FR-03: allergy must be answered before an order is confirmed.
  bool get allergyAnswered => allergens.isNotEmpty;

  String get allergyNote => (allergens.isEmpty || allergens.contains('None'))
      ? ''
      : allergens.join(', ');

  // FR-05: deposit is 30% of the total, half-up to whole sen (BR-01). Recorded only, not processed.
  int get depositSen => depositOf(totalSen);
  int get balanceSen => balanceOf(totalSen);
}
