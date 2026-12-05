// Pure rules for staff accounts. No UI, so they can be tested directly.

final _usernameRule = RegExp(r'^[a-z0-9_]{3,30}$');


const minPasswordLength = 8;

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