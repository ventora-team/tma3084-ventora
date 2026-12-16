import 'package:material_ui/material_ui.dart';

import '../data/menu_repository.dart';
import '../domain/category_repository.dart';
import 'manage_categories_dialog.dart';
import 'menu_item_form_screen.dart';
import '../../../core/theme/theme.dart';

class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key});

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  // TODO(OI-xx): design shows a "+Add" chip beside the categories. Meaning not confirmed.
  final _repo = MenuRepository();
  // Declared after _repo, which it uses.
  late final _categoryRepo = CategoryRepository(menu: _repo);
  late Future<List<MenuItem>> _items = _repo.fetchItems();
  String _filter = 'All';

  void _reload() => setState(() => _items = _repo.fetchItems());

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
      _items = _repo.fetchItems();
    });
  }

  @override
  Widget build(BuildContext context) {
    final filters = ['All', ..._categoryRepo.categories];

    return Column(
      children: [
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
                    onToggle: (v) => setState(() => item.available = v),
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
    final price = item.price == null
        ? '-'
        : 'RM ${item.price!.toStringAsFixed(2)}';
    final stock = item.stock?.toString() ?? '-';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _Photo(),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.name,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          _CategoryChip(label: item.category),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.description.isEmpty
                            ? 'No description'
                            : item.description,
                        style: theme.textTheme.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _Stat(label: 'Price', value: price, strong: true),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _Stat(label: 'Stock', value: stock),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _StatusPill(available: item.available),
                Switch(value: item.available, onChanged: onToggle),
                const Spacer(),
                IconButton(
                  tooltip: 'Edit',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: onEdit,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Photo extends StatelessWidget {
  const _Photo();

  @override
  Widget build(BuildContext context) {
    // Placeholder until item photos are stored.
    return Container(
      width: 72,
      height: 72,
      decoration: BoxDecoration(
        color: kField,
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Icon(Icons.cake_outlined, color: kPink),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        border: Border.all(color: kPink),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(label, style: const TextStyle(fontSize: 11, color: kCream)),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, this.strong = false});

  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: kField,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: const TextStyle(fontSize: 10, color: Color(0xFFB8A9A3)),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              color: kCream,
              fontWeight: strong ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.available});

  final bool available;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: available ? const Color(0xFF2E7D32) : const Color(0xFFC62828),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        available ? 'AVAILABLE' : 'SOLD OUT',
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }
}
