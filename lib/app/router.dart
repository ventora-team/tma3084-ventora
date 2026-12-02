import 'package:material_ui/material_ui.dart';

import '../features/admin/presentation/admin_page.dart';
import '../features/ai/data/ai_service.dart';
import '../features/complaints/domain/complaint_box.dart';
import 'session.dart';
import '../features/menu/presentation/menu_screen.dart';
import '../features/orders/presentation/order_list_screen.dart';
import '../features/ai/presentation/reply_page.dart';
import '../features/complaints/presentation/complaints_page.dart';

enum _Section {
  order,
  voucher,
  menu,
  reply,
  account,
  inventory,
  points,
  complaints,
  admin,
}

extension on _Section {
  String get title => switch (this) {
    _Section.order => 'Order',
    _Section.voucher => 'Voucher',
    _Section.menu => 'Menu',
    _Section.reply => 'Reply',
    _Section.account => 'Account',
    _Section.inventory => 'Inventory',
    _Section.points => 'Points',
    _Section.complaints => 'Complaints',
    _Section.admin => 'Admin',
  };

  IconData get icon => switch (this) {
    _Section.order => Icons.receipt_long_outlined,
    _Section.voucher => Icons.local_offer_outlined,
    _Section.menu => Icons.restaurant_menu_outlined,
    _Section.reply => Icons.chat_bubble_outline,
    _Section.account => Icons.person_outline,
    _Section.inventory => Icons.inventory_2_outlined,
    _Section.points => Icons.stars_outlined,
    _Section.complaints => Icons.report_outlined,
    _Section.admin => Icons.admin_panel_settings_outlined,
  };
}

/// Staff home and owner home. Staff: Orders, Menu, Reply.
/// Owner: Orders, Points, Menu, Complaints, Admin (Points and Admin are not in Demo 1).
class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.draft,
    required this.complaints,
    this.onSignOut,
    this.onAiApproved,
  });

  final DraftReply draft;
  final ComplaintBox complaints;
  final VoidCallback? onSignOut;
  final Future<void> Function()? onAiApproved;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _message = TextEditingController();
  int _tab = 0;

  /// Set when a message comes back from Complaints, so it is not flagged again.
  bool _released = false;

  bool get _ownerSide =>
      currentRole.value == Role.owner || currentRole.value == Role.admin;

  List<_Section> get _sections => _ownerSide
      ? const [
          _Section.order,
          _Section.points,
          _Section.menu,
          _Section.complaints,
          _Section.admin,
        ]
      : const [
          _Section.order,
          _Section.voucher,
          _Section.menu,
          _Section.reply,
          _Section.account,
          _Section.inventory,
        ];

  Future<void> _releaseToReply(Complaint c) async {
    final i = _sections.indexOf(_Section.reply);
    if (i < 0) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Reply is a staff tab.')));
      return;
    }
    try {
      final text = await widget.complaints.release(c);
      if (!mounted) return;
      setState(() {
        _message.text = text;
        _released = true;
        _tab = i;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not release complaint. Try again.'),
        ),
      );
    }
  }

  Widget _bodyFor(_Section s) => switch (s) {
    _Section.order => const OrderListScreen(),
    _Section.menu => const MenuScreen(),
    _Section.reply => ReplyPage(
      draft: widget.draft,
      complaints: widget.complaints,
      message: _message,
      released: _released,
      onChecked: () => _released = false,
      onApproved: widget.onAiApproved,
    ),
    _Section.complaints => ComplaintsPage(
      complaints: widget.complaints,
      onRelease: _releaseToReply,
    ),
    _Section.admin => const AdminPage(),
    _Section.voucher ||
    _Section.account ||
    _Section.inventory ||
    _Section.points => _ComingSoon(s.title),
  };

  Widget _navIcon(_Section s) {
    if (s == _Section.complaints) {
      return Badge(
        isLabelVisible: widget.complaints.newCount > 0,
        label: Text('${widget.complaints.newCount}'),
        child: Icon(s.icon),
      );
    }
    return Icon(s.icon);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Role>(
      valueListenable: currentRole,
      builder: (context, _, _) {
        final sections = _sections;
        final tab = _tab < sections.length ? _tab : 0;
        return Scaffold(
          appBar: AppBar(
            title: Text(sections[tab].title, overflow: TextOverflow.ellipsis),
            actions: [
              if (widget.onSignOut != null)
                IconButton(
                  tooltip: 'Sign out',
                  icon: const Icon(Icons.logout),
                  onPressed: widget.onSignOut,
                ),
            ],
          ),
          body: IndexedStack(
            index: tab,
            children: [for (final s in sections) _bodyFor(s)],
          ),
          bottomNavigationBar: ListenableBuilder(
            listenable: widget.complaints,
            builder: (context, _) => NavigationBar(
              selectedIndex: tab,
              onDestinationSelected: (i) => setState(() => _tab = i),
              destinations: [
                for (final s in sections)
                  NavigationDestination(icon: _navIcon(s), label: s.title),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ComingSoon extends StatelessWidget {
  const _ComingSoon(this.name);
  final String name;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          '$name is not part of Demo 1.',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
