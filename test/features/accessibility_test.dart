import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mawar_cake_house/app/router.dart';
import 'package:mawar_cake_house/app/session.dart';
import 'package:mawar_cake_house/core/theme/theme.dart';
import 'package:mawar_cake_house/features/auth/presentation/login_screen.dart';
import 'package:mawar_cake_house/features/complaints/domain/complaint_box.dart';
import 'package:mawar_cake_house/features/enquiries/domain/enquiry.dart';
import 'package:mawar_cake_house/features/enquiries/presentation/enquiries_page.dart';
import 'package:mawar_cake_house/features/templates/domain/reply_template.dart';
import 'package:mawar_cake_house/features/templates/presentation/reply_templates_page.dart';

void main() {
  Future<void> pumpAt200Scale(WidgetTester t, Widget child) async {
    t.view.physicalSize = const Size(360, 780);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: mawarTheme(),
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 780),
            textScaler: TextScaler.linear(2.0),
          ),
          child: child,
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets(
    'SUS-T01: LoginScreen renders cleanly at 200% scale with tooltip and AA button color',
    (t) async {
      await pumpAt200Scale(t, const LoginScreen());

      expect(find.byTooltip('Show password'), findsOneWidget);
      final signInBtn = t.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Sign in'),
      );
      expect(signInBtn.style?.foregroundColor?.resolve({}), kOnPink);
    },
  );

  testWidgets(
    'SUS-T01: Staff Order, Menu, and Reply screens render with zero overflow at 200% scale',
    (t) async {
      currentRole.value = Role.staff;
      await pumpAt200Scale(
        t,
        HomePage(draft: (_) async => 'Draft', complaints: ComplaintBox()),
      );
      await t.tap(find.byIcon(Icons.restaurant_menu_outlined));
      await t.pumpAndSettle();
      await t.tap(find.byIcon(Icons.chat_bubble_outline));
      await t.pumpAndSettle();
    },
  );

  testWidgets(
    'SUS-T01: Owner Complaints screen renders with zero overflow at 200% scale',
    (t) async {
      currentRole.value = Role.owner;
      final box = ComplaintBox();
      await box.add('Sample complaint', byHand: false);
      await pumpAt200Scale(
        t,
        HomePage(draft: (_) async => 'Draft', complaints: box),
      );
      await t.tap(find.byIcon(Icons.report_outlined));
      await t.pumpAndSettle();
    },
  );

  testWidgets(
    'SUS-T01: ReplyTemplatesPage and EnquiriesPage render with zero overflow at 200% scale',
    (t) async {
      final templates = TemplateBox();
      await templates.load();
      await pumpAt200Scale(
        t,
        Scaffold(body: ReplyTemplatesPage(templates: templates, canEdit: true)),
      );

      final enquiries = EnquiryBox(
        MemoryEnquiryStore(
          currentUserId: 'staff-1',
          staff: const [StaffAssignee(id: 'staff-1', name: 'Ali')],
        ),
      );
      await enquiries.createEnquiry(message: 'Custom cake enquiry');
      await enquiries.addCommLog(
        channel: CommChannel.ai,
        summary: 'Drafted reply',
      );
      await pumpAt200Scale(
        t,
        Scaffold(
          body: EnquiriesPage(
            enquiries: enquiries,
            isManager: true,
            isStrictOwner: true,
            currentUserId: 'owner-1',
          ),
        ),
      );
      await t.tap(find.text('History'));
      await t.pumpAndSettle();
    },
  );
}
