/// Kinds of in-app notification (FR-21, SRS v1.0). Alerts never change stock, orders or enquiries.
enum AlertKind {
  lowStock,
  expiringBatch,
  readyNotCollected,
  enquiryReassigned,
  pointsReservationPending,
}

class StaffAlert {
  const StaffAlert({
    required this.kind,
    required this.title,
    required this.detail,
  });

  final AlertKind kind;
  final String title;
  final String detail;

  /// Parses one row from the `notifications` table.
  factory StaffAlert.fromRow(Map<String, dynamic> row) {
    final kind = switch (row['kind']) {
      'low_stock' => AlertKind.lowStock,
      'expiring_batch' => AlertKind.expiringBatch,
      'ready_not_collected' => AlertKind.readyNotCollected,
      'enquiry_reassigned' => AlertKind.enquiryReassigned,
      'points_reservation_pending' => AlertKind.pointsReservationPending,
      final other => throw FormatException('Unknown alert kind: $other'),
    };
    return StaffAlert(
      kind: kind,
      title: row['title'] as String,
      detail: row['detail'] as String,
    );
  }
}
