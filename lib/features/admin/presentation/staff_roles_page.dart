import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:mawar_cake_house/features/admin/domain/staff_rules.dart';

/// Staff & Roles (SRS FR-11, SCR-15, SCR-17). Owner and admin can open it.
/// Only the owner can change roles or remove accounts. The owner account is not listed.
///
/// Verify against the repo before relying on it:
/// - profiles columns: id, username, role, active
/// - request keys for admin-set-active and admin-create-staff
/// - admin-create-staff returns HTTP 409 for a duplicate username
/// - admin-set-role and admin-reset-password are not deployed yet (handoff item 3)
/// - admin-delete-staff is deployed (owner only)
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

  Future<void> _confirmRemove(Map<String, dynamic> row) async {
    final username = (row['username'] as String?) ?? '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Remove $username?'),
        content: const Text(
          'This permanently deletes the login account. It cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    final err = await _call('admin-delete-staff', {
      'user_id': row['id'],
    }, 'Could not remove account.');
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
                  _directoryCard(),
                  const SizedBox(height: 16),
                  // Only the owner can reset passwords (admin-reset-password refuses others).
                  if (widget.isOwner) ...[
                    _resetCard(),
                    const SizedBox(height: 16),
                  ],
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

  Widget _directoryCard() {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'STAFF REGISTRATION AND MANAGEMENT',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Staff members (${_staff.length})',
              style: theme.textTheme.titleSmall,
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
    final colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          border: Border.all(color: colors.outline),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top line: avatar, name, and Remove (owner only).
            Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  child: Text(
                    initialsOf(username),
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    displayName(username, active),
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: active
                          ? colors.onSurface
                          : colors.onSurfaceVariant,
                    ),
                  ),
                ),
                if (widget.isOwner)
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: colors.error),
                    onPressed: _busy ? null : () => _confirmRemove(row),
                    child: const Text('Remove'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            // Bottom line: role and activate/deactivate.
            Row(
              children: [
                Expanded(
                  child: widget.isOwner
                      ? InputDecorator(
                          decoration: const InputDecoration(
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              isExpanded: true,
                              value: dropdownRole(role),
                              items: [
                                for (final r in assignableRoles)
                                  DropdownMenuItem(value: r, child: Text(r)),
                              ],
                              onChanged: _busy
                                  ? null
                                  : (v) {
                                      if (v != null && v != role) {
                                        _setRole(row, v);
                                      }
                                    },
                            ),
                          ),
                        )
                      : Text('Role: $role'),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: _busy ? null : () => _setActive(row, !active),
                  child: Text(active ? 'Deactivate' : 'Reactivate'),
                ),
              ],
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
              'STAFF REGISTRATION',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _newUsername,
              decoration: const InputDecoration(
                labelText: 'New Staff Username',
                hintText: 'a-z, 0-9, _ (3 to 30)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _newPassword,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'New Staff Password',
                hintText: 'At least 8 characters',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _register,
              child: const Text('Register New Staff'),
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
              'RESET PASSWORD',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 16),
            InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Staff member',
                border: OutlineInputBorder(),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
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
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _resetNew,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'New password',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _resetConfirm,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Confirm new password',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _resetPassword,
              child: const Text('Confirm'),
            ),
          ],
        ),
      ),
    );
  }
}
