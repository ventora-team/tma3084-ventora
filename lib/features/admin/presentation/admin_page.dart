import 'package:material_ui/material_ui.dart';

import 'activity_log_page.dart';
import '../../../app/session.dart';
import 'staff_roles_page.dart';

const _sections = <(String, IconData)>[
  ('Staff & Roles', Icons.group_outlined),
  ('Inventory', Icons.inventory_2_outlined),
  ('Voucher', Icons.local_offer_outlined),
  ('Activity Log', Icons.history),
];

/// Width at which the sidebar layout is used (Windows, tablets).
const _wideBreakpoint = 900.0;

/// Owner's Admin tab. Phones show the portal header and a row of section tabs
/// (as in the mockup). Wide screens show a left sidebar instead.
class AdminPage extends StatefulWidget {
  const AdminPage({super.key});

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= _wideBreakpoint;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(context),
            if (!wide) _tabBar(),
            Expanded(
              child: wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(width: 220, child: _sidebar()),
                        const VerticalDivider(width: 1),
                        Expanded(child: _body()),
                      ],
                    )
                  : _body(),
            ),
          ],
        );
      },
    );
  }

  Widget _header(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Mawar Cake House',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            'MANAGEMENT PORTAL',
            style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 1.2),
          ),
        ],
      ),
    );
  }

  /// Phone: horizontal row of section tabs.
  Widget _tabBar() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          for (var i = 0; i < _sections.length; i++) ...[
            ChoiceChip(
              label: Text(_sections[i].$1),
              selected: i == _selected,
              onSelected: (_) => setState(() => _selected = i),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }

  /// Wide screens: vertical list of sections.
  Widget _sidebar() {
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 16),
      children: [
        for (var i = 0; i < _sections.length; i++)
          ListTile(
            selected: i == _selected,
            leading: Icon(_sections[i].$2),
            title: Text(_sections[i].$1),
            onTap: () => setState(() => _selected = i),
          ),
      ],
    );
  }

  Widget _body() {
    final label = _sections[_selected].$1;
    if (label == 'Staff & Roles') {
      return StaffRolesPage(isOwner: currentRole.value == Role.owner);
    }
    if (label == 'Activity Log') {
      return const ActivityLogPage();
    }
    return Center(child: Text('$label is not built yet.'));
  }
}
