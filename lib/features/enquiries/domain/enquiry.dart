import 'package:flutter/foundation.dart';

/// Retention policy note from SRS v0.2 Table 3.17 (FR-17).
const enquiryRetentionNote =
    'Communication history is archived after 12 months. '
    'WhatsApp status updates are kept for 3 months.';

/// Days a soft-deleted communication log entry stays in Trash before purge.
const commLogTrashDays = 30;

final _enquiryRefPattern = RegExp(r'^ENQ-\d{4}-\d{2}-\d{4}$');

/// Returns true when [reference] matches `ENQ-YYYY-MM-XXXX`.
bool isValidEnquiryReference(String reference) =>
    _enquiryRefPattern.hasMatch(reference.trim());

/// Builds an enquiry reference in `ENQ-YYYY-MM-XXXX` format.
String formatEnquiryReference(DateTime at, int sequence) {
  final year = at.year.toString().padLeft(4, '0');
  final month = at.month.toString().padLeft(2, '0');
  final seq = sequence.toString().padLeft(4, '0');
  return 'ENQ-$year-$month-$seq';
}

enum EnquiryStatus { open, resolved }

enum CommChannel { ai, template, whatsapp }

extension CommChannelLabel on CommChannel {
  String get label => switch (this) {
    CommChannel.ai => 'AI',
    CommChannel.template => 'Template',
    CommChannel.whatsapp => 'WhatsApp',
  };

  String get dbValue => name;
}

CommChannel commChannelFromDb(String? raw) => switch (raw) {
  'ai' => CommChannel.ai,
  'template' => CommChannel.template,
  _ => CommChannel.whatsapp,
};

class StaffAssignee {
  const StaffAssignee({
    required this.id,
    required this.name,
    this.active = true,
  });

  final String id;
  final String name;
  final bool active;
}

class Enquiry {
  const Enquiry({
    required this.id,
    required this.reference,
    required this.message,
    required this.status,
    required this.createdBy,
    required this.createdAt,
    this.customerName,
    this.customerPhone,
    this.orderId,
    this.assignedTo,
    this.reopenedBy,
    this.resolvedAt,
  });

  final int id;
  final String reference;
  final String message;
  final EnquiryStatus status;
  final String createdBy;
  final DateTime createdAt;
  final String? customerName;
  final String? customerPhone;
  final int? orderId;
  final String? assignedTo;
  final String? reopenedBy;
  final DateTime? resolvedAt;

  bool get isOpen => status == EnquiryStatus.open;
  bool get isResolved => status == EnquiryStatus.resolved;

  Enquiry copyWith({
    EnquiryStatus? status,
    Object? assignedTo = _unset,
    Object? reopenedBy = _unset,
    Object? resolvedAt = _unset,
  }) {
    return Enquiry(
      id: id,
      reference: reference,
      message: message,
      status: status ?? this.status,
      createdBy: createdBy,
      createdAt: createdAt,
      customerName: customerName,
      customerPhone: customerPhone,
      orderId: orderId,
      assignedTo: identical(assignedTo, _unset)
          ? this.assignedTo
          : assignedTo as String?,
      reopenedBy: identical(reopenedBy, _unset)
          ? this.reopenedBy
          : reopenedBy as String?,
      resolvedAt: identical(resolvedAt, _unset)
          ? this.resolvedAt
          : resolvedAt as DateTime?,
    );
  }
}

const _unset = Object();

class CommLogEntry {
  const CommLogEntry({
    required this.id,
    required this.channel,
    required this.summary,
    required this.actorId,
    required this.createdAt,
    this.enquiryId,
    this.customerPhone,
    this.deletedAt,
    this.deletedBy,
  });

  final int id;
  final int? enquiryId;
  final CommChannel channel;
  final String summary;
  final String? customerPhone;
  final String actorId;
  final DateTime createdAt;
  final DateTime? deletedAt;
  final String? deletedBy;

  bool get isDeleted => deletedAt != null;

  int? daysLeftInTrash(DateTime now) {
    final deleted = deletedAt;
    if (deleted == null) return null;
    final expires = deleted.add(const Duration(days: commLogTrashDays));
    final remaining = expires.difference(now).inDays;
    return remaining < 0 ? 0 : remaining;
  }

  CommLogEntry copyWith({
    Object? deletedAt = _unset,
    Object? deletedBy = _unset,
  }) {
    return CommLogEntry(
      id: id,
      enquiryId: enquiryId,
      channel: channel,
      summary: summary,
      customerPhone: customerPhone,
      actorId: actorId,
      createdAt: createdAt,
      deletedAt: identical(deletedAt, _unset)
          ? this.deletedAt
          : deletedAt as DateTime?,
      deletedBy: identical(deletedBy, _unset)
          ? this.deletedBy
          : deletedBy as String?,
    );
  }
}

