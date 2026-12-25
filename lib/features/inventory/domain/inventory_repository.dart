import '../../menu/data/menu_repository.dart';

/// Placeholders until OI-2 is answered by the client.
const kLowStockLevel = 3;
const kExpiringWithinDays = 3;

class InventoryException implements Exception {
  InventoryException(this.message);
  final String message;

  @override
  String toString() => message;
}

enum BatchState { active, soldOut, expired }

class InventoryBatch {
  InventoryBatch({
    required this.id,
    required this.productId,
    required this.quantity,
    required this.receivedOn,
    required this.replaceBy,
  });

  final String id;
  final String productId;
  double quantity;
  final DateTime receivedOn;
  final DateTime replaceBy;
  bool removed = false;
}

/// Stores stock batches (FR-07). See data/batch_store.dart for the implementations.
abstract class BatchStore {
  /// Every batch, including removed ones, so the activity log can show them.
  Future<List<InventoryBatch>> fetchAll();

  Future<InventoryBatch> insert({
    required String productId,
    required double quantity,
    required DateTime receivedOn,
    required DateTime replaceBy,
  });

  /// Soft delete: the row stays for the activity log.
  Future<void> markRemoved(String batchId);
}

/// Stock is the sum of active batches (in date, quantity above zero).
/// Call [load] before reading stock; writes go to the store first.
class InventoryRepository {
  InventoryRepository(this._menu, this._store);

  final MenuRepository _menu;
  final BatchStore _store;

  final List<InventoryBatch> _batches = [];

  static DateTime today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  /// Loads every batch from the store into memory.
  Future<void> load() async {
    final loaded = await _store.fetchAll();
    _batches
      ..clear()
      ..addAll(loaded);
  }

  Future<List<MenuItem>> fetchProducts() => _menu.fetchItems();

  BatchState stateOf(InventoryBatch b) {
    if (b.replaceBy.isBefore(today())) return BatchState.expired;
    if (b.quantity <= 0) return BatchState.soldOut;
    return BatchState.active;
  }

  List<InventoryBatch> _live(String productId) =>
      _batches.where((b) => b.productId == productId && !b.removed).toList()
        ..sort((a, b) => a.replaceBy.compareTo(b.replaceBy));

  List<InventoryBatch> activeBatches(String productId) =>
      _live(productId).where((b) => stateOf(b) == BatchState.active).toList();

  List<InventoryBatch> inactiveBatches(String productId) =>
      _live(productId).where((b) => stateOf(b) != BatchState.active).toList();

  double stockFor(String productId) =>
      activeBatches(productId).fold<double>(0.0, (sum, b) => sum + b.quantity);

  bool isLowStock(String productId) {
    final s = stockFor(productId);
    return s > 0 && s <= kLowStockLevel;
  }

  bool isExpiringSoon(String productId) {
    final limit = today().add(const Duration(days: kExpiringWithinDays));
    return activeBatches(productId).any((b) => !b.replaceBy.isAfter(limit));
  }

  Future<void> addBatch({
    required String productId,
    required double quantity,
    required DateTime receivedOn,
    required DateTime replaceBy,
  }) async {
    if (quantity <= 0) {
      throw InventoryException('Quantity must be more than 0.');
    }
    if (replaceBy.isBefore(receivedOn)) {
      throw InventoryException(
        'Replace-by must be on or after the received date.',
      );
    }
    final batch = await _store.insert(
      productId: productId,
      quantity: quantity,
      receivedOn: receivedOn,
      replaceBy: replaceBy,
    );
    _batches.add(batch);
  }

  /// Soft delete: the row stays for the activity log.
  Future<void> removeBatch(String batchId) async {
    await _store.markRemoved(batchId);
    for (final b in _batches) {
      if (b.id == batchId) b.removed = true;
    }
  }
}
