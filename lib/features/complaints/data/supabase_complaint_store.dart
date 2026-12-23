import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/complaint_box.dart';

/// Reads and writes complaints in Supabase (`public.complaints`).
class SupabaseComplaintStore implements ComplaintStore {
  SupabaseComplaintStore([SupabaseClient? client]) : _client = client;

  final SupabaseClient? _client;

  SupabaseClient get _supabase => _client ?? Supabase.instance.client;

  @override
  Future<List<Complaint>> fetchAll() async {
    final rows = await _supabase
        .from('complaints')
        .select(
          'id, message, flagged_by, flagged_at, status, handled_at, '
          'flagger:profiles!complaints_flagged_by_fkey(full_name, username)',
        )
        .order('flagged_at', ascending: false)
        .timeout(const Duration(seconds: 15));

    return [for (final row in rows) _fromRow(row)];
  }

  @override
  Future<Complaint?> add(String message, {required bool byHand}) async {
    // Staff only have INSERT permission (no SELECT), so do not chain .select().
    await _supabase
        .from('complaints')
        .insert({'message': message, 'flagged_by': byHand ? 'staff' : 'ai'})
        .timeout(const Duration(seconds: 15));
    return null;
  }

  @override
  Future<DateTime> markHandled(Complaint complaint) async {
    final id = complaint.id;
    if (id == null) {
      throw StateError('Complaint has no database id');
    }
    final handledAt = DateTime.now().toUtc();
    final userId = _supabase.auth.currentUser?.id;
    await _supabase
        .from('complaints')
        .update({
          'status': 'handled',
          'handled_at': handledAt.toIso8601String(),
          'handled_by': ?userId,
        })
        .eq('id', id)
        .timeout(const Duration(seconds: 15));
    return handledAt.toLocal();
  }

  @override
  Future<void> release(Complaint complaint) async {
    final id = complaint.id;
    if (id == null) {
      throw StateError('Complaint has no database id');
    }
    final updated = await _supabase
        .from('complaints')
        .update({'status': 'released'})
        .eq('id', id)
        .select('id')
        .timeout(const Duration(seconds: 15));
    if (updated.isEmpty) {
      throw StateError(
        'Could not release complaint: not allowed or row not found.',
      );
    }
    await _supabase
        .rpc(
          'log_event',
          params: {
            'p_type': 'complaint_release',
            'p_summary': 'Released complaint #$id to reply flow',
          },
        )
        .timeout(const Duration(seconds: 5));
  }

  static Complaint _fromRow(Map<String, dynamic> row) {
    final flagger = row['flagger'];
    String? flaggerName;
    if (flagger is Map) {
      final fullName = flagger['full_name'] as String?;
      final username = flagger['username'] as String?;
      if (fullName != null && fullName.trim().isNotEmpty) {
        flaggerName = fullName.trim();
      } else if (username != null && username.trim().isNotEmpty) {
        flaggerName = username.trim();
      }
    }
    final handledRaw = row['handled_at'] as String?;
    return Complaint(
      row['message'] as String,
      id: (row['id'] as num?)?.toInt(),
      byHand: row['flagged_by'] == 'staff',
      flaggedByName: flaggerName,
      at: DateTime.parse(row['flagged_at'] as String).toLocal(),
      status: switch (row['status']) {
        'handled' => ComplaintStatus.handled,
        'released' => ComplaintStatus.released,
        _ => ComplaintStatus.newComplaint,
      },
      handledAt: handledRaw != null
          ? DateTime.parse(handledRaw).toLocal()
          : null,
    );
  }
}
