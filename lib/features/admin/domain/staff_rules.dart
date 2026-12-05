// Pure rules for staff accounts. No UI, so they can be tested directly.

final _usernameRule = RegExp(r'^[a-z0-9_]{3,30}$');

const minPasswordLength = 8;

/// Roles the owner can give a staff account. The owner role is never assignable here.
const assignableRoles = ['staff', 'admin'];

/// The first problem with a staff username, or null if it is fine.
String? usernameProblem(String username) => _usernameRule.hasMatch(username)
    ? null
    : 'Username: 3 to 30 lowercase letters, numbers or _.';

/// The first problem with a password, or null if it is fine.
String? passwordProblem(String password) => password.length < minPasswordLength
    ? 'Password must be at least 8 characters.'
    : null;

/// True when the username is already in the list.
bool usernameTaken(String username, Iterable<String> existing) =>
    existing.contains(username);

/// Accounts shown on the page: everyone except the locked owner.
List<Map<String, dynamic>> visibleStaff(List<Map<String, dynamic>> all) =>
    all.where((s) => s['role'] != 'owner').toList();

/// How many accounts are active.
int countActive(List<Map<String, dynamic>> rows) =>
    rows.where((s) => s['active'] == true).length;

/// Two capital letters for the avatar.
String initialsOf(String username) {
  final start = username.length >= 2 ? username.substring(0, 2) : username;
  return start.toUpperCase();
}

/// The name in the list, with a marker when the account is off.
String displayName(String username, bool active) =>
    active ? username : '$username (inactive)';

/// The role to show in the dropdown. Unknown roles fall back to staff.
String dropdownRole(String role) =>
    assignableRoles.contains(role) ? role : 'staff';
