class UnitException implements Exception {
  UnitException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Suggested unit for a new product. Only a starting point; the user can change it.
/// TODO(OI-xx): confirm default units per category with the client.
const kDefaultUnitByCategory = {
  'Cake': 'pcs',
  'Cookie': 'kg',
  'Limited': 'pcs',
  'Special': 'pcs',
};

String defaultUnitFor(String category) =>
    kDefaultUnitByCategory[category] ?? 'pcs';

/// Units a product can use (kg, pcs, ...).
/// In-memory for now, like MenuRepository. Swap the bodies for Supabase
/// calls on public.units when the menu is wired to the database.
class UnitRepository {
  UnitRepository({required this.isInUse});

  /// Returns true if any product uses this unit.
  final bool Function(String unit) isInUse;

  // Static so every screen shares one list, like MenuRepository's items.
  static final List<String> _units = ['kg', 'pcs'];

  List<String> get units => List.unmodifiable(_units);

  Future<List<String>> fetchUnits() async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    return units;
  }

  Future<void> addUnit(String raw) async {
    final code = raw.trim().toLowerCase();
    if (code.isEmpty) {
      throw UnitException('Enter a unit, e.g. box.');
    }
    if (!RegExp(r'^[a-z]{1,10}$').hasMatch(code)) {
      throw UnitException('Use letters only, up to 10 characters.');
    }
    if (_units.contains(code)) {
      throw UnitException('"$code" is already in the list.');
    }
    _units.add(code);
  }

  Future<void> removeUnit(String code) async {
    if (_units.length <= 1) {
      throw UnitException('Keep at least one unit.');
    }
    if (isInUse(code)) {
      throw UnitException(
        '"$code" is used by a product. Change those products first.',
      );
    }
    _units.remove(code);
  }
}
