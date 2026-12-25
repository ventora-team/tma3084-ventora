class Voucher {
  int? id;
  String code;
  String discount;
  bool isPercent;
  String startDate;
  String endDate;
  String status;

  DateTime? expiresAt;

  bool appliesToAllProducts;
  List<int> productIds;
  List<String> categories;

  Voucher({
    this.id,
    required this.code,
    required this.discount,
    this.isPercent = false,
    required this.startDate,
    required this.endDate,
    required this.status,
    this.expiresAt,
    this.appliesToAllProducts = true,
    this.productIds = const [],
    this.categories = const [],
  });

  // Automatically detects whether the voucher has expired.
  String get displayStatus {
    if (expiresAt != null && !DateTime.now().isBefore(expiresAt!)) {
      return 'Expired';
    }

    return status;
  }

  String get discountText {
    return isPercent ? '$discount% off' : 'Discount RM $discount';
  }

  String get coveredLabel {
    if (appliesToAllProducts) return 'all products';
    if (categories.isNotEmpty) return 'categories: ${categories.join(', ')}';
    return 'selected products';
  }
}
