/// Kinds of staff alert (FR-21 v1). Alerts are read-only and never change stock or orders.
enum AlertKind { lowStock, expiringBatch, expiredBatch, readyNotCollected }

class StaffAlert {
  const StaffAlert({
    required this.kind,
    required this.title,
    required this.detail,
  });

  final AlertKind kind;
  final String title;
  final String detail;

  /// Parses one row from the `staff_alerts()` function.
  factory StaffAlert.fromRow(Map<String, dynamic> row) {
    final kind = switch (row['kind']) {
      'low_stock' => AlertKind.lowStock,
      'expiring_batch' => AlertKind.expiringBatch,
      'expired_batch' => AlertKind.expiredBatch,
      'ready_not_collected' => AlertKind.readyNotCollected,
      final other => throw FormatException('Unknown alert kind: $other'),
    };
    return StaffAlert(
      kind: kind,
      title: row['title'] as String,
      detail: row['detail'] as String,
    );
  }
}
