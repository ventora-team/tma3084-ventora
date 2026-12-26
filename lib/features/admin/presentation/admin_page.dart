import 'package:material_ui/material_ui.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../customers/presentation/customer_records_page.dart';
import '../../enquiries/domain/enquiry.dart';
import '../../enquiries/presentation/enquiries_page.dart';
import '../../loyalty/points_configuration_page.dart';
import '../../../app/session.dart';
import '../../inventory/presentation/inventory_page.dart';
import '../../templates/domain/reply_template.dart';
import '../../templates/presentation/reply_templates_page.dart';
import '../../vouchers/voucher_page.dart';
import 'activity_log_page.dart';
import 'staff_roles_page.dart';

/// Admin sections. Phones show them as chips; wide screens show them in the sidebar.
const adminSections = <(String, IconData)>[
  ('Staff & Roles', Icons.group_outlined),
  ('Inventory', Icons.inventory_2_outlined),
  ('Points Configuration', Icons.stars_outlined),
  ('Voucher', Icons.local_offer_outlined),
  ('Reply', Icons.chat_bubble_outline),
  ('Reply Templates', Icons.quickreply_outlined),
  ('Enquiries', Icons.question_answer_outlined),
  ('Customers', Icons.people_outline),
  ('Activity Log', Icons.history),
];

/// Whether this role may open an Admin section. The Activity Log is Owner only (SRS FR-12).
bool canOpenAdminSection(String label, Role role) =>
    label != 'Activity Log' || role == Role.owner;

/// Owner's Admin tab.
class AdminPage extends StatelessWidget {
  const AdminPage({
    super.key,
    required this.section,
    required this.onSectionChanged,
    required this.showTabs,
    this.templates,
    this.enquiries,
    this.replyPage,
    this.currentUserId,
  });

  final int section;
  final ValueChanged<int> onSectionChanged;
  final bool showTabs;
  final TemplateBox? templates;
  final EnquiryBox? enquiries;
  final Widget? replyPage;
  final String? currentUserId;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showTabs) ...[_header(context), _tabBar()],
        Expanded(child: _body()),
      ],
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
          for (var i = 0; i < adminSections.length; i++)
            if (canOpenAdminSection(
              adminSections[i].$1,
              currentRole.value,
            )) ...[
              ChoiceChip(
                label: Text(adminSections[i].$1),
                selected: i == section,
                onSelected: (_) => onSectionChanged(i),
              ),
              const SizedBox(width: 8),
            ],
        ],
      ),
    );
  }

  Widget _body() {
    final i = section < adminSections.length ? section : 0;
    final label = adminSections[i].$1;

    if (!canOpenAdminSection(label, currentRole.value)) {
      return const Center(child: Text('Only the owner can open this section.'));
    }

    if (label == 'Staff & Roles') {
      return StaffRolesPage(isOwner: currentRole.value == Role.owner);
    }
    if (label == 'Inventory') {
      return const InventoryPage();
    }

    if (label == 'Points Configuration') {
      return const PointsConfigurationPage();
    }

    if (label == 'Voucher') {
      return VoucherPage(isOwner: currentRole.value.isManager);
    }
    if (label == 'Reply') {
      return replyPage ?? const Center(child: Text('Reply is not available.'));
    }
    if (label == 'Reply Templates') {
      return ReplyTemplatesPage(
        templates: templates ?? TemplateBox(),
        canEdit: currentRole.value.isManager,
      );
    }
    if (label == 'Enquiries') {
      final userId = currentUserId ?? _safeCurrentUserId();
      return EnquiriesPage(
        enquiries: enquiries ?? EnquiryBox(),
        isManager: currentRole.value.isManager,
        isStrictOwner: currentRole.value == Role.owner,
        currentUserId: userId,
      );
    }
    if (label == 'Customers') {
      return const CustomerRecordsPage();
    }
    if (label == 'Activity Log') {
      return const ActivityLogPage();
    }

    return Center(child: Text('$label is not built yet.'));
  }

  static String _safeCurrentUserId() {
    try {
      return Supabase.instance.client.auth.currentUser?.id ?? '';
    } catch (_) {
      return '';
    }
  }
}
