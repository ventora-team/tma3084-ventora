import 'package:material_ui/material_ui.dart';

import '../../inventory/domain/unit_repository.dart';
import '../../inventory/presentation/manage_units_dialog.dart';
import '../data/menu_repository.dart';

// Matches the phone edit screen: Name, Category, Description, Unit, Stock,
// Remove by, Price, Save Changes.
class MenuItemFormScreen extends StatefulWidget {
  const MenuItemFormScreen({super.key, this.item});

  final MenuItem? item;

  @override
  State<MenuItemFormScreen> createState() => _MenuItemFormScreenState();
}

class _MenuItemFormScreenState extends State<MenuItemFormScreen> {
  final _repo = MenuRepository();
  late final _unitRepo = UnitRepository(isInUse: _repo.isUnitInUse);
  late final _name = TextEditingController(text: widget.item?.name ?? '');
  late final _description = TextEditingController(
    text: widget.item?.description ?? '',
  );
  late final _stock = TextEditingController(
    text: widget.item?.stock?.toString() ?? '',
  );
  late final _price = TextEditingController(
    text: widget.item?.price?.toStringAsFixed(2) ?? '',
  );
  late String _category = widget.item?.category ?? kMenuCategories.first;
  late String _unit = widget.item?.unit ?? _unitRepo.units.first;
  late DateTime? _removeBy = widget.item?.removeBy;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _stock.dispose();
    _price.dispose();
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

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Enter a name.')));
      return;
    }
    // TODO(OI-xx): which fields are required is not confirmed with the client.
    final item =
        widget.item ??
        MenuItem(
          id: _repo.nextId(),
          name: name,
          category: _category,
          unit: _unit,
        );
    item
      ..name = name
      ..category = _category
      ..description = _description.text.trim()
      ..unit = _unit
      ..stock = int.tryParse(_stock.text.trim())
      ..price = double.tryParse(_price.text.trim())
      ..removeBy = _removeBy;
    _repo.save(item);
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
              for (final c in kMenuCategories)
                DropdownMenuItem(value: c, child: Text(c)),
            ],
            onChanged: (v) => setState(() => _category = v ?? _category),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _description,
            decoration: const InputDecoration(labelText: 'Description'),
          ),
          const SizedBox(height: 12),
          // Key rebuilds the dropdown when the unit list changes.
          DropdownButtonFormField<String>(
            key: ValueKey(_unitRepo.units.join(',')),
            initialValue: _unit,
            decoration: const InputDecoration(labelText: 'Unit'),
            items: [
              for (final u in _unitRepo.units)
                DropdownMenuItem(value: u, child: Text(u)),
            ],
            onChanged: (v) => setState(() => _unit = v ?? _unit),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _manageUnits,
              icon: const Icon(Icons.tune),
              label: const Text('Manage units'),
            ),
          ),
          TextField(
            controller: _stock,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: 'Stock', suffixText: _unit),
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
          const SizedBox(height: 24),
          FilledButton(onPressed: _save, child: const Text('Save Changes')),
        ],
      ),
    );
  }
}
