import 'money.dart';

/// The six statuses of FR-04. [db] is the value stored in `orders.status`.
enum OrderStatus {
  pendingConfirmation('pending_confirmation', 'Pending'),
  confirmed('confirmed', 'Confirmed'),
  preparing('preparing', 'Preparing'),
  ready('ready', 'Ready'),
  completed('completed', 'Completed'),
  cancelled('cancelled', 'Cancelled');

  const OrderStatus(this.db, this.label);
  final String db;
  final String label;

  static OrderStatus fromDb(String value) =>
      values.firstWhere((s) => s.db == value);

  /// The next step on the normal path. Null when the order is finished.
  OrderStatus? get next => switch (this) {
    OrderStatus.pendingConfirmation => OrderStatus.confirmed,
    OrderStatus.confirmed => OrderStatus.preparing,
    OrderStatus.preparing => OrderStatus.ready,
    OrderStatus.ready => OrderStatus.completed,
    OrderStatus.completed || OrderStatus.cancelled => null,
  };
}

const kPaymentMethods = {
  'cash': 'Cash',
  'duitnow_qr': 'DuitNow QR',
  'bank_transfer': 'Bank transfer',
  'other': 'Other',
};

/// Channels accepted by the database.
const kChannels = {
  'whatsapp': 'WhatsApp',
  'walk_in': 'Walk-in',
  'phone': 'Phone',
  'tiktok': 'TikTok',
  'facebook': 'Facebook',
  'other': 'Other',
};

class Payment {
  const Payment({
    required this.id,
    required this.stage,
    required this.amountSen,
    required this.method,
    required this.status,
  });

  final int id;

  /// 'deposit' or 'balance'.
  final String stage;
  final int amountSen;
  final String method;

  /// pending_verification, confirmed, voided or forfeited.
  final String status;

  bool get isPending => status == 'pending_verification';
  bool get isConfirmed => status == 'confirmed';
}

class OrderLine {
  const OrderLine({
    required this.product,
    required this.size,
    required this.quantity,
    required this.unitPriceSen,
    this.design = '',
    this.cakeMessage = '',
  });

  final String product;
  final String size;
  final int quantity;
  final int unitPriceSen;
  final String design;
  final String cakeMessage;
}

class Order {
  const Order({
    required this.id,
    required this.number,
    required this.status,
    required this.pickupAt,
    required this.grandTotalSen,
    this.customerName = '',
    this.customerPhone = '',
    this.channel = 'whatsapp',
    this.allergies = '',
    this.discountSen = 0,
    this.sstRate = 0,
    this.sstSen = 0,
    this.hasVoucher = false,
    this.readyAt,
    this.lines = const [],
    this.payments = const [],
  });

  final int id;
  final String number;
  final OrderStatus status;
  final DateTime pickupAt;
  final int grandTotalSen;
  final String customerName;
  final String customerPhone;
  final String channel;
  final String allergies;
  final int discountSen;
  final int sstRate;
  final int sstSen;
  final bool hasVoucher;

  /// When the order last moved to Ready.
  final DateTime? readyAt;
  final List<OrderLine> lines;
  final List<Payment> payments;

  String get customer => customerName.isEmpty ? 'Walk-in' : customerName;

  String get title => lines.isEmpty
      ? number
      : '${lines.first.product} · ${lines.first.size}'
            '${lines.length > 1 ? ' +${lines.length - 1} more' : ''}';

  /// Only verified payments count as paid.
  int get paidSen => payments
      .where((p) => p.isConfirmed)
      .fold(0, (sum, p) => sum + p.amountSen);

  int get balanceSen => paidSen >= grandTotalSen ? 0 : grandTotalSen - paidSen;

  /// Money recorded, whether verified yet or not.
  int get recordedSen => payments
      .where((p) => p.isConfirmed || p.isPending)
      .fold(0, (sum, p) => sum + p.amountSen);

  /// A deposit only counts after it has been confirmed.
  bool get hasDeposit =>
      payments.any((p) => p.stage == 'deposit' && p.isConfirmed);

  bool get canRecordBalance =>
      const {
        OrderStatus.confirmed,
        OrderStatus.preparing,
        OrderStatus.ready,
      }.contains(status) &&
      recordedSen < grandTotalSen;

  /// Why the next step is not allowed yet, or null if it is.
  /// The database must enforce the same rules.
  String? get blockReason {
    if (status.next == OrderStatus.confirmed && !hasDeposit) {
      return 'Confirm the deposit payment before confirming the order.';
    }
    if (status.next == OrderStatus.completed && balanceSen > 0) {
      return 'Balance is still due. Record full payment first.';
    }
    return null;
  }

  /// FR-04: Ready and not collected within 24 hours.
  bool isUncollected(DateTime now) =>
      status == OrderStatus.ready &&
      readyAt != null &&
      now.difference(readyAt!) > const Duration(hours: 24);

  String get readyMessage =>
      'Hi ${customerName.isEmpty ? 'there' : customerName}, your order '
      '$number is ready for collection. Balance due: '
      '${formatRinggit(balanceSen)}. Thank you for choosing Mawar Cake House.';
}

class ProductSize {
  const ProductSize(this.id, this.label, this.priceSen);
  final int id;
  final String label;
  final int priceSen;
}

class OrderProduct {
  const OrderProduct(this.id, this.name, this.sizes);
  final int id;
  final String name;
  final List<ProductSize> sizes;
}

/// What the New order screen sends to the database.
class NewOrder {
  const NewOrder({
    required this.customerName,
    required this.customerPhone,
    required this.channel,
    required this.pickupAt,
    required this.allergies,
    required this.productId,
    required this.sizeId,
    required this.quantity,
    required this.design,
    required this.cakeMessage,
    required this.paymentMethod,
  });

  final String customerName;
  final String customerPhone;
  final String channel;
  final DateTime pickupAt;
  final String allergies;
  final int productId;
  final int sizeId;
  final int quantity;
  final String design;
  final String cakeMessage;

  // Retained for compatibility with the existing New Order screen
  // and the separate FR-05 payment workflow.
  final String paymentMethod;
}

String formatDate(DateTime d) => '${d.day}/${d.month}/${d.year}';

String formatTime(int hour, int minute) =>
    '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
