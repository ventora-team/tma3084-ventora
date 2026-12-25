import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'voucher.dart';
import 'voucher_form_page.dart';

class VoucherPage extends StatefulWidget {
  final bool isOwner;

  const VoucherPage({super.key, this.isOwner = true});
  const VoucherPage.staff({super.key}) : isOwner = false;

  @override
  State<VoucherPage> createState() => _VoucherPageState();
}

class _VoucherPageState extends State<VoucherPage> {
  SupabaseClient get _supabase => Supabase.instance.client;

  // COLOUR THEME
  static const Color background = Color(0xFF1C100F);
  static const Color panel = Color(0xFF302521);
  static const Color pink = Color(0xFFD17C94);
  static const Color border = Color(0xFF7F6063);
  static const Color dark = Color(0xFF1B1110);

  // VOUCHER DATA
  final List<Voucher> _vouchers = [];

  String _selectedFilter = 'All';
  bool _isLoading = true;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _loadVouchers();
  }

  // LOAD VOUCHERS FROM SUPABASE
  Future<void> _loadVouchers() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      final response = await _supabase
          .from('vouchers')
          .select(
            '*, voucher_products(product_id), voucher_categories(category)',
          )
          .order('id', ascending: false);

      final loadedVouchers = (response as List).map((row) {
        final data = Map<String, dynamic>.from(row);
        final productRows = (data['voucher_products'] as List<dynamic>?) ?? [];

        final productIds = productRows.map((product) {
          return (product['product_id'] as num).toInt();
        }).toList();

        final appliesToAll = data['applies_to_all_products'] as bool? ?? true;

        return Voucher(
          id: (data['id'] as num).toInt(),
          code: data['code'].toString(),
          discount: data['discount_amount'].toString(),
          startDate: _formatDate(data['start_date'].toString()),
          endDate: _formatDate(data['end_date'].toString()),
          isPercent: data['discount_kind'] == 'percent',
          categories: ((data['voucher_categories'] as List<dynamic>?) ?? [])
              .map((row) => row['category'].toString())
              .toList(),
          status: data['status'].toString(),
          expiresAt: data['expires_at'] == null
              ? null
              : DateTime.parse(data['expires_at'].toString()),
          appliesToAllProducts: appliesToAll,
          productIds: productIds,
        );
      }).toList();

      if (!mounted) return;

      setState(() {
        _vouchers
          ..clear()
          ..addAll(loadedVouchers);
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _loadError = error.toString();
      });
    }
  }

  // DATE FORMATTING
  String _formatDate(String value) {
    final date = DateTime.parse(value);

    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  String _toDatabaseDate(String value) {
    final parts = value.split('/');

    return '${parts[2]}-${parts[1].padLeft(2, '0')}-'
        '${parts[0].padLeft(2, '0')}';
  }

  String _toDatabaseExpiry(String value) {
    final parts = value.split('/');

    final expiryDate = DateTime.utc(
      int.parse(parts[2]),
      int.parse(parts[1]),
      int.parse(parts[0]),
      15,
      59,
      59,
    );

    return expiryDate.toIso8601String();
  }

  // FILTER VOUCHERS
  List<Voucher> get _filteredVouchers {
    if (_selectedFilter == 'All') return _vouchers;

    return _vouchers
        .where((voucher) => voucher.displayStatus == _selectedFilter)
        .toList();
  }

  // ADD / EDIT VOUCHER
  Future<void> _openVoucherForm({Voucher? voucher}) async {
    if (!widget.isOwner) return;
    final result = await Navigator.push<Voucher>(
      context,
      MaterialPageRoute(builder: (_) => VoucherFormPage(voucher: voucher)),
    );

    if (result == null || !mounted) return;

    await _saveVoucher(result);
  }

  // SAVE VOUCHER TO SUPABASE
  Future<void> _saveVoucher(Voucher voucher) async {
    if (!widget.isOwner) return;

    try {
      await _supabase.rpc(
        'save_voucher',
        params: {
          'p_voucher_id': voucher.id,
          'p_code': voucher.code,
          'p_discount_amount': double.parse(voucher.discount),
          'p_discount_kind': voucher.isPercent ? 'percent' : 'fixed',
          'p_start_date': _toDatabaseDate(voucher.startDate),
          'p_end_date': _toDatabaseDate(voucher.endDate),
          'p_expires_at': _toDatabaseExpiry(voucher.endDate),
          'p_status': voucher.status,
          'p_applies_to_all_products': voucher.appliesToAllProducts,
          'p_product_ids': voucher.productIds,
          'p_category_names': voucher.categories,
        },
      );

      if (!mounted) return;

      await _loadVouchers();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: panel,
          content: Text(
            voucher.id == null
                ? 'Voucher added successfully.'
                : 'Voucher updated successfully.',
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: panel,
          content: Text(
            'Unable to save voucher: $error',
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
    }
  }

  // CONFIRMATION DIALOG
  Future<bool> _confirm(String title, String message) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );

    return result ?? false;
  }

  // OWNER OR ADMIN ACTION: PAUSE OR RESUME
  Future<void> _togglePause(Voucher voucher) async {
    if (!widget.isOwner || voucher.id == null) return;

    final newStatus = voucher.status == 'Active' ? 'Pause' : 'Active';

    final confirmed = await _confirm(
      newStatus == 'Pause' ? 'Pause voucher?' : 'Resume voucher?',
      newStatus == 'Pause'
          ? 'Customers cannot redeem CODE ${voucher.code} while it is paused.'
          : 'Customers can redeem CODE ${voucher.code} again.',
    );
    if (!confirmed || !mounted) return;

    try {
      // Ask for the updated row back. An empty result means nothing was saved.
      final rows = await _supabase
          .from('vouchers')
          .update({'status': newStatus})
          .eq('id', voucher.id!)
          .select('id, status');

      if ((rows as List).isEmpty) {
        throw StateError(
          'The change was not saved. Check that your account can change vouchers.',
        );
      }

      if (!mounted) return;

      await _loadVouchers();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: panel,
          content: Text(
            'Voucher status changed to $newStatus.',
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: panel,
          content: Text(
            'Unable to change voucher status: $error',
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
    }
  }

  // PAGE LAYOUT
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(14),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1100),
                child: Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(minHeight: 500),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: panel,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Flexible(
                            child: Text(
                              'Voucher Management',
                              style: TextStyle(
                                fontSize: 18,
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          if (widget.isOwner) _buildAddButton(),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _buildFilters(),
                      const SizedBox(height: 18),
                      if (_isLoading)
                        const SizedBox(
                          height: 200,
                          child: Center(
                            child: CircularProgressIndicator(color: pink),
                          ),
                        )
                      else if (_loadError != null)
                        _buildErrorState()
                      else if (_filteredVouchers.isEmpty)
                        _buildEmptyState()
                      else
                        LayoutBuilder(
                          builder: (context, cardConstraints) {
                            final twoColumns = cardConstraints.maxWidth >= 650;

                            final cardWidth = twoColumns
                                ? (cardConstraints.maxWidth - 12) / 2
                                : cardConstraints.maxWidth;

                            return Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              children: _filteredVouchers.map((voucher) {
                                return SizedBox(
                                  width: cardWidth,
                                  child: _buildVoucherCard(voucher),
                                );
                              }).toList(),
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ADD BUTTON
  Widget _buildAddButton() {
    return SizedBox(
      width: 120,
      height: 34,
      child: FilledButton(
        onPressed: () => _openVoucherForm(),
        style: FilledButton.styleFrom(
          backgroundColor: pink,
          foregroundColor: Colors.black,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
        ),
        child: const Text('+ Add Voucher', style: TextStyle(fontSize: 12)),
      ),
    );
  }

  // FILTER BUTTONS
  Widget _buildFilters() {
    const filters = ['All', 'Active', 'Pause', 'Expired'];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: filters.map((filter) {
        final selected = _selectedFilter == filter;

        return OutlinedButton(
          onPressed: () {
            setState(() => _selectedFilter = filter);
          },
          style: OutlinedButton.styleFrom(
            backgroundColor: selected ? pink : Colors.transparent,
            foregroundColor: selected ? Colors.black : Colors.white,
            side: BorderSide(color: selected ? pink : border),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Text(filter, style: const TextStyle(fontSize: 12)),
        );
      }).toList(),
    );
  }

  // VOUCHER CARD
  Widget _buildVoucherCard(Voucher voucher) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: panel,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'CODE: ${voucher.code}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              _buildStatusBadge(voucher.displayStatus),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            voucher.discountText,
            style: const TextStyle(fontSize: 12, color: Colors.white70),
          ),
          const SizedBox(height: 5),
          Text(
            'Covers ${voucher.coveredLabel}.',
            style: const TextStyle(fontSize: 11, color: Colors.white70),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: dark,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '${voucher.startDate} to ${voucher.endDate}',
                    style: const TextStyle(color: Colors.white, fontSize: 10),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              if (widget.isOwner && voucher.displayStatus != 'Expired') ...[
                const SizedBox(width: 6),
                _buildActionButton(
                  voucher.displayStatus == 'Pause' ? 'Resume' : 'Pause',
                  () => _togglePause(voucher),
                ),
              ],
              const SizedBox(width: 5),
              if (widget.isOwner)
                _buildActionButton(
                  'Edit',
                  () => _openVoucherForm(voucher: voucher),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // STATUS BADGE
  Widget _buildStatusBadge(String status) {
    final color = switch (status) {
      'Active' => const Color(0xFF28D45A),
      'Pause' => const Color(0xFF18D3D3),
      _ => const Color(0xFFE85B65),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.toUpperCase(),
        style: const TextStyle(
          color: Colors.black,
          fontSize: 8,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  // ACTION BUTTON
  Widget _buildActionButton(String label, VoidCallback onPressed) {
    return SizedBox(
      height: 28,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: dark,
          foregroundColor: Colors.white,
          side: const BorderSide(color: pink),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        ),
        child: Text(label, style: const TextStyle(fontSize: 10)),
      ),
    );
  }

  // EMPTY STATE
  Widget _buildEmptyState() {
    return const SizedBox(
      width: double.infinity,
      height: 200,
      child: Center(
        child: Text(
          'NO VOUCHERS AVAILABLE',
          style: TextStyle(color: Colors.white70, fontSize: 13),
        ),
      ),
    );
  }

  // ERROR STATE
  Widget _buildErrorState() {
    return SizedBox(
      width: double.infinity,
      height: 200,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              'UNABLE TO LOAD VOUCHERS',
              style: TextStyle(color: Colors.white, fontSize: 13),
            ),
            const SizedBox(height: 8),
            Text(
              _loadError ?? '',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 10),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: _loadVouchers,
              child: const Text('Retry', style: TextStyle(color: pink)),
            ),
          ],
        ),
      ),
    );
  }
}
