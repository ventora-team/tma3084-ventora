
class Voucher {
  int? id;
  String code;
  String discount;
  String points;
  String startDate;
  String endDate;
  String terms;
  String coveredProducts;
  String status;

  DateTime? expiresAt;

  bool appliesToAllProducts;
  List<int> productIds;

  Voucher({
    this.id,
    required this.code,
    required this.discount,
    required this.points,
    required this.startDate,
    required this.endDate,
    required this.terms,
    required this.coveredProducts,
    required this.status,
    this.expiresAt,
    this.appliesToAllProducts = true,
    this.productIds = const [],
  });

  // Automatically detects whether the voucher has expired.
  String get displayStatus {
    if (expiresAt != null &&
        !DateTime.now().isBefore(expiresAt!)) {
      return 'Expired';
    }

    return status;
  }

  String get discountText {
    return 'Discount RM $discount';
  }
}
