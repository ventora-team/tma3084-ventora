import 'package:material_ui/material_ui.dart';

import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/menu_photo_store.dart';
import '../../inventory/domain/unit_repository.dart';
import '../../inventory/presentation/manage_units_dialog.dart';
import '../data/category_store.dart';
import '../data/menu_repository.dart';
import '../domain/category_repository.dart';

// Matches the phone edit screen: Name, Category, Description, Unit,
// Remove by, Sizes, Save Changes. Stock comes from batches (Inventory), not here.
class MenuItemFormScreen extends StatefulWidget {
  const MenuItemFormScreen({super.key, this.item, this.categoryStore});

  final MenuItem? item;

  /// Optional, for tests. Defaults to the Supabase-backed store.
  final CategoryStore? categoryStore;

  @override
  State<MenuItemFormScreen> createState() => _MenuItemFormScreenState();
}

/// Editable copy of one size. Kept apart from the cached MenuItem so a
/// cancelled edit changes nothing.
class _SizeDraft {
  _SizeDraft(ProductSize? s)
    : id = s?.id,
      active = s?.active ?? true,
      basis = s?.pricingBasis ?? kPricingCount,
      label = TextEditingController(text: s?.label ?? ''),
      price = TextEditingController(
        text: s == null ? '' : formatPriceSen(s.priceSen),
      ),
      packWeight = TextEditingController(
        text: s?.packWeightG?.toString() ?? '',
      ),
      points = TextEditingController(text: '${s?.pointsPerPack ?? 0}');

  final int? id;
  bool active;
  String basis;
  final TextEditingController label;
  final TextEditingController price;
  final TextEditingController packWeight;
  final TextEditingController points;

  void dispose() {
    label.dispose();
    price.dispose();
    packWeight.dispose();
    points.dispose();
  }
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
  late final List<_SizeDraft> _sizes = [
    for (final s in widget.item?.sizes ?? const <ProductSize>[]) _SizeDraft(s),
  ];
  // Until the categories load, a new item shows Unassigned; see _loadCategories.
  late String _category = widget.item?.category ?? kUnassignedCategory;
  late String _unit = widget.item?.unit ?? defaultUnitFor(_category);
  late String _displayUnit = widget.item?.displayUnit ?? 'g';
  late DateTime? _removeBy = widget.item?.removeBy;

  // Once the user picks a unit, changing the category stops overriding it.
  bool _unitChosenByUser = false;

  final _photoStore = MenuPhotoStore();
  Uint8List? _newPhotoBytes;
  String _newPhotoExt = 'jpg';

