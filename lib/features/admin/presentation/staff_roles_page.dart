import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:mawar_cake_house/features/admin/domain/staff_rules.dart';

/// Staff & Roles (SRS FR-11, SCR-15, SCR-17). Owner and admin can open it.
/// Only the owner can change roles. The owner account is not listed here.
///
/// Verify against the repo before relying on it:
/// - profiles columns: id, username, role, active
/// - request keys for admin-set-active and admin-create-staff
/// - admin-create-staff returns HTTP 409 for a duplicate username
/// - admin-set-role and admin-reset-password are not deployed yet (handoff item 3)
class StaffRolesPage extends StatefulWidget {
  const StaffRolesPage({
    super.key,
    required this.isOwner,
    this.loadStaff,
    this.invoke,
  });

  final bool isOwner;

  /// Test hook: replaces the Supabase read. Null in the app.
  final Future<List<Map<String, dynamic>>> Function()? loadStaff;

  /// Test hook: replaces the edge function call. Null in the app.
  final Future<void> Function(String fn, Map<String, dynamic> body)? invoke;

  @override
  State<StaffRolesPage> createState() => _StaffRolesPageState();
}

class _StaffRolesPageState extends State<StaffRolesPage> {
  SupabaseClient get _supabase => Supabase.instance.client;

  List<Map<String, dynamic>> _all = [];
  bool _loading = true;
  bool _busy = false;
  String? _error;
  String? _resetId;

  final _newUsername = TextEditingController();
  final _newPassword = TextEditingController();
  final _resetNew = TextEditingController();
  final _resetConfirm = TextEditingController();

