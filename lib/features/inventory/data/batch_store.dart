import 'package:supabase_flutter/supabase_flutter.dart';

import '../../menu/data/menu_repository.dart';
import '../domain/inventory_repository.dart';

/// Reads and writes `public.inventory_batch` (FR-07).
class SupabaseBatchStore implements BatchStore {
  SupabaseBatchStore([SupabaseClient? client]) : _client = client;

  final SupabaseClient? _client;

  SupabaseClient get _supabase => _client ?? Supabase.instance.client;

  static const _timeout = Duration(seconds: 15);
  static const _columns =
      'id, product_id, quantity, received_on, replace_by, removed_at, early_status';

  @override
  Future<List<InventoryBatch>> fetchAll() async {
    final rows = await _supabase
        .from('inventory_batch')
        .select(_columns)
        .order('replace_by', ascending: true)
        .timeout(_timeout);
    return [for (final row in rows) _fromRow(row)];
  }

  @override
  Future<InventoryBatch> insert({
    required String productId,
    required double quantity,
    required DateTime receivedOn,
    required DateTime replaceBy,
  }) async {
    final row = await _supabase
        .from('inventory_batch')
        .insert({
          'product_id': int.parse(productId),
          'quantity': quantity,
          'received_on': MenuRepository.dateOnly(receivedOn),
          'replace_by': MenuRepository.dateOnly(replaceBy),
          'created_by': _supabase.auth.currentUser?.id,
        })
        .select(_columns)
        .single()
        .timeout(_timeout);
    return _fromRow(row);
  }

  @override
  Future<void> markRemoved(String batchId) async {
    await _supabase
        .from('inventory_batch')
        .update({
          'removed_at': DateTime.now().toUtc().toIso8601String(),
          'removed_by': _supabase.auth.currentUser?.id,
        })
        .eq('id', batchId)
        .timeout(_timeout);
  }

  @override
  Future<void> markEarly(String batchId, String status) async {
    await _supabase
        .rpc(
          'mark_batch_early',
          params: {'p_batch': batchId, 'p_status': status},
        )
        .timeout(_timeout);
  }

  @override
  Future<void> restore(String batchId) async {
    await _supabase
        .rpc('restore_batch', params: {'p_batch': batchId})
        .timeout(_timeout);
  }

  static InventoryBatch _fromRow(Map<String, dynamic> row) {
    final batch = InventoryBatch(
      id: row['id'] as String,
      productId: '${row['product_id']}',
      quantity: (row['quantity'] as num).toDouble(),
      receivedOn: DateTime.parse(row['received_on'] as String),
      replaceBy: DateTime.parse(row['replace_by'] as String),
    );
    batch.removed = row['removed_at'] != null;
    batch.earlyStatus = row['early_status'] as String?;
    return batch;
  }
}

/// Batches kept in memory, for tests. Starts with sample stock.
class MemoryBatchStore implements BatchStore {
  MemoryBatchStore() : _batches = _seed();

  final List<InventoryBatch> _batches;
  int _nextId = 100;

  static List<InventoryBatch> _seed() {
    final t = InventoryRepository.today();
    DateTime d(int days) => t.add(Duration(days: days));
    return [
      InventoryBatch(
        id: 'B1',
        productId: 'M1',
        quantity: 3,
        receivedOn: d(-5),
        replaceBy: d(2),
      ),
      InventoryBatch(
        id: 'B2',
        productId: 'M1',
        quantity: 23,
        receivedOn: d(0),
        replaceBy: d(10),
      ),
      InventoryBatch(
        id: 'B3',
        productId: 'M2',
        quantity: 2,
        receivedOn: d(-10),
        replaceBy: d(-1),
      ),
      InventoryBatch(
        id: 'B4',
        productId: 'M2',
        quantity: 12,
        receivedOn: d(0),
        replaceBy: d(20),
      ),
      InventoryBatch(
        id: 'B5',
        productId: 'M3',
        quantity: 0,
        receivedOn: d(-3),
        replaceBy: d(6),
      ),
    ];
  }

  @override
  Future<List<InventoryBatch>> fetchAll() async => List.of(_batches);

  @override
  Future<InventoryBatch> insert({
    required String productId,
    required double quantity,
    required DateTime receivedOn,
    required DateTime replaceBy,
  }) async {
    final batch = InventoryBatch(
      id: 'B${_nextId++}',
      productId: productId,
      quantity: quantity,
      receivedOn: receivedOn,
      replaceBy: replaceBy,
    );
    _batches.add(batch);
    return batch;
  }

  @override
  Future<void> markRemoved(String batchId) async {
    for (final b in _batches) {
      if (b.id == batchId) b.removed = true;
    }
  }

  @override
  Future<void> markEarly(String batchId, String status) async {
    for (final b in _batches) {
      if (b.id == batchId) b.earlyStatus = status;
    }
  }

  @override
  Future<void> restore(String batchId) async {
    for (final b in _batches) {
      if (b.id == batchId) b.earlyStatus = null;
    }
  }
}
