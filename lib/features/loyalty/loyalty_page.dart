import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'malaysian_phone.dart';

class LoyaltyPage extends StatefulWidget {
  const LoyaltyPage({super.key});

  @override
  State<LoyaltyPage> createState() => _LoyaltyPageState();
}

class _LoyaltyPageState extends State<LoyaltyPage> {
  // COLOUR THEME
  static const Color background = Color(0xFF1C100F);
  static const Color panel = Color(0xFF302521);
  static const Color pink = Color(0xFFD17C94);
  static const Color border = Color(0xFF7F6063);
  static const Color dark = Color(0xFF1B1110);

  final TextEditingController _phoneController = TextEditingController();
  SupabaseClient get _supabase => Supabase.instance.client;

  bool _searched = false;
  bool _customerFound = false;
  bool _isLoading = false;

  int _customerBalance = 0;
  bool? _consentGiven;
  bool _isSavingConsent = false;

  String? _errorMessage;

  List<Map<String, dynamic>> _history = [];

  // SAVE OR UPDATE CUSTOMER CONSENT
  Future<void> _saveConsent(bool consent) async {
    final phone = canonicalMalaysianPhone(_phoneController.text);
    if (phone == null) return;

    setState(() => _isSavingConsent = true);

    try {
      await _supabase.from('loyalty_consents').upsert({
        'customer_phone': phone,
        'consent_given': consent,
        'consent_recorded_at': DateTime.now().toUtc().toIso8601String(),
        'recorded_by': _supabase.auth.currentUser!.id,
      });

      if (!mounted) return;

      setState(() {
        _consentGiven = consent;
        _isSavingConsent = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            consent
                ? 'Customer consent recorded.'
                : 'Customer declined consent.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSavingConsent = false);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to save customer consent.')),
      );
    }
  }

  // SEARCH CUSTOMER FROM SUPABASE
  Future<void> _findCustomer() async {
    final typed = _phoneController.text.trim();

    if (typed.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a phone number.')),
      );
      return;
    }

    // Accepts 0..., +60... or 60...; all are searched in the one stored form.
    final phone = canonicalMalaysianPhone(typed);
    if (phone == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Enter a valid Malaysian mobile number, such as 0192684698 or +60192684698.',
          ),
        ),
      );
      return;
    }

    setState(() {
      _searched = true;
      _isLoading = true;
      _customerFound = false;
      _customerBalance = 0;
      _history = [];
      _errorMessage = null;
      _consentGiven = null;
    });

    try {
      // CHECK CUSTOMER ORDER
      final orderResult = await _supabase
          .from('orders')
          .select('id')
          .eq('customer_phone', phone)
          .limit(1);

      if (!mounted) return;

      if (orderResult.isEmpty) {
        setState(() {
          _customerFound = false;
          _isLoading = false;
        });
        return;
      }

      // GET CUSTOMER POINTS BALANCE
      final balanceResult = await _supabase
          .from('points_balance')
          .select('balance')
          .eq('customer_phone', phone)
          .maybeSingle();

      // GET CUSTOMER POINTS HISTORY
      final historyResult = await _supabase
          .from('points_ledger')
          .select('id, order_id, points, expires_at, reason, created_at')
          .eq('customer_phone', phone)
          .order('created_at', ascending: false);

      // GET CUSTOMER LOYALTY CONSENT
      final consentResult = await _supabase
          .from('loyalty_consents')
          .select('consent_given')
          .eq('customer_phone', phone)
          .maybeSingle();

      if (!mounted) return;

      setState(() {
        _customerFound = true;
        _consentGiven = consentResult?['consent_given'] as bool?;
        _customerBalance = (balanceResult?['balance'] as num?)?.toInt() ?? 0;
        _history = List<Map<String, dynamic>>.from(historyResult);
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _errorMessage = 'Unable to retrieve customer data. Please try again.';
      });

      debugPrint('Loyalty search error: $error');
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  // POINTS TEXT
  Widget _buildPointsText(int points) {
    return Text(
      '${points > 0 ? '+' : ''}$points pts',
      style: TextStyle(
        color: points > 0
            ? const Color(0xFF28D45A)
            : points < 0
            ? const Color(0xFFE85B65)
            : Colors.white,
        fontWeight: FontWeight.bold,
      ),
    );
  }

  // PAGE LAYOUT
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 700;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(14),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1100),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Points Management',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 20),
                    _buildTopSection(isWide),
                    const SizedBox(height: 16),
                    _buildHistorySection(),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // TOP SECTION
  Widget _buildTopSection(bool isWide) {
    final rightCard = !_searched
        ? _buildInfoCard(
            const Text(
              'Customer details will appear here.',
              style: TextStyle(color: Colors.white54, fontSize: 14),
            ),
          )
        : _isLoading
        ? _buildInfoCard(
            const Center(child: CircularProgressIndicator(color: pink)),
          )
        : _customerFound
        ? _buildCustomerCard()
        : _buildErrorCard();

    if (isWide) {
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(flex: 3, child: _buildSearchSection()),
            const SizedBox(width: 16),
            Expanded(flex: 2, child: rightCard),
          ],
        ),
      );
    }

    return Column(
      children: [_buildSearchSection(), const SizedBox(height: 16), rightCard],
    );
  }

  // COMMON INFORMATION CARD
  Widget _buildInfoCard(Widget child) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: panel,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: border),
      ),
      child: Center(child: child),
    );
  }

  // SEARCH SECTION
  Widget _buildSearchSection() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: panel,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Customer phone number',
            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 180,
                child: TextField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                  decoration: _inputDecoration('Enter phone number'),
                  onSubmitted: (_) => _findCustomer(),
                ),
              ),
              SizedBox(
                height: 42,
                child: FilledButton(
                  onPressed: _isLoading ? null : _findCustomer,
                  style: FilledButton.styleFrom(
                    backgroundColor: pink,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  child: const Text(
                    'Find customer',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // CUSTOMER CARD
  Widget _buildCustomerCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: panel,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildPhoneTitle(),
          const SizedBox(height: 12),
          Text(
            '$_customerBalance pts',
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: pink,
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Loyalty Consent',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            _consentGiven == null
                ? 'Not recorded'
                : _consentGiven!
                ? 'Agreed'
                : 'Declined',
            style: TextStyle(
              color: _consentGiven == null
                  ? Colors.white54
                  : _consentGiven!
                  ? const Color(0xFF28D45A)
                  : const Color(0xFFE85B65),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            children: [
              OutlinedButton(
                onPressed: _isSavingConsent ? null : () => _saveConsent(true),
                child: const Text('Agree'),
              ),
              OutlinedButton(
                onPressed: _isSavingConsent ? null : () => _saveConsent(false),
                child: const Text('Decline'),
              ),
            ],
          ),
          if (_isSavingConsent)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: LinearProgressIndicator(color: pink),
            ),
        ],
      ),
    );
  }

  // ERROR CARD
  Widget _buildErrorCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: panel,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildPhoneTitle(),
          const SizedBox(height: 12),
          Text(
            _errorMessage != null ? 'ERROR' : 'NO CUSTOMER FOUND',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Color(0xFFE85B65),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _errorMessage ?? 'No order was found for this phone number.',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ],
      ),
    );
  }

  // PHONE TITLE
  Widget _buildPhoneTitle() {
    return Text(
      'Phone Number - ${_phoneController.text.trim()}',
      style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
    );
  }

  // HISTORY SECTION
  Widget _buildHistorySection() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: panel,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'History',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 12),
          if (_isLoading)
            const SizedBox(
              width: double.infinity,
              height: 120,
              child: Center(child: CircularProgressIndicator(color: pink)),
            )
          else if (!_customerFound || _history.isEmpty)
            const SizedBox(
              width: double.infinity,
              height: 120,
              child: Center(
                child: Text(
                  'NO HISTORY',
                  style: TextStyle(color: Colors.white54, fontSize: 14),
                ),
              ),
            )
          else
            _buildHistoryTable(),
        ],
      ),
    );
  }

  // HISTORY TABLE
  Widget _buildHistoryTable() {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: constraints.maxWidth),
            child: DataTable(
              columnSpacing: 24,
              headingRowColor: WidgetStateProperty.all(dark),
              headingTextStyle: const TextStyle(
                color: pink,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
              dataTextStyle: const TextStyle(color: Colors.white, fontSize: 12),
              dividerThickness: 0.5,
              columns: const [
                DataColumn(label: Text('Date')),
                DataColumn(label: Text('Order or voucher')),
                DataColumn(label: Text('Type')),
                DataColumn(label: Text('Points')),
                DataColumn(label: Text('Expires')),
              ],
              rows: _history.map((transaction) {
                final points = (transaction['points'] as num).toInt();

                final orderId = transaction['order_id'];
                final reason = transaction['reason']?.toString() ?? '';

                final description = orderId != null
                    ? 'Order $orderId'
                    : reason.isNotEmpty
                    ? reason
                    : '-';

                final date = _formatDate(transaction['created_at']);

                final expiry = transaction['expires_at'] == null
                    ? '-'
                    : _formatDate(transaction['expires_at']);

                return _buildHistoryRow(
                  date,
                  description,
                  points > 0 ? 'Earned' : 'Redeemed',
                  points,
                  expiry,
                );
              }).toList(),
            ),
          ),
        );
      },
    );
  }

  // DATE FORMAT
  String _formatDate(dynamic value) {
    if (value == null) return '-';

    final date = DateTime.parse(value.toString()).toLocal();

    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  // HISTORY ROW
  DataRow _buildHistoryRow(
    String date,
    String order,
    String type,
    int points,
    String expiry,
  ) {
    return DataRow(
      cells: [
        DataCell(Text(date)),
        DataCell(Text(order)),
        DataCell(Text(type)),
        DataCell(_buildPointsText(points)),
        DataCell(Text(expiry)),
      ],
    );
  }

  // INPUT DECORATION
  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Colors.white38, fontSize: 11),
      filled: true,
      fillColor: dark,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: const BorderSide(color: border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: const BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: const BorderSide(color: pink, width: 1.5),
      ),
    );
  }
}
