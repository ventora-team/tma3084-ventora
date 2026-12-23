import 'package:flutter/foundation.dart';

// The owner chooses which staff get admin rights.
enum Role { staff, owner, admin }

extension RoleChecks on Role {
  /// Owner and admin both manage vouchers and product points.
  bool get isManager => this == Role.owner || this == Role.admin;
}

final ValueNotifier<Role> currentRole = ValueNotifier<Role>(Role.staff);

/// True while the signed-in account must choose a new password (SRS FR-11).
final ValueNotifier<bool> mustChangePassword = ValueNotifier<bool>(false);

/// Maps the role stored in the profiles table to the app's role.
Role roleFromProfile(Object? value) => switch (value) {
  'owner' => Role.owner,
  'admin' => Role.admin,
  _ => Role.staff,
};
