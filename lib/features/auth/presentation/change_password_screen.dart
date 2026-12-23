import 'package:material_ui/material_ui.dart';
import 'package:mawar_cake_house/features/admin/domain/staff_rules.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Shown after sign-in while the account has a temporary password (SRS FR-11).
/// The user must choose a new password before using the app.
/// Turns a save failure into a message the user can act on (SRS FR-11).
/// Known Supabase Auth codes get a specific message; anything else keeps the
/// generic text so internal details are not shown.
String changePasswordErrorMessage(Object error) {
  if (error is AuthException) {
    switch (error.code) {
      case 'same_password':
        return 'Choose a password different from your temporary one.';
      case 'weak_password':
        return 'That password is too weak. Choose a stronger one.';
    }
  }
  return 'Could not change password. Try again.';
}

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({
    super.key,
    required this.onDone,
    required this.onSignOut,
    this.save,
  });

  /// Called after the new password is saved.
  final VoidCallback onDone;

  /// Lets the user sign out instead of choosing a password.
  final VoidCallback onSignOut;

  /// Saves the password. Defaults to Supabase Auth plus the clear-flag function.
  final Future<void> Function(String password)? save;

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final p = _password.text;
    final problem = passwordProblem(p);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    if (p != _confirm.text) {
      setState(() => _error = 'Passwords must match.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await (widget.save ?? _defaultSave)(p);
      if (!mounted) return;
      widget.onDone();
    } catch (e) {
      if (mounted) {
        setState(() => _error = changePasswordErrorMessage(e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static Future<void> _defaultSave(String password) async {
    final client = Supabase.instance.client;
    await client.auth.updateUser(UserAttributes(password: password));
    await client.rpc('clear_must_change_password');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Choose a new password',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Your password was set by the owner. Choose your own password to continue. '
                  'It must be at least 8 characters.',
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _password,
                  obscureText: true,
                  enabled: !_busy,
                  decoration: const InputDecoration(
                    labelText: 'New password',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _confirm,
                  obscureText: true,
                  enabled: !_busy,
                  decoration: const InputDecoration(
                    labelText: 'Confirm new password',
                    border: OutlineInputBorder(),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: const Text('Change password'),
                ),
                TextButton(
                  onPressed: _busy ? null : widget.onSignOut,
                  child: const Text('Sign out'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
