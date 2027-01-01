import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../app/session.dart';
import '../../shop/presentation/halal_logo_screen.dart';
import '../data/category_store.dart';
import '../data/menu_repository.dart';
import '../domain/category_repository.dart';
import 'manage_categories_dialog.dart';
import 'menu_item_form_screen.dart';

class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key, this.categoryStore});

  /// Optional, for tests. Defaults to the Supabase-backed store.
  final CategoryStore? categoryStore;

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  // TODO(OI-xx): design shows a "+Add" chip beside the categories. Meaning not confirmed.
  final _repo = MenuRepository();
  // Declared after _repo, which it uses.
  late final _categoryRepo = CategoryRepository(
    menu: _repo,
    store: widget.categoryStore ?? SupabaseCategoryStore(),
  );
  late Future<List<MenuItem>> _items = _load();
  String _filter = 'All';

  // Categories load first, so the filter chips and the item form have them.
  Future<List<MenuItem>> _load() async {
    await _categoryRepo.load();
    if (mounted) setState(() {});
    return _repo.fetchItems();
  }

  void _reload() => setState(() => _items = _load());

  Future<void> _setAvailable(MenuItem item, bool value) async {
    setState(() => item.available = value);
    try {
      await _repo.setAvailable(item, value);
    } catch (_) {
      if (!mounted) return;
      setState(() => item.available = !value);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not update availability.')),
      );
    }
  }

  Future<void> _openForm([MenuItem? item]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => MenuItemFormScreen(item: item)),
    );
    if (saved == true) _reload();
  }

  Future<void> _manageCategories() async {
    await showManageCategories(context, _categoryRepo);
    if (!mounted) return;
    // The category list and the items' categories may have changed.
    setState(() {
      if (!_categoryRepo.categories.contains(_filter)) _filter = 'All';
      _items = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final filters = ['All', ..._categoryRepo.categories];

    return Column(
      children: [
        if (currentRole.value.isManager)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const HalalLogoScreen()),
              ),
              icon: const Icon(Icons.verified_outlined),
              label: const Text('Halal logo'),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final f in filters)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(f),
                            selected: _filter == f,
                            onSelected: (_) => setState(() => _filter = f),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (currentRole.value.isManager)
                IconButton(
                  tooltip: 'Manage categories',
                  icon: const Icon(Icons.tune),
                  onPressed: _manageCategories,
                ),
            ],
          ),
        ),
        Expanded(
          child: FutureBuilder<List<MenuItem>>(
            future: _items,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return const Center(child: Text('Could not load menu'));
              }
              final all = snapshot.data ?? const <MenuItem>[];
              final items = _filter == 'All'
                  ? all
                  : all.where((i) => i.category == _filter).toList();
              if (items.isEmpty) {
                return const Center(child: Text('No items in this category.'));
              }
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, i) {
                  final item = items[i];
                  return _MenuCard(
                    item: item,
                    onEdit: () => _openForm(item),
                    onToggle: (v) => _setAvailable(item, v),
                  );
                },
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            onPressed: () => _openForm(),
            child: const Text('Add item'),
          ),
        ),
      ],
    );
  }
}

class _MenuCard extends StatelessWidget {
  const _MenuCard({
    required this.item,
    required this.onEdit,
    required this.onToggle,
  });

  final MenuItem item;
  final VoidCallback onEdit;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final price = item.priceSen == null ? '-' : formatPriceSen(item.priceSen!);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    width: 72,
                    height: 72,
                    child: item.photoPath == null
                        ? Container(
                            color: theme.colorScheme.secondaryContainer,
                            child: const Icon(Icons.cake_outlined),
                          )
                        : Image.network(
                            Supabase.instance.client.storage
                                .from('menu-photos')
                                .getPublicUrl(item.photoPath!),
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stack) =>
                                const Icon(Icons.cake_outlined),
                          ),
                  ),
                ),

                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.name, style: theme.textTheme.titleMedium),
                      const SizedBox(height: 4),
                      Text(
                        item.description.isEmpty
                            ? 'Description'
                            : item.description,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [Expanded(child: _InfoBox(label: 'PRICE: $price'))],
            ),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Switch(value: item.available, onChanged: onToggle),
                    Flexible(
                      child: Text(
                        item.available ? 'Available' : 'Not available',
                      ),
                    ),
                  ],
                ),
                OutlinedButton(onPressed: onEdit, child: const Text('Edit')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoBox extends StatelessWidget {
  const _InfoBox({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1412),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(label, style: const TextStyle(color: Colors.white)),
    );
  }
}
