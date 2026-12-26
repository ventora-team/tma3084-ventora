import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../features/loyalty/loyalty_page.dart';
import '../features/vouchers/voucher_page.dart';
import '../features/inventory/presentation/inventory_page.dart';
import '../features/admin/presentation/admin_page.dart';
import '../features/ai/data/ai_service.dart';
import '../features/complaints/domain/complaint_box.dart';
import '../features/enquiries/domain/enquiry.dart';
import '../features/enquiries/presentation/enquiries_page.dart';
import '../features/templates/domain/reply_template.dart';
import 'session.dart';
import '../features/menu/presentation/menu_screen.dart';
import '../features/orders/presentation/order_list_screen.dart';
import '../features/ai/presentation/reply_page.dart';
import '../features/complaints/presentation/complaints_page.dart';
import '../features/notifications/presentation/alerts_page.dart';

/// At this width and above, the left sidebar replaces the bottom bar.
const _wideBreakpoint = 900.0;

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

/// Icon for a section, with the complaint count badge where it applies.
Widget _sectionIcon(_Section s, int newComplaints) {
  if (s == _Section.complaints) {
    return Badge(
      isLabelVisible: newComplaints > 0,
      label: Text('$newComplaints'),
      child: Icon(s.icon),
    );
  }
  return Icon(s.icon);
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
    this.draftWithLanguage,
    this.templates,
    this.enquiries,
  });

  final DraftReply draft;
  final DraftReplyWithLanguage? draftWithLanguage;
  final ComplaintBox complaints;
  final VoidCallback? onSignOut;
  final Future<void> Function()? onAiApproved;
  final TemplateBox? templates;
  final EnquiryBox? enquiries;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _message = TextEditingController();
  int _tab = 0;

  /// Selected Admin sub-section (Staff & Roles, Inventory, Voucher, Activity Log).
  int _adminSection = 0;

  /// Set when a message comes back from Complaints, so it is not flagged again.
  bool _released = false;

  late final EnquiryBox _enquiries = widget.enquiries ?? EnquiryBox();

  @override
  void initState() {
    super.initState();
    final box = widget.templates;
    if (box != null && !box.loaded && !box.loading) {
      box.load();
    }
  }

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
          _Section.points,
          _Section.voucher,
          _Section.menu,
          _Section.reply,
          _Section.account,
          _Section.inventory,
        ];

  static String _safeCurrentUserId() {
    try {
      return Supabase.instance.client.auth.currentUser?.id ?? '';
    } catch (_) {
      return '';
    }
  }

  void _openEnquiries(BuildContext context) {
    if (_ownerSide) {
      final adminTab = _sections.indexOf(_Section.admin);
      final enquiriesIdx = adminSections.indexWhere((s) => s.$1 == 'Enquiries');
      if (adminTab >= 0 && enquiriesIdx >= 0) {
        setState(() {
          _tab = adminTab;
          _adminSection = enquiriesIdx;
        });
        return;
      }
    }
    final box = _enquiries;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Enquiries')),
          body: EnquiriesPage(
            enquiries: box,
            isManager: _ownerSide,
            isStrictOwner: currentRole.value == Role.owner,
            currentUserId: _safeCurrentUserId(),
          ),
        ),
      ),
    );
  }

  Future<void> _releaseToReply(Complaint c) async {
    final replyTab = _sections.indexOf(_Section.reply);
    final adminTab = _sections.indexOf(_Section.admin);
    final adminReplyIdx = adminSections.indexWhere((s) => s.$1 == 'Reply');
    final canOpenReply = replyTab >= 0 || (adminTab >= 0 && adminReplyIdx >= 0);
    if (!canOpenReply) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Reply is not available.')));
      return;
    }
    try {
      final text = await widget.complaints.release(c);
      if (!mounted) return;
      setState(() {
        _message.text = text;
        _released = true;
        if (replyTab >= 0) {
          _tab = replyTab;
        } else {
          _tab = adminTab;
          _adminSection = adminReplyIdx;
        }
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

  Widget _replyScreen(BuildContext context) => ReplyPage(
    draft: widget.draft,
    draftWithLanguage: widget.draftWithLanguage,
    complaints: widget.complaints,
    message: _message,
    released: _released,
    onChecked: () => _released = false,
    onApproved: widget.onAiApproved,
    templates: widget.templates,
    enquiries: _enquiries,
    onOpenEnquiries: () => _openEnquiries(context),
  );

  Widget _bodyFor(_Section s, bool wide, BuildContext context) => switch (s) {
    _Section.inventory => const InventoryPage(),
    _Section.order => const OrderListScreen(),
    _Section.menu => const MenuScreen(),
    _Section.reply => _replyScreen(context),
    _Section.complaints => ComplaintsPage(
      complaints: widget.complaints,
      onRelease: _releaseToReply,
      canRelease: _ownerSide,
    ),
    _Section.admin => AdminPage(
      section: _adminSection,
      onSectionChanged: (i) => setState(() => _adminSection = i),
      showTabs: !wide,
      templates: widget.templates,
      enquiries: _enquiries,
      replyPage: _replyScreen(context),
      currentUserId: _safeCurrentUserId(),
    ),
    _Section.voucher => const VoucherPage(isOwner: false),
    _Section.points => const LoyaltyPage(),
    _Section.account => _ComingSoon(s.title),
  };

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= _wideBreakpoint;
    return ValueListenableBuilder<Role>(
      valueListenable: currentRole,
      builder: (context, _, _) {
        final sections = _sections;
        final tab = _tab < sections.length ? _tab : 0;
        return ListenableBuilder(
          listenable: widget.complaints,
          builder: (context, _) {
            final body = IndexedStack(
              index: tab,
              children: [for (final s in sections) _bodyFor(s, wide, context)],
            );

            if (wide) {
              return Scaffold(
                body: Row(
                  children: [
                    _WideSidebar(
                      sections: sections,
                      selected: tab,
                      adminSection: _adminSection,
                      newComplaints: widget.complaints.newCount,
                      onSelect: (i) => setState(() => _tab = i),
                      onSelectAdmin: (j) => setState(() => _adminSection = j),
                      onOpenEnquiries: !_ownerSide
                          ? () => _openEnquiries(context)
                          : null,
                      onSignOut: widget.onSignOut,
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(child: body),
                  ],
                ),
              );
            }

            return Scaffold(
              appBar: AppBar(
                title: Text(
                  sections[tab].title,
                  overflow: TextOverflow.ellipsis,
                ),
                actions: [
                  if (!_ownerSide)
                    IconButton(
                      tooltip: 'Enquiries',
                      icon: const Icon(Icons.question_answer_outlined),
                      onPressed: () => _openEnquiries(context),
                    ),
                  IconButton(
                    tooltip: 'Notifications',
                    icon: const Icon(Icons.notifications_outlined),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const AlertsPage()),
                    ),
                  ),
                  if (widget.onSignOut != null)
                    IconButton(
                      tooltip: 'Sign out',
                      icon: const Icon(Icons.logout),
                      onPressed: widget.onSignOut,
                    ),
                ],
              ),
              body: body,
              bottomNavigationBar: NavigationBar(
                selectedIndex: tab,
                onDestinationSelected: (i) => setState(() => _tab = i),
                destinations: [
                  for (final s in sections)
                    NavigationDestination(
                      icon: _sectionIcon(s, widget.complaints.newCount),
                      label: s.title,
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

/// Left sidebar for wide screens. Admin expands to show its four sections.
class _WideSidebar extends StatelessWidget {
  const _WideSidebar({
    required this.sections,
    required this.selected,
    required this.adminSection,
    required this.newComplaints,
    required this.onSelect,
    required this.onSelectAdmin,
    this.onOpenEnquiries,
    this.onSignOut,
  });

  final List<_Section> sections;
  final int selected;
  final int adminSection;
  final int newComplaints;
  final ValueChanged<int> onSelect;
  final ValueChanged<int> onSelectAdmin;
  final VoidCallback? onOpenEnquiries;
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: 240,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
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
                  style: theme.textTheme.labelSmall?.copyWith(
                    letterSpacing: 1.2,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              children: [
                for (var i = 0; i < sections.length; i++) ...[
                  ListTile(
                    selected: i == selected,
                    leading: _sectionIcon(sections[i], newComplaints),
                    title: Text(sections[i].title),
                    onTap: () => onSelect(i),
                  ),
                  if (sections[i] == _Section.admin && i == selected)
                    for (var j = 0; j < adminSections.length; j++)
                      if (canOpenAdminSection(
                        adminSections[j].$1,
                        currentRole.value,
                      ))
                        ListTile(
                          dense: true,
                          contentPadding: const EdgeInsets.only(
                            left: 48,
                            right: 16,
                          ),
                          selected: j == adminSection,
                          leading: Icon(adminSections[j].$2, size: 20),
                          title: Text(adminSections[j].$1),
                          onTap: () => onSelectAdmin(j),
                        ),
                ],
              ],
            ),
          ),
          if (onOpenEnquiries != null)
            ListTile(
              leading: const Icon(Icons.question_answer_outlined),
              title: const Text('Enquiries'),
              onTap: onOpenEnquiries,
            ),
          ListTile(
            leading: const Icon(Icons.notifications_outlined),
            title: const Text('Notifications'),
            onTap: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const AlertsPage())),
          ),
          if (onSignOut != null)
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Sign out'),
              onTap: onSignOut,
            ),
        ],
      ),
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