/// Persistence boundary for enquiries and communication history (FR-17).
abstract class EnquiryStore {
  Future<List<Enquiry>> fetchEnquiries();
  Future<List<CommLogEntry>> fetchCommLog();
  Future<List<StaffAssignee>> fetchStaff();
  Future<Enquiry> createEnquiry({
    required String message,
    String? customerName,
    String? customerPhone,
    int? orderId,
    String? assignedTo,
  });
  Future<Enquiry> resolveEnquiry(int id);
  Future<Enquiry> reopenEnquiry(int id, {required String actorId});
  Future<Enquiry> assignEnquiry(int id, String? staffId);
  Future<CommLogEntry> addCommLog({
    int? enquiryId,
    required CommChannel channel,
    required String summary,
    String? customerPhone,
  });
  Future<CommLogEntry> softDeleteCommLog(int id, {required String ownerId});
  Future<CommLogEntry> restoreCommLog(int id);
}

/// In-memory store for tests and offline previews.
class MemoryEnquiryStore implements EnquiryStore {
  MemoryEnquiryStore({
    List<Enquiry>? enquiries,
    List<CommLogEntry>? commLog,
    List<StaffAssignee>? staff,
    this.currentUserId = 'staff-1',
    DateTime Function()? now,
  }) : _enquiries = List.of(enquiries ?? const []),
       _commLog = List.of(commLog ?? const []),
       _staff = List.of(staff ?? const []),
       _now = now ?? DateTime.now;

  final List<Enquiry> _enquiries;
  final List<CommLogEntry> _commLog;
  final List<StaffAssignee> _staff;
  final String currentUserId;
  final DateTime Function() _now;
  int _nextEnquiryId = 1;
  int _nextSeq = 1;
  int _nextLogId = 1;

  @override
  Future<List<Enquiry>> fetchEnquiries() async => List.unmodifiable(_enquiries);

  @override
  Future<List<CommLogEntry>> fetchCommLog() async =>
      List.unmodifiable(_commLog);

  @override
  Future<List<StaffAssignee>> fetchStaff() async => List.unmodifiable(_staff);

  @override
  Future<Enquiry> createEnquiry({
    required String message,
    String? customerName,
    String? customerPhone,
    int? orderId,
    String? assignedTo,
  }) async {
    final now = _now();
    final created = Enquiry(
      id: _nextEnquiryId++,
      reference: formatEnquiryReference(now, _nextSeq++),
      message: message.trim(),
      status: EnquiryStatus.open,
      createdBy: currentUserId,
      createdAt: now,
      customerName: _clean(customerName),
      customerPhone: _clean(customerPhone),
      orderId: orderId,
      assignedTo: assignedTo,
    );
    _enquiries.insert(0, created);
    return created;
  }

  @override
  Future<Enquiry> resolveEnquiry(int id) async {
    final i = _enquiries.indexWhere((e) => e.id == id);
    if (i < 0) throw StateError('Enquiry not found');
    final updated = _enquiries[i].copyWith(
      status: EnquiryStatus.resolved,
      resolvedAt: _now(),
    );
    _enquiries[i] = updated;
    return updated;
  }

  @override
  Future<Enquiry> reopenEnquiry(int id, {required String actorId}) async {
    final i = _enquiries.indexWhere((e) => e.id == id);
    if (i < 0) throw StateError('Enquiry not found');
    final updated = _enquiries[i].copyWith(
      status: EnquiryStatus.open,
      reopenedBy: actorId,
      resolvedAt: null,
    );
    _enquiries[i] = updated;
    return updated;
  }

  @override
  Future<Enquiry> assignEnquiry(int id, String? staffId) async {
    final i = _enquiries.indexWhere((e) => e.id == id);
    if (i < 0) throw StateError('Enquiry not found');
    final updated = _enquiries[i].copyWith(assignedTo: staffId);
    _enquiries[i] = updated;
    return updated;
  }

  /// Mirrors the DB trigger that clears open enquiries when staff deactivate.
  void deactivateStaff(String staffId) {
    final si = _staff.indexWhere((s) => s.id == staffId);
    if (si >= 0) {
      final s = _staff[si];
      _staff[si] = StaffAssignee(id: s.id, name: s.name, active: false);
    }
    for (var i = 0; i < _enquiries.length; i++) {
      final e = _enquiries[i];
      if (e.assignedTo == staffId && e.isOpen) {
        _enquiries[i] = e.copyWith(assignedTo: null);
      }
    }
  }

  @override
  Future<CommLogEntry> addCommLog({
    int? enquiryId,
    required CommChannel channel,
    required String summary,
    String? customerPhone,
  }) async {
    final created = CommLogEntry(
      id: _nextLogId++,
      enquiryId: enquiryId,
      channel: channel,
      summary: summary.trim(),
      customerPhone: _clean(customerPhone),
      actorId: currentUserId,
      createdAt: _now(),
    );
    _commLog.insert(0, created);
    return created;
  }

