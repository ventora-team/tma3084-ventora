
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/session.dart';

class PointsConfigurationPage extends StatefulWidget {
  const PointsConfigurationPage({super.key});

  @override
  State<PointsConfigurationPage> createState() =>
      _PointsConfigurationPageState();
}

class _PointsConfigurationPageState
    extends State<PointsConfigurationPage> {
  static const Color background = Color(0xFF1C100F);
  static const Color panel = Color(0xFF302521);
  static const Color pink = Color(0xFFD17C94);

  final _supabase = Supabase.instance.client;

  List<Map<String, dynamic>> _products = [];
  final Map<int, TextEditingController> _controllers = {};

  bool _isLoading = true;
  int? _savingId;

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  // LOAD PRODUCTS
  Future<void> _loadProducts() async {
    try {
      final result = await _supabase
          .from('products')
          .select('id, name, points')
          .order('name');

      if (!mounted) return;

      for (final controller in _controllers.values) {
        controller.dispose();
      }
      _controllers.clear();

      _products = List<Map<String, dynamic>>.from(result);

      for (final product in _products) {
        final id = product['id'] as int;
        _controllers[id] = TextEditingController(
          text: '${product['points'] ?? 0}',
        );
      }

      setState(() => _isLoading = false);
    } catch (error) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  // SAVE PRODUCT POINTS
  Future<void> _savePoints(Map<String, dynamic> product) async {
    if (currentRole.value != Role.owner) return;

    final id = product['id'] as int;
    final points = int.tryParse(_controllers[id]!.text.trim());

    if (points == null || points < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a valid non-negative whole number.'),
        ),
      );
      return;
    }

    setState(() => _savingId = id);

    try {
      await _supabase
          .from('products')
          .update({'points': points})
          .eq('id', id);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Product points updated.')),
      );

      await _loadProducts();
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to update product points.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _savingId = null);
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isOwner = currentRole.value == Role.owner;

    return Container(
      color: background,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Points Configuration',
            style: TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Set the loyalty points earned for each product.',
            style: TextStyle(color: Colors.white70),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _products.isEmpty
                    ? const Center(
                        child: Text(
                          'No products found.',
                          style: TextStyle(color: Colors.white70),
                        ),
                      )
                    : ListView.builder(
                        itemCount: _products.length,
                        itemBuilder: (context, index) {
                          final product = _products[index];
                          final id = product['id'] as int;

                          return Card(
                            color: panel,
                            margin: const EdgeInsets.only(bottom: 12),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      product['name']?.toString() ?? '',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 110,
                                    child: TextField(
                                      controller: _controllers[id],
                                      enabled: isOwner && _savingId != id,
                                      keyboardType:
                                          TextInputType.number,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: Colors.white,
                                      ),
                                      decoration: const InputDecoration(
                                        suffixText: 'pts',
                                        filled: true,
                                      ),
                                    ),
                                  ),
                                  if (isOwner) ...[
                                    const SizedBox(width: 8),
                                    IconButton(
                                      onPressed: _savingId == id
                                          ? null
                                          : () => _savePoints(product),
                                      icon: _savingId == id
                                          ? const SizedBox(
                                              width: 18,
                                              height: 18,
                                              child:
                                                  CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            )
                                          : const Icon(
                                              Icons.save_outlined,
                                              color: pink,
                                            ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
