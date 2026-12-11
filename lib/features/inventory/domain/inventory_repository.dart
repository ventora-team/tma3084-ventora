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

/// Stock is the sum of active batches (in date, quantity above zero).
/// In-memory for now, like MenuRepository. Swap for Supabase later.
class InventoryRepository {
  InventoryRepository(this._menu);

  final MenuRepository _menu;

  // Static so the list is shared across screens, like MenuRepository.
  static final List<InventoryBatch> _batches = _seed();
  static int _nextBatch = 100;

  static DateTime today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  static List<InventoryBatch> _seed() {
    final t = today();
    DateTime d(int days) => t.add(Duration(days: days));
    // Sample data only.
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
    _batches.add(
      InventoryBatch(
        id: 'B${_nextBatch++}',
        productId: productId,
        quantity: quantity,
        receivedOn: receivedOn,
        replaceBy: replaceBy,
      ),
    );
  }

  /// Soft delete: the row stays for the activity log.
  Future<void> removeBatch(String batchId) async {
    for (final b in _batches) {
      if (b.id == batchId) b.removed = true;
    }
  }
}