  /// Everyone except the locked owner account.
  List<Map<String, dynamic>> get _staff => visibleStaff(_all);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _newUsername.dispose();
    _newPassword.dispose();
    _resetNew.dispose();
    _resetConfirm.dispose();
    super.dispose();
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<List<Map<String, dynamic>>> _fetchRows() async {
    if (widget.loadStaff != null) return widget.loadStaff!();
    final rows = await _supabase
        .from('profiles')
        .select('id, username, role, active')
        .order('username');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final rows = await _fetchRows();
      if (!mounted) return;
      setState(() {
        _all = rows;
        if (_resetId != null && !_staff.any((s) => s['id'] == _resetId)) {
          _resetId = null;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not load staff.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Calls an edge function. Returns null on success, or the message to show.
  Future<String?> _call(
    String fn,
    Map<String, dynamic> body,
    String fallback,
  ) async {
    setState(() => _busy = true);
    try {
      if (widget.invoke != null) {
        await widget.invoke!(fn, body);
      } else {
        await _supabase.functions.invoke(fn, body: body);
      }
      return null;
    } on FunctionException catch (e) {
      final details = e.details;
      final message = details is Map ? details['error'] as String? : null;
      return message ?? fallback;
    } catch (_) {
      return fallback;
    } finally {
      await _load();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setActive(Map<String, dynamic> row, bool active) async {
    final err = await _call('admin-set-active', {
      'user_id': row['id'],
      'active': active,
    }, 'Could not update account.');
    if (err != null) _snack(err);
  }

  Future<void> _setRole(Map<String, dynamic> row, String role) async {
    // Needs admin-set-role (handoff item 3). Fails until deployed.
    final err = await _call('admin-set-role', {
      'user_id': row['id'],
      'role': role,
    }, 'Could not change role.');
    if (err != null) _snack(err);
  }

  Future<void> _register() async {
    final u = _newUsername.text.trim();
    final p = _newPassword.text;

    final uProblem = usernameProblem(u);
    if (uProblem != null) {
      _snack(uProblem);
      return;
    }
    if (usernameTaken(u, _all.map((s) => (s['username'] as String?) ?? ''))) {
      _snack('Username already exists.');
      return;
    }
    final pProblem = passwordProblem(p);
    if (pProblem != null) {
      _snack(pProblem);
      return;
    }

    final err = await _call('admin-create-staff', {
      'username': u,
      'password': p,
    }, 'Could not create account.');
    if (err != null) {
      _snack(err);
      return;
    }
    if (!mounted) return;
    _newUsername.clear();
    _newPassword.clear();
  }

  Future<void> _resetPassword() async {
    final id = _resetId;
    if (id == null) {
      _snack('Choose a staff member first.');
      return;
    }
    final p = _resetNew.text;

    final pProblem = passwordProblem(p);
    if (pProblem != null) {
      _snack(pProblem);
      return;
    }
    if (p != _resetConfirm.text) {
      _snack('Passwords must match.');
      return;
    }

    // Needs admin-reset-password (handoff item 3). Fails until deployed.
    final err = await _call('admin-reset-password', {
      'user_id': id,
      'password': p,
    }, 'Could not reset password.');
    if (err != null) {
      _snack(err);
      return;
    }
    if (!mounted) return;
    _resetNew.clear();
    _resetConfirm.clear();
    setState(() => _resetId = null);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return _errorView();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Staff & Roles',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  Text(
                    'Manage employees and access permissions',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 16),
                  _statCards(),
                  const SizedBox(height: 16),
                  _directoryCard(),
                  const SizedBox(height: 16),
                  _resetCard(),
                  const SizedBox(height: 16),
                  _registerCard(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _errorView() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(_error!),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: _load, child: const Text('Retry')),
        ],
      ),
    );
  }

  Widget _statCards() {
    return Row(
      children: [
        Expanded(
          child: _StatCard(label: 'Total staff', value: _staff.length),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _StatCard(
            label: 'Active accounts',
            value: countActive(_staff),
          ),
        ),
      ],
    );
  }

  Widget _directoryCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Staff members (${_staff.length})',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            if (_staff.isEmpty) const Text('No staff yet.'),
            for (final row in _staff) _staffRow(row),
          ],
        ),
      ),
    );
  }

  Widget _staffRow(Map<String, dynamic> row) {
    final username = (row['username'] as String?) ?? '';
    final role = (row['role'] as String?) ?? 'staff';
    final active = row['active'] == true;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          border: Border.all(color: Theme.of(context).dividerColor),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 16,
              child: Text(
                initialsOf(username),
                style: const TextStyle(fontSize: 12),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                displayName(username, active),
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: active ? null : Colors.grey),
              ),
            ),
            SizedBox(
              width: 120,
              child: widget.isOwner
                  ? DropdownButton<String>(
                      isExpanded: true,
                      value: dropdownRole(role),
                      items: [
                        for (final r in assignableRoles)
                          DropdownMenuItem(value: r, child: Text(r)),
                      ],
                      onChanged: _busy
                          ? null
                          : (v) {
                              if (v != null && v != role) _setRole(row, v);
                            },
                    )
                  : Text(role),
            ),
            TextButton(
              onPressed: _busy ? null : () => _setActive(row, !active),
              child: Text(active ? 'Deactivate' : 'Reactivate'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _resetCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Reset password',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            DropdownButton<String>(
              isExpanded: true,
              hint: const Text('Choose a staff member'),
              value: _resetId,
              items: [
                for (final s in _staff)
                  DropdownMenuItem(
                    value: s['id'] as String,
                    child: Text((s['username'] as String?) ?? ''),
                  ),
              ],
              onChanged: _busy ? null : (v) => setState(() => _resetId = v),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _resetNew,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'New password'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _resetConfirm,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Confirm new password',
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _busy ? null : _resetPassword,
              child: const Text('Confirm'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _registerCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Staff registration',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _newUsername,
              decoration: const InputDecoration(
                labelText: 'New staff username',
                hintText: 'a-z, 0-9, _ (3 to 30)',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _newPassword,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'New staff password',
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _busy ? null : _register,
              child: const Text('Register New Staff'),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: text.bodySmall),
            const SizedBox(height: 4),
            Text('$value', style: text.headlineMedium),
          ],
        ),
      ),
    );
  }
}