  Future<void> _pickPhoto() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1200,
      imageQuality: 85,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    final dot = file.name.lastIndexOf('.');
    setState(() {
      _newPhotoBytes = bytes;
      _newPhotoExt = dot == -1 ? 'jpg' : file.name.substring(dot + 1);
    });
  }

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
    for (final s in _sizes) {
      s.dispose();
    }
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

  void _addSize() => setState(() => _sizes.add(_SizeDraft(null)));

  void _removeSize(_SizeDraft d) {
    setState(() => _sizes.remove(d));
    d.dispose();
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  /// Checks every size and returns them in list order, or null after showing
  /// the first problem.
  List<ProductSize>? _readSizes() {
    final sizes = <ProductSize>[];
    for (var i = 0; i < _sizes.length; i++) {
      final d = _sizes[i];
      final label = d.label.text.trim();
      if (label.isEmpty) {
        _showError('Enter a label for each size.');
        return null;
      }
      final priceSen = parsePriceSen(d.price.text);
      if (priceSen == null) {
        _showError('Enter a valid price.');
        return null;
      }
      int? packWeight;
      if (d.basis == kPricingWeight) {
        packWeight = int.tryParse(d.packWeight.text.trim());
        if (packWeight == null || packWeight <= 0) {
          _showError('Enter the pack weight in whole grams.');
          return null;
        }
      }
      final points = int.tryParse(
        d.points.text.trim().isEmpty ? '0' : d.points.text.trim(),
      );
      if (points == null || points < 0) {
        _showError('Enter whole points, 0 or more.');
        return null;
      }
      sizes.add(
        ProductSize(
          id: d.id,
          label: label,
          priceSen: priceSen,
          pricingBasis: d.basis,
          packWeightG: packWeight,
          pointsPerPack: points,
          active: d.active,
          sortOrder: i,
        ),
      );
    }
    return sizes;
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      _showError('Enter a name.');
      return;
    }
    final sizes = _readSizes();
    if (sizes == null) return;

    var photoPath = widget.item?.photoPath;
    if (_newPhotoBytes != null) {
      try {
        photoPath = await _photoStore.upload(
          bytes: _newPhotoBytes!,
          extension: _newPhotoExt,
        );
      } catch (e) {
        if (!mounted) return;
        _showError('Could not upload photo: $e');
        return;
      }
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
      ..displayUnit = _displayUnit
      ..sizes = sizes
      ..removeBy = _removeBy
      ..photoPath = photoPath;
    try {
      await _repo.save(item);
    } catch (e) {
      if (!mounted) return;
      _showError('Could not save: $e');
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  Widget _sizeCard(_SizeDraft d) {
    final isWeight = d.basis == kPricingWeight;
    return Card(
      key: ObjectKey(d),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: d.label,
                    decoration: const InputDecoration(labelText: 'Size label'),
                  ),
                ),
                IconButton(
                  tooltip: 'Remove size',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _removeSize(d),
                ),
              ],
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: d.basis,
              decoration: const InputDecoration(labelText: 'Priced by'),
              items: const [
                DropdownMenuItem(
                  value: kPricingCount,
                  child: Text('Count (per piece or box)'),
                ),
                DropdownMenuItem(
                  value: kPricingWeight,
                  child: Text('Weight pack'),
                ),
              ],
              onChanged: (v) => setState(() => d.basis = v ?? d.basis),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: d.price,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Price',
                helperText: 'Price per pack in RM.',
              ),
            ),
            if (isWeight) ...[
              const SizedBox(height: 8),
              TextField(
                controller: d.packWeight,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Pack weight (g)',
                  helperText: 'Grams in one pack, for example 500.',
                  suffixText: 'g',
                ),
              ),
            ],
            const SizedBox(height: 8),
            TextField(
              controller: d.points,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Points per pack (loyalty)',
                helperText: 'Whole points per pack when the order is completed. 0 for none.',
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('On the menu'),
              subtitle: const Text(
                'Off hides this size from the customer menu.',
              ),
              value: d.active,
              onChanged: (v) => setState(() => d.active = v),
            ),
          ],
        ),
      ),
    );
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
          Center(
            child: Column(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 160,
                    height: 120,
                    child: _newPhotoBytes != null
                        ? Image.memory(_newPhotoBytes!, fit: BoxFit.cover)
                        : widget.item?.photoPath != null
                        ? Image.network(
                            Supabase.instance.client.storage
                                .from('menu-photos')
                                .getPublicUrl(widget.item!.photoPath!),
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stack) =>
                                const Icon(Icons.image_not_supported),
                          )
                        : const Icon(Icons.image_outlined, size: 48),
                  ),
                ),
                TextButton.icon(
                  onPressed: _pickPhoto,
                  icon: const Icon(Icons.photo_camera),
                  label: const Text('Choose photo'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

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
          DropdownButtonFormField<String>(
            initialValue: _displayUnit,
            decoration: const InputDecoration(
              labelText: 'Show weights in',
              helperText: 'Used for weight packs on the menu and receipts.',
            ),
            items: const [
              DropdownMenuItem(value: 'g', child: Text('grams (g)')),
              DropdownMenuItem(value: 'kg', child: Text('kilograms (kg)')),
            ],
            onChanged: (v) => setState(() => _displayUnit = v ?? _displayUnit),
          ),
          const SizedBox(height: 20),
          Text('Sizes', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          const Text(
            'Each size has its own price and points. Switch a size off to hide it.',
          ),
          const SizedBox(height: 12),
          for (final s in _sizes) _sizeCard(s),
          OutlinedButton.icon(
            onPressed: _addSize,
            icon: const Icon(Icons.add),
            label: const Text('Add size'),
          ),
          const SizedBox(height: 24),
          FilledButton(onPressed: _save, child: const Text('Save Changes')),
        ],
      ),
    );
  }
}
