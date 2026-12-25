import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'voucher.dart';

class VoucherFormPage extends StatefulWidget {
  final Voucher? voucher;

  const VoucherFormPage({super.key, this.voucher});

  @override
  State<VoucherFormPage> createState() => _VoucherFormPageState();
}

class _VoucherFormPageState extends State<VoucherFormPage> {
  // COLOUR THEME
  static const Color background = Color(0xFF1C100F);
  static const Color panel = Color(0xFF302521);
  static const Color pink = Color(0xFFD17C94);
  static const Color border = Color(0xFF7F6063);
  static const Color dark = Color(0xFF1B1110);

  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _codeController;
  late final TextEditingController _discountController;
  bool _isPercent = false;

  late Future<List<Map<String, dynamic>>> _productsFuture;

  DateTime? _startDate;
  DateTime? _endDate;

  bool _appliesToAllProducts = true;
  bool _appliesToCategories = false;
  final Set<int> _selectedProductIds = {};
  final Set<String> _selectedCategories = {};
  late Future<List<String>> _categoriesFuture;

  bool get _isEditing => widget.voucher != null;

  @override
  void initState() {
    super.initState();

    final voucher = widget.voucher;

    _codeController = TextEditingController(text: voucher?.code ?? '');
    _discountController = TextEditingController(text: voucher?.discount ?? '');

    _startDate = _parseDate(voucher?.startDate);
    _endDate = _parseDate(voucher?.endDate);

    _appliesToAllProducts = voucher?.appliesToAllProducts ?? true;
    _selectedProductIds.addAll(voucher?.productIds ?? []);
    _isPercent = voucher?.isPercent ?? false;
    _appliesToCategories = voucher?.categories.isNotEmpty ?? false;
    _selectedCategories.addAll(voucher?.categories ?? []);

    _productsFuture = _loadProducts();
    _categoriesFuture = _loadCategories();
  }

  // LOAD PRODUCTS FROM SUPABASE
  Future<List<Map<String, dynamic>>> _loadProducts() async {
    final response = await Supabase.instance.client
        .from('products')
        .select('id, name')
        .order('name');

    return List<Map<String, dynamic>>.from(response);
  }

  // DATE FORMATTING
  DateTime? _parseDate(String? value) {
    if (value == null || value.isEmpty) return null;

    final parts = value.split('/');
    if (parts.length != 3) return null;

    return DateTime(
      int.parse(parts[2]),
      int.parse(parts[1]),
      int.parse(parts[0]),
    );
  }

  String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/'
      '${date.year}';

