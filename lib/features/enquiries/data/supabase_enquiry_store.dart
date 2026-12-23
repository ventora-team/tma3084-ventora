import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/enquiry.dart';

/// Reads and writes enquiries and communication history in Supabase (FR-17).
class SupabaseEnquiryStore implements EnquiryStore {
  SupabaseEnquiryStore([SupabaseClient? client]) : _client = client;

  final SupabaseClient? _client;

  SupabaseClient get _supabase => _client ?? Supabase.instance.client;

  static const _timeout = Duration(seconds: 15);
  static const _enquiryColumns =
      'id, reference, customer_name, customer_phone, order_id, message, '
      'status, assigned_to, created_by, reopened_by, resolved_at, created_at';
  static const _logColumns =
      'id, enquiry_id, channel, summary, customer_phone, actor_id, '
      'created_at, deleted_at, deleted_by';

  @override
  Future<List<Enquiry>> fetchEnquiries() async {
    final rows = await _supabase
        .from('enquiries')
        .select(_enquiryColumns)
        .order('created_at', ascending: false)
        .timeout(_timeout);
    return [for (final r in rows) _enquiryFromRow(r)];
  }

  @override
  Future<List<CommLogEntry>> fetchCommLog() async {
    final rows = await _supabase
        .from('communication_log')
        .select(_logColumns)
        .order('created_at', ascending: false)
        .timeout(_timeout);
    return [for (final r in rows) _logFromRow(r)];
  }

  @override
  Future<List<StaffAssignee>> fetchStaff() async {
    final rows = await _supabase
        .from('profiles')
        .select('id, full_name, active')
        .order('full_name', ascending: true)
        .timeout(_timeout);
    return [
      for (final r in rows)
        StaffAssignee(
          id: r['id'] as String,
          name: (r['full_name'] as String?)?.trim().isNotEmpty == true
              ? (r['full_name'] as String).trim()
              : 'Staff',
          active: r['active'] == true,
        ),
    ];
  }

  @override
  Future<Enquiry> createEnquiry({
    required String message,
    String? customerName,
    String? customerPhone,
    int? orderId,
    String? assignedTo,
  }) async {
    final row = await _supabase
        .from('enquiries')
        .insert({
          'message': message.trim(),
          'customer_name': _clean(customerName),
          'customer_phone': _clean(customerPhone),
          'order_id': orderId,
          'assigned_to': assignedTo,
        })
        .select(_enquiryColumns)
        .single()
        .timeout(_timeout);
    return _enquiryFromRow(row);
  }

  @override
  Future<Enquiry> resolveEnquiry(int id) async {
    final row = await _supabase
        .from('enquiries')
        .update({'status': 'resolved'})
        .eq('id', id)
        .select(_enquiryColumns)
        .single()
        .timeout(_timeout);
    return _enquiryFromRow(row);
  }

  @override
  Future<Enquiry> reopenEnquiry(int id, {required String actorId}) async {
    final row = await _supabase
        .from('enquiries')
        .update({'status': 'open', 'reopened_by': actorId})
        .eq('id', id)
        .select(_enquiryColumns)
        .single()
        .timeout(_timeout);
    return _enquiryFromRow(row);
  }

  @override
  Future<Enquiry> assignEnquiry(int id, String? staffId) async {
    final row = await _supabase
        .from('enquiries')
        .update({'assigned_to': staffId})
        .eq('id', id)
        .select(_enquiryColumns)
        .single()
        .timeout(_timeout);
    return _enquiryFromRow(row);
  }

  @override
  Future<CommLogEntry> addCommLog({
    int? enquiryId,
    required CommChannel channel,
    required String summary,
    String? customerPhone,
  }) async {
    final row = await _supabase
        .from('communication_log')
        .insert({
          'enquiry_id': enquiryId,
          'channel': channel.dbValue,
          'summary': summary.trim(),
          'customer_phone': _clean(customerPhone),
        })
        .select(_logColumns)
        .single()
        .timeout(_timeout);
    return _logFromRow(row);
  }

  @override
  Future<CommLogEntry> softDeleteCommLog(
    int id, {
    required String ownerId,
  }) async {
    final row = await _supabase
        .from('communication_log')
        .update({
          'deleted_at': DateTime.now().toUtc().toIso8601String(),
          'deleted_by': ownerId,
        })
        .eq('id', id)
        .select(_logColumns)
        .single()
        .timeout(_timeout);
    return _logFromRow(row);
  }

  @override
  Future<CommLogEntry> restoreCommLog(int id) async {
    final row = await _supabase
        .from('communication_log')
        .update({'deleted_at': null, 'deleted_by': null})
        .eq('id', id)
        .select(_logColumns)
        .single()
        .timeout(_timeout);
    return _logFromRow(row);
  }

  static String? _clean(String? value) {
    final trimmed = value?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }

  static Enquiry _enquiryFromRow(Map<String, dynamic> row) => Enquiry(
    id: (row['id'] as num).toInt(),
    reference: row['reference'] as String,
    customerName: row['customer_name'] as String?,
    customerPhone: row['customer_phone'] as String?,
    orderId: (row['order_id'] as num?)?.toInt(),
    message: row['message'] as String,
    status: row['status'] == 'resolved'
        ? EnquiryStatus.resolved
        : EnquiryStatus.open,
    assignedTo: row['assigned_to'] as String?,
    createdBy: row['created_by'] as String,
    reopenedBy: row['reopened_by'] as String?,
    resolvedAt: row['resolved_at'] == null
        ? null
        : DateTime.parse(row['resolved_at'] as String),
    createdAt: DateTime.parse(row['created_at'] as String),
  );

  static CommLogEntry _logFromRow(Map<String, dynamic> row) => CommLogEntry(
    id: (row['id'] as num).toInt(),
    enquiryId: (row['enquiry_id'] as num?)?.toInt(),
    channel: commChannelFromDb(row['channel'] as String?),
    summary: row['summary'] as String,
    customerPhone: row['customer_phone'] as String?,
    actorId: row['actor_id'] as String,
    createdAt: DateTime.parse(row['created_at'] as String),
    deletedAt: row['deleted_at'] == null
        ? null
        : DateTime.parse(row['deleted_at'] as String),
    deletedBy: row['deleted_by'] as String?,
  );
}
