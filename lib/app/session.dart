import 'package:flutter/foundation.dart';

enum Role { staff, owner, admin } // there is only one owner, the owner can choose which staff with admin rights.

final ValueNotifier<Role> currentRole = ValueNotifier<Role>(Role.staff);