  @override
  Future<CommLogEntry> softDeleteCommLog(
    int id, {
    required String ownerId,
  }) async {
    final i = _commLog.indexWhere((e) => e.id == id);
    if (i < 0) throw StateError('History entry not found');
    final updated = _commLog[i].copyWith(deletedAt: _now(), deletedBy: ownerId);
    _commLog[i] = updated;
    return updated;
  }

  @override
  Future<CommLogEntry> restoreCommLog(int id) async {
    final i = _commLog.indexWhere((e) => e.id == id);
    if (i < 0) throw StateError('History entry not found');
    final updated = _commLog[i].copyWith(deletedAt: null, deletedBy: null);
    _commLog[i] = updated;
    return updated;
  }

  static String? _clean(String? value) {
    final trimmed = value?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }
}

/// Holds loaded enquiries, communication history, and staff options (FR-17).
class EnquiryBox extends ChangeNotifier {
  EnquiryBox([EnquiryStore? store]) : _store = store ?? MemoryEnquiryStore();

  final EnquiryStore _store;
  final List<Enquiry> _enquiries = [];
  final List<CommLogEntry> _commLog = [];
  final List<StaffAssignee> _staff = [];
  bool loading = false;
  bool loaded = false;
  String? loadError;

  List<Enquiry> get enquiries => List.unmodifiable(_enquiries);
  List<CommLogEntry> get commLog => List.unmodifiable(_commLog);
  List<StaffAssignee> get staff => List.unmodifiable(_staff);
  List<StaffAssignee> get activeStaff =>
      List.unmodifiable(_staff.where((s) => s.active));

  String staffName(String? id) {
    if (id == null) return 'Unassigned';
    for (final s in _staff) {
      if (s.id == id) return s.name;
    }
    return 'Staff';
  }

  Future<void> load() async {
    loading = true;
    loadError = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        _store.fetchEnquiries(),
        _store.fetchCommLog(),
        _store.fetchStaff(),
      ]);
      _enquiries
        ..clear()
        ..addAll(results[0] as List<Enquiry>);
      _commLog
        ..clear()
        ..addAll(results[1] as List<CommLogEntry>);
      _staff
        ..clear()
        ..addAll(results[2] as List<StaffAssignee>);
      loaded = true;
    } catch (_) {
      loadError = 'Could not load enquiries. Check your connection.';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<Enquiry> createEnquiry({
    required String message,
    String? customerName,
    String? customerPhone,
    int? orderId,
    String? assignedTo,
  }) async {
    final created = await _store.createEnquiry(
      message: message,
      customerName: customerName,
      customerPhone: customerPhone,
      orderId: orderId,
      assignedTo: assignedTo,
    );
    _enquiries.insert(0, created);
    notifyListeners();
    return created;
  }

  Future<void> resolve(int id) async {
    final updated = await _store.resolveEnquiry(id);
    _replaceEnquiry(updated);
  }

  Future<void> reopen(
    int id, {
    required bool isManager,
    required String actorId,
  }) async {
    if (!isManager) {
      throw StateError('Only Owner or Admin can reopen a resolved enquiry.');
    }
    final updated = await _store.reopenEnquiry(id, actorId: actorId);
    _replaceEnquiry(updated);
  }

  Future<void> assign(
    int id,
    String? staffId, {
    required bool isManager,
  }) async {
    if (!isManager) {
      throw StateError('Only Owner or Admin can assign enquiries.');
    }
    final updated = await _store.assignEnquiry(id, staffId);
    _replaceEnquiry(updated);
  }

  Future<void> addCommLog({
    int? enquiryId,
    required CommChannel channel,
    required String summary,
    String? customerPhone,
  }) async {
    final created = await _store.addCommLog(
      enquiryId: enquiryId,
      channel: channel,
      summary: summary,
      customerPhone: customerPhone,
    );
    _commLog.insert(0, created);
    notifyListeners();
  }

  Future<void> softDeleteCommLog(
    int id, {
    required bool isStrictOwner,
    required String ownerId,
  }) async {
    if (!isStrictOwner) {
      throw StateError('Only the Owner can delete communication history.');
    }
    final updated = await _store.softDeleteCommLog(id, ownerId: ownerId);
    _replaceLog(updated);
  }

  Future<void> restoreCommLog(int id, {required bool isStrictOwner}) async {
    if (!isStrictOwner) {
      throw StateError('Only the Owner can restore communication history.');
    }
    final updated = await _store.restoreCommLog(id);
    _replaceLog(updated);
  }

  void _replaceEnquiry(Enquiry updated) {
    final i = _enquiries.indexWhere((e) => e.id == updated.id);
    if (i >= 0) _enquiries[i] = updated;
    notifyListeners();
  }

  void _replaceLog(CommLogEntry updated) {
    final i = _commLog.indexWhere((e) => e.id == updated.id);
    if (i >= 0) _commLog[i] = updated;
    notifyListeners();
  }

  void clearLocal() {
    _enquiries.clear();
    _commLog.clear();
    _staff.clear();
    loading = false;
    loaded = false;
    loadError = null;
    notifyListeners();
  }
}
