import 'package:flutter/foundation.dart';

enum ComplaintStatus { newComplaint, handled, released }

class Complaint {
  Complaint(
    this.message, {
    required this.byHand,
    this.id,
    this.flaggedByName,
    DateTime? at,
    this.status = ComplaintStatus.newComplaint,
    this.handledAt,
  }) : at = at ?? DateTime.now();

  final int? id;
  final String message;

  /// True when staff flagged it, false when the app flagged it.
  final bool byHand;
  final String? flaggedByName;
  final DateTime at;
  ComplaintStatus status;
  DateTime? handledAt;

  String get flaggedByLabel {
    if (!byHand) return 'Flagged by AI';
    final name = flaggedByName?.trim();
    if (name != null && name.isNotEmpty) return 'Flagged by $name';
    return 'Flagged by staff';
  }
}

/// Storage backend for complaints. Defaults to in-memory for tests.
abstract interface class ComplaintStore {
  Future<List<Complaint>> fetchAll();
  Future<Complaint?> add(String message, {required bool byHand});
  Future<DateTime> markHandled(Complaint complaint);
  Future<void> release(Complaint complaint);
}

class MemoryComplaintStore implements ComplaintStore {
  final List<Complaint> _items = [];
  int _nextId = 1;

  @override
  Future<List<Complaint>> fetchAll() async => List.of(_items);

  @override
  Future<Complaint?> add(String message, {required bool byHand}) async {
    final complaint = Complaint(message, byHand: byHand, id: _nextId++);
    _items.insert(0, complaint);
    return complaint;
  }

  @override
  Future<DateTime> markHandled(Complaint complaint) async {
    final now = DateTime.now();
    complaint.status = ComplaintStatus.handled;
    complaint.handledAt = now;
    return now;
  }

  @override
  Future<void> release(Complaint complaint) async {
    complaint.status = ComplaintStatus.released;
  }
}

class ComplaintBox extends ChangeNotifier {
  ComplaintBox({ComplaintStore? store, this.onReleaseLogged})
    : _store = store ?? MemoryComplaintStore();

  final ComplaintStore _store;
  final Future<void> Function(Complaint complaint)? onReleaseLogged;
  final List<Complaint> items = [];
  bool loading = false;
  String? loadError;

  int get newCount =>
      items.where((c) => c.status == ComplaintStatus.newComplaint).length;

  Future<void> load() async {
    loading = true;
    loadError = null;
    notifyListeners();
    try {
      final fetched = await _store.fetchAll();
      items
        ..clear()
        ..addAll(fetched);
    } catch (_) {
      loadError =
          'Could not load complaints. Check your connection and try again.';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> add(String message, {required bool byHand}) async {
    final saved = await _store.add(message, byHand: byHand);
    items.insert(0, saved ?? Complaint(message, byHand: byHand));
    notifyListeners();
  }

  Future<void> markHandled(Complaint c) async {
    final handledAt = await _store.markHandled(c);
    c.status = ComplaintStatus.handled;
    c.handledAt = handledAt;
    notifyListeners();
  }

  /// Marks a wrongly flagged message as released (keeps row) and logs the event.
  Future<String> release(Complaint c) async {
    await _store.release(c);
    c.status = ComplaintStatus.released;
    final log = onReleaseLogged;
    if (log != null) {
      await log(c);
    }
    notifyListeners();
    return c.message;
  }

  void clearLocal() {
    items.clear();
    loading = false;
    loadError = null;
    notifyListeners();
  }
}
