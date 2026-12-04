import 'package:material_ui/material_ui.dart';

import '../../../app/session.dart';
import 'staff_roles_page.dart';

/// Owner's Admin tab. Lists the four areas the SRS puts inside Admin (Section 3.1.1).
class AdminPage extends StatelessWidget {
  const AdminPage({super.key});

  @override
  Widget build(BuildContext context) {
    const items = [
      ('Staff & Roles', Icons.group_outlined),
      ('Inventory', Icons.inventory_2_outlined),
      ('Voucher', Icons.local_offer_outlined),
      ('Activity Log', Icons.history),
    ];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final (label, icon) in items)
          Card(
            child: ListTile(
              leading: Icon(icon),
              title: Text(label),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => _destination(label)),
              ),
            ),
          ),
      ],
    );
  }

  Widget _destination(String label) {
    if (label == 'Staff & Roles') {
      return Scaffold(
        appBar: AppBar(title: const Text('Staff & Roles')),
        body: StaffRolesPage(isOwner: currentRole.value == Role.owner),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(label)),
      body: Center(child: Text('$label is not built yet.')),
    );
  }
}