  // SELECT DATE
  Future<void> _selectDate(bool isStartDate) async {
    final selectedDate = await showDatePicker(
      context: context,
      initialDate: isStartDate
          ? _startDate ?? DateTime.now()
          : _endDate ?? _startDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: pink,
              onPrimary: Colors.black,
              surface: panel,
              onSurface: Colors.white,
            ),
            dialogTheme: const DialogThemeData(backgroundColor: panel),
          ),
          child: child!,
        );
      },
    );

    if (selectedDate == null) return;

    setState(() {
      if (isStartDate) {
        _startDate = selectedDate;
      } else {
        _endDate = selectedDate;
      }
    });
  }

  // VALIDATE AND RETURN VOUCHER
  void _confirmVoucher() {
    if (!_formKey.currentState!.validate()) return;

    if (_startDate == null || _endDate == null) {
      _showMessage('Please select the start and end dates.');
      return;
    }

    if (_endDate!.isBefore(_startDate!)) {
      _showMessage('End date cannot be before start date.');
      return;
    }

    if (!_appliesToAllProducts &&
        !_appliesToCategories &&
        _selectedProductIds.isEmpty) {
      _showMessage('Please select at least one product.');
      return;
    }

    if (_appliesToCategories && _selectedCategories.isEmpty) {
      _showMessage('Please select at least one category.');
      return;
    }

    final amount = double.tryParse(_discountController.text.trim());
    if (amount == null || amount <= 0) {
      _showMessage('Enter a valid discount amount.');
      return;
    }
    if (_isPercent && amount > 100) {
      _showMessage('A percentage discount must be between 1 and 100.');
      return;
    }

    Navigator.pop(
      context,
      Voucher(
        id: widget.voucher?.id,
        code: _codeController.text.trim(),
        discount: _discountController.text.trim(),
        isPercent: _isPercent,
        startDate: _formatDate(_startDate!),
        endDate: _formatDate(_endDate!),
        status: widget.voucher?.status ?? 'Active',
        appliesToAllProducts: _appliesToAllProducts,
        productIds: _appliesToAllProducts || _appliesToCategories
            ? []
            : _selectedProductIds.toList(),
        categories: _appliesToCategories ? _selectedCategories.toList() : [],
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(backgroundColor: panel, content: Text(message)));
  }

  @override
  void dispose() {
    _codeController.dispose();
    _discountController.dispose();
    super.dispose();
  }

  // PAGE LAYOUT
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: panel,
        title: Text(widget.voucher == null ? 'New voucher' : 'Edit voucher'),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isMobile = constraints.maxWidth < 650;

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
                      Text(
                        _isEditing ? 'Edit Voucher' : 'Voucher Management',
                        style: const TextStyle(
                          fontSize: 18,
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Center(
                        child: Container(
                          width: isMobile ? double.infinity : 600,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: panel,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: border),
                          ),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildField(
                                  'VOUCHER CODE',
                                  _codeController,
                                  hint: 'Enter Voucher Name',
                                ),
                                _buildDiscountField(),
                                const SizedBox(height: 5),
                                _buildDateFields(isMobile),
                                const SizedBox(height: 8),
                                _buildLabel('COVERED PRODUCTS'),
                                _buildProductOptions(),
                                if (_appliesToCategories)
                                  _buildCategorySelection()
                                else if (!_appliesToAllProducts)
                                  _buildProductSelection(),
                                const SizedBox(height: 30),
                                SizedBox(
                                  width: double.infinity,
                                  height: 38,
                                  child: FilledButton(
                                    onPressed: _confirmVoucher,
                                    style: FilledButton.styleFrom(
                                      backgroundColor: pink,
                                      foregroundColor: Colors.black,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                    ),
                                    child: const Text(
                                      'Confirm',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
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

  // ALL PRODUCTS OR SELECTED PRODUCTS
  // Categories from the menu (FR-10: vouchers can cover whole categories)
  Future<List<String>> _loadCategories() async {
    final response = await Supabase.instance.client
        .from('menu_categories')
        .select('name')
        .order('sort_order');

    return [for (final row in response) row['name'] as String];
  }

  Widget _buildProductOptions() {
    final scope = _appliesToAllProducts
        ? 'All products'
        : _appliesToCategories
        ? 'Selected categories'
        : 'Selected products';

    return DropdownButtonFormField<String>(
      initialValue: scope,
      isExpanded: true,
      dropdownColor: panel,
      style: const TextStyle(color: Colors.white, fontSize: 11),
      decoration: _inputDecoration('Select eligible items'),
      items: const [
        DropdownMenuItem(value: 'All products', child: Text('All products')),
        DropdownMenuItem(
          value: 'Selected products',
          child: Text('Selected products'),
        ),
        DropdownMenuItem(
          value: 'Selected categories',
          child: Text('Selected categories'),
        ),
      ],
      onChanged: (value) {
        if (value == null) return;

        setState(() {
          _appliesToAllProducts = value == 'All products';
          _appliesToCategories = value == 'Selected categories';

          if (_appliesToAllProducts) {
            _selectedProductIds.clear();
            _selectedCategories.clear();
          }
        });
      },
    );
  }

  // CATEGORY CHECKBOXES
  Widget _buildCategorySelection() {
    return FutureBuilder<List<String>>(
      future: _categoriesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(12),
            child: Center(child: CircularProgressIndicator(color: pink)),
          );
        }

        final categories = snapshot.data ?? [];

        return Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: dark,
            border: Border.all(color: border),
            borderRadius: BorderRadius.circular(5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'SELECT CATEGORIES',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 5),
              ...categories.map((name) {
                return Material(
                  color: dark,
                  child: CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    activeColor: pink,
                    checkColor: Colors.black,
                    title: Text(
                      name,
                      style: const TextStyle(fontSize: 11, color: Colors.white),
                    ),
                    value: _selectedCategories.contains(name),
                    onChanged: (checked) {
                      setState(() {
                        if (checked == true) {
                          _selectedCategories.add(name);
                        } else {
                          _selectedCategories.remove(name);
                        }
                      });
                    },
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }

  // INDIVIDUAL PRODUCT CHECKBOXES
  Widget _buildProductSelection() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _productsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(12),
            child: Center(child: CircularProgressIndicator(color: pink)),
          );
        }

        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              'Unable to load products: ${snapshot.error}',
              style: const TextStyle(fontSize: 11, color: Color(0xFFE85B65)),
            ),
          );
        }

        final products = snapshot.data ?? [];

        if (products.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(8),
            child: Text(
              'No products available.',
              style: TextStyle(fontSize: 11, color: Colors.white70),
            ),
          );
        }

        return Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: dark,
            border: Border.all(color: border),
            borderRadius: BorderRadius.circular(5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'SELECT PRODUCTS',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 5),
              ...products.map((product) {
                final productId = int.parse('${product['id']}');
                final productName = '${product['name']}';

                return Material(
                  color: dark,
                  child: CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    activeColor: pink,
                    checkColor: Colors.black,
                    title: Text(
                      productName,
                      style: const TextStyle(fontSize: 11, color: Colors.white),
                    ),
                    value: _selectedProductIds.contains(productId),
                    onChanged: (checked) {
                      setState(() {
                        if (checked == true) {
                          _selectedProductIds.add(productId);
                        } else {
                          _selectedProductIds.remove(productId);
                        }
                      });
                    },
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }

  // DATE FIELDS
  Widget _buildDateFields(bool isMobile) {
    final startField = _buildDateField(
      'START DATE',
      _startDate,
      () => _selectDate(true),
    );

    final endField = _buildDateField(
      'END DATE',
      _endDate,
      () => _selectDate(false),
    );

    return isMobile
        ? Column(children: [startField, endField])
        : Row(
            children: [
              Expanded(child: startField),
              const SizedBox(width: 8),
              Expanded(child: endField),
            ],
          );
  }

  // DISCOUNT FIELD (RM or percent)
  Widget _buildDiscountField() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildLabel('DISCOUNT'),
          Row(
            children: [
              ChoiceChip(
                label: const Text('RM'),
                selected: !_isPercent,
                onSelected: (_) => setState(() => _isPercent = false),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('%'),
                selected: _isPercent,
                onSelected: (_) => setState(() => _isPercent = true),
              ),
            ],
          ),
          const SizedBox(height: 6),
          TextFormField(
            controller: _discountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'This field is required';
              }

              final amount = double.tryParse(value.trim());

              if (amount == null || amount <= 0) {
                return 'Enter a valid amount';
              }

              if (_isPercent && amount > 100) {
                return 'Enter 1 to 100';
              }

              return null;
            },
            decoration: _inputDecoration(_isPercent ? 'e.g. 10' : '0.00'),
            style: const TextStyle(fontSize: 11, color: Colors.white),
          ),
        ],
      ),
    );
  }

  // GENERAL FORM FIELD
  Widget _buildField(
    String label,
    TextEditingController controller, {
    String? hint,
    bool isNumber = false,
    bool isInteger = false,
    bool required = true,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildLabel(label),
          TextFormField(
            controller: controller,
            keyboardType: isNumber ? TextInputType.number : TextInputType.text,
            validator: required
                ? (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'This field is required';
                    }

                    if (isNumber) {
                      final number = isInteger
                          ? int.tryParse(value.trim())
                          : double.tryParse(value.trim());

                      if (number == null || number < 0) {
                        return 'Enter a valid ${isInteger ? 'whole' : 'number'}';
                      }
                    }

                    return null;
                  }
                : null,
            decoration: _inputDecoration(hint ?? ''),
            style: const TextStyle(fontSize: 11, color: Colors.white),
          ),
        ],
      ),
    );
  }

  // DATE FIELD
  Widget _buildDateField(String label, DateTime? date, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildLabel(label),
          InkWell(
            onTap: onTap,
            child: InputDecorator(
              decoration: _inputDecoration('dd/mm/yyyy'),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      date == null ? 'dd/mm/yyyy' : _formatDate(date),
                      style: TextStyle(
                        fontSize: 11,
                        color: date == null ? Colors.white54 : Colors.white,
                      ),
                    ),
                  ),
                  const Icon(Icons.calendar_today, size: 13, color: pink),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // FIELD LABEL
  Widget _buildLabel(String label) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 5),
      ],
    );
  }

  // INPUT DECORATION
  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 10, color: Colors.white38),
      contentPadding: const EdgeInsets.symmetric(horizontal: 9, vertical: 10),
      filled: true,
      fillColor: dark,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(5),
        borderSide: const BorderSide(color: border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(5),
        borderSide: const BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(5),
        borderSide: const BorderSide(color: pink, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(5),
        borderSide: const BorderSide(color: Color(0xFFE85B65)),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(5),
        borderSide: const BorderSide(color: Color(0xFFE85B65)),
      ),
    );
  }
}
