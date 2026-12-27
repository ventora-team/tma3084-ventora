import 'package:material_ui/material_ui.dart';

import '../../inventory/domain/unit_repository.dart';
import '../../inventory/presentation/manage_units_dialog.dart';
import '../data/category_store.dart';
import '../data/menu_repository.dart';
import '../domain/category_repository.dart';

// Matches the phone edit screen: Name, Category, Description, Unit,
// Remove by, Price, Save Changes. Stock comes from batches (Inventory), not here.
class MenuItemFormScreen extends StatefulWidget {
  const MenuItemFormScreen({super.key, this.item, this.categoryStore});

  final MenuItem? item;

  /// Optional, for tests. Defaults to the Supabase-backed store.
  final CategoryStore? categoryStore;

  @override
  State<MenuItemFormScreen> createState() => _MenuItemFormScreenState();
}

class _MenuItemFormScreenState extends State<MenuItemFormScreen> {
  final _repo = MenuRepository();
  late final _unitRepo = UnitRepository(isInUse: _repo.isUnitInUse);
  // Must be declared before _category, which reads it.
  late final _categoryRepo = CategoryRepository(
    menu: _repo,
    store: widget.categoryStore ?? SupabaseCategoryStore(),
  );
  late final _name = TextEditingController(text: widget.item?.name ?? '');
  late final _description = TextEditingController(
    text: widget.item?.description ?? '',
  );
  late final _price = TextEditingController(
    text: widget.item?.priceSen == null
        ? ''
        : formatPriceSen(widget.item!.priceSen!),
  );
  late final _points = TextEditingController(
    text: '${widget.item?.pointsValue ?? 0}',
  );
  // Until the categories load, a new item shows Unassigned; see _loadCategories.
  late String _category = widget.item?.category ?? kUnassignedCategory;
  late String _unit = widget.item?.unit ?? defaultUnitFor(_category);
  late DateTime? _removeBy = widget.item?.removeBy;

  // Once the user picks a unit, changing the category stops overriding it.
  bool _unitChosenByUser = false;

  // True when editing an existing item and its unit has been changed.
  bool get _unitChanged => widget.item != null && _unit != widget.item!.unit;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    await _categoryRepo.load();
    if (!mounted) return;
    setState(() {
      if (widget.item == null) {
        _category = _categoryRepo.categories.first;
        if (!_unitChosenByUser) _unit = defaultUnitFor(_category);
      }
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _price.dispose();
    _points.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _removeBy ?? now,
      firstDate: now,
      lastDate: DateTime(now.year + 2),
    );
    if (picked != null) setState(() => _removeBy = picked);
  }

  Future<void> _manageUnits() async {
    await showManageUnits(context, _unitRepo);
    if (!mounted) return;
    // If the selected unit was removed, fall back to the first unit.
    setState(() {
      if (!_unitRepo.units.contains(_unit)) _unit = _unitRepo.units.first;
    });
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Enter a name.')));
      return;
    }
    final priceText = _price.text.trim();
    final priceSen = priceText.isEmpty ? null : parsePriceSen(priceText);
    if (priceText.isNotEmpty && priceSen == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Enter a valid price.')));
      return;
    }
    final pointsValue = int.tryParse(
      _points.text.trim().isEmpty ? '0' : _points.text.trim(),
    );
    if (pointsValue == null || pointsValue < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter whole points, 0 or more.')),
      );
      return;
    }
    // TODO(OI-xx): which fields are required is not confirmed with the client.
    final item =
        widget.item ??
        MenuItem(id: '', name: name, category: _category, unit: _unit);
    item
      ..name = name
      ..category = _category
      ..description = _description.text.trim()
      ..unit = _unit
      ..priceSen = priceSen
      ..pointsValue = pointsValue
      ..removeBy = _removeBy;
    try {
      await _repo.save(item);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not save: $e')));
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final d = _removeBy;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.item == null ? 'New menu item' : 'Edit menu item'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Name'),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _category,
            decoration: const InputDecoration(labelText: 'Category'),
            items: [
              for (final c in {..._categoryRepo.categories, _category})
                DropdownMenuItem(value: c, child: Text(c)),
            ],
            onChanged: (v) => setState(() {
              _category = v ?? _category;
              // New items follow the category's default unit until the user picks one.
              if (!_unitChosenByUser && widget.item == null) {
                _unit = defaultUnitFor(_category);
              }
            }),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _description,
            decoration: const InputDecoration(labelText: 'Description'),
          ),
          const SizedBox(height: 12),
          // Key includes the selected unit, so the dropdown rebuilds when
          // the category changes it, and when the unit list changes.
          DropdownButtonFormField<String>(
            key: ValueKey('$_unit|${_unitRepo.units.join(',')}'),
            initialValue: _unit,
            decoration: InputDecoration(
              labelText: 'Unit',
              helperText: _unitChanged
                  ? 'Changing the unit does not convert existing stock.'
                  : null,
            ),
            items: [
              for (final u in _unitRepo.units)
                DropdownMenuItem(value: u, child: Text(u)),
            ],
            onChanged: (v) => setState(() {
              _unit = v ?? _unit;
              _unitChosenByUser = true;
            }),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _manageUnits,
              icon: const Icon(Icons.tune),
              label: const Text('Manage units'),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _pickDate,
            icon: const Icon(Icons.event),
            label: Text(
              d == null
                  ? 'Remove by: choose date'
                  : 'Remove by: ${d.day}/${d.month}/${d.year}',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _price,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Price'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _points,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Points per unit (loyalty)',
              helperText: 'Whole points earned per unit when the order is completed. 0 for none.',
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(onPressed: _save, child: const Text('Save Changes')),
        ],
      ),
    );
  }
}
