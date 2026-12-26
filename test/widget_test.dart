import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mawar_cake_house/features/ai/data/ai_service.dart';
import 'package:mawar_cake_house/features/ai/presentation/reply_page.dart';
import 'package:mawar_cake_house/features/complaints/domain/complaint_box.dart';
import 'package:mawar_cake_house/features/enquiries/domain/enquiry.dart';
import 'package:mawar_cake_house/app/router.dart';
import 'package:mawar_cake_house/app/session.dart';
import 'package:mawar_cake_house/features/auth/presentation/login_screen.dart';

class _FailingAddOnceStore extends MemoryComplaintStore {
  bool failAdd = true;
  bool failLoad = false;
  bool failMarkHandled = false;

  @override
  Future<List<Complaint>> fetchAll() async {
    if (failLoad) throw Exception('offline');
    return super.fetchAll();
  }

  @override
  Future<Complaint?> add(String message, {required bool byHand}) async {
    if (failAdd) throw Exception('offline');
    return super.add(message, byHand: byHand);
  }

  @override
  Future<DateTime> markHandled(Complaint complaint) async {
    if (failMarkHandled) throw Exception('offline');
    return super.markHandled(complaint);
  }
}

Widget app(
  DraftReply draft,
  ComplaintBox box, {
  Future<void> Function()? onAiApproved,
}) => MaterialApp(
  home: HomePage(draft: draft, complaints: box, onAiApproved: onAiApproved),
);

Future<String> fakeAi(String q) async => 'Yes, we have pandan cake today!';

Future<void> start(WidgetTester t, Widget w) async {
  currentRole.value = Role.staff;
  t.view.physicalSize = const Size(800, 2400);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(w);
  await t.pumpAndSettle();
  // The role-tabs home opens on Orders. The reply tests need the Reply tab.
  await t.tap(find.byIcon(Icons.chat_bubble_outline));
  await t.pumpAndSettle();
}

// Scrolls to a button first: the test screen is small and the list is long.
Future<void> tapText(WidgetTester t, String text) async {
  await t.ensureVisible(find.text(text).last);
  await t.pumpAndSettle();
  await t.tap(find.text(text).last);
}

Future<void> paste(WidgetTester t, String text) async {
  await t.enterText(find.byType(TextField).first, text);
  await t.pump();
}

void main() {
  test('complaint words are caught in English and Malay', () {
    expect(looksLikeComplaint('My cake was spoiled, I want a refund'), isTrue);
    expect(looksLikeComplaint('Kek saya rosak'), isTrue);
    expect(looksLikeComplaint('Do you have pandan cake on Saturday?'), isFalse);
    expect(looksLikeComplaint('Can I collect it later?'), isFalse);
  });

  test('complaint label names AI or staff member', () {
    expect(
      Complaint('Bad cake', byHand: false).flaggedByLabel,
      'Flagged by AI',
    );
    expect(
      Complaint('Late', byHand: true, flaggedByName: 'Siti').flaggedByLabel,
      'Flagged by Siti',
    );
    expect(Complaint('Late', byHand: true).flaggedByLabel, 'Flagged by staff');
  });

  test('daily limit has its own message', () {
    expect(const AiUnavailable('daily_limit').message, contains('100'));
    expect(const AiUnavailable('network').message, contains('template'));
  });

  test('stripFinancialNumbers redacts currency and deposit numbers', () {
    expect(
      stripFinancialNumbers(
        'Paid RM 50 deposit 30% for 6 inch cake, balance 70',
      ),
      'Paid [amount] deposit [amount] for 6 inch cake, balance [amount]',
    );
    expect(
      stripFinancialNumbers('Do you have 2 boxes of pandan cupcakes?'),
      'Do you have 2 boxes of pandan cupcakes?',
    );
  });

  testWidgets('question gets an AI draft that staff can edit and log', (
    t,
  ) async {
    String? copied;
    var approvedCalls = 0;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    await start(
      t,
      app(
        fakeAi,
        ComplaintBox(),
        onAiApproved: () async {
          approvedCalls++;
        },
      ),
    );
    await paste(t, 'Do you have pandan cake?');
    await t.tap(find.text('Draft reply'));
    await t.pumpAndSettle();
    expect(find.text('Yes, we have pandan cake today!'), findsOneWidget);
    await t.enterText(find.byType(TextField).last, 'Yes, pandan is ready!');
    await tapText(t, 'Approve and copy');
    await t.pumpAndSettle();
    expect(copied, 'Yes, pandan is ready!');
    expect(approvedCalls, 1);
    expect(find.text('Copied. Paste it to the customer.'), findsOneWidget);
  });

  testWidgets('AI down shows templates, and staff can still flag by hand', (
    t,
  ) async {
    final box = ComplaintBox();
    await start(t, app((_) async => throw const AiUnavailable('network'), box));
    await paste(t, 'Do you have pandan cake?');
    await t.tap(find.text('Draft reply'));
    await t.pumpAndSettle();
    expect(find.text('AI is unavailable. Use a template reply.'), findsOne);
    await tapText(t, templateReplies.first);
    await t.pump();
    expect(find.text('Approve and copy'), findsOneWidget);

    await tapText(t, 'Mark as complaint');
    await t.pumpAndSettle();
    expect(box.items.length, 1);
    expect(box.items.single.byHand, isTrue);
  });

  testWidgets('complaint skips the AI and goes to the Complaints page', (
    t,
  ) async {
    var aiCalls = 0;
    final box = ComplaintBox();
    await start(
      t,
      app((q) {
        aiCalls++;
        return fakeAi(q);
      }, box),
    );
    await paste(t, 'The cake came late and I am disappointed');
    await t.tap(find.text('Draft reply'));
    await t.pumpAndSettle();
    expect(aiCalls, 0);
    expect(box.newCount, 1);

    currentRole.value = Role.owner;
    await t.pumpAndSettle();
    await t.tap(find.text('Complaints').last);
    await t.pumpAndSettle();
    expect(find.text('Flagged by AI'), findsOneWidget);
    expect(find.text('Mark handled'), findsOneWidget);
    await t.tap(find.text('Mark handled'));
    await t.pumpAndSettle();
    expect(box.newCount, 0);
    expect(find.textContaining('Handled at '), findsOneWidget);
  });

  testWidgets(
    'failed complaint save keeps message on screen with Retry and no AI draft',
    (t) async {
      var aiCalls = 0;
      final store = _FailingAddOnceStore();
      final box = ComplaintBox(store: store);
      await start(
        t,
        app((q) {
          aiCalls++;
          return fakeAi(q);
        }, box),
      );

      await paste(t, 'My cake was spoiled');
      await t.tap(find.text('Draft reply'));
      await t.pumpAndSettle();

      expect(aiCalls, 0);
      expect(box.items, isEmpty);
      expect(find.text('My cake was spoiled'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Approve and copy'), findsNothing);

      store.failAdd = false;
      await t.tap(find.text('Retry'));
      await t.pumpAndSettle();

      expect(box.items.length, 1);
      expect(box.items.single.message, 'My cake was spoiled');
      expect(find.text('My cake was spoiled'), findsNothing);
      expect(find.text('Retry'), findsNothing);
    },
  );

  testWidgets('owner complaints page handles load and update failures', (
    t,
  ) async {
    final store = _FailingAddOnceStore()
      ..failAdd = false
      ..failLoad = true
      ..failMarkHandled = true;
    await store.add('Cake arrived melted', byHand: false);
    final box = ComplaintBox(store: store);

    currentRole.value = Role.owner;
    t.view.physicalSize = const Size(800, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);

    await t.pumpWidget(app(fakeAi, box));
    await t.pumpAndSettle();
    await t.tap(find.text('Complaints').last);
    await t.pumpAndSettle();

    expect(find.text('Retry'), findsOneWidget);
    store.failLoad = false;
    await t.tap(find.text('Retry'));
    await t.pumpAndSettle();

    expect(find.text('Cake arrived melted'), findsOneWidget);
    await t.tap(find.text('Mark handled'));
    await t.pumpAndSettle();
    expect(box.newCount, 1);
    expect(
      find.text('Could not mark complaint as handled. Try again.'),
      findsOneWidget,
    );

    store.failMarkHandled = false;
    await t.tap(find.text('Mark handled'));
    await t.pumpAndSettle();
    expect(box.newCount, 0);

    await t.tap(find.text('New').first);
    await t.pumpAndSettle();
    expect(find.text('No complaints.'), findsOneWidget);
  });

  testWidgets('staff can flag by hand and owner can release it back to reply', (
    t,
  ) async {
    var aiCalls = 0;
    final box = ComplaintBox();
    await start(
      t,
      app((q) {
        aiCalls++;
        return fakeAi(q);
      }, box),
    );
    await paste(t, 'Is the cake late today? I ordered for 5pm');
    await t.tap(find.text('Mark as complaint'));
    await t.pumpAndSettle();
    expect(box.items.single.byHand, isTrue);

    currentRole.value = Role.owner;
    await t.pumpAndSettle();
    await t.tap(find.text('Complaints').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Release to reply flow'));
    await t.pumpAndSettle();
    expect(box.items.single.status, ComplaintStatus.released);
    expect(find.text('Is the cake late today? I ordered for 5pm'), findsOne);

    // Released messages are not flagged again, even with "late" in them.
    await t.tap(find.text('Draft reply'));
    await t.pumpAndSettle();
    expect(aiCalls, 1);
  });
  testWidgets('login checks for empty fields and shows sign-in errors', (
    t,
  ) async {
    String? used;
    await t.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          onSignIn: (u, p, _) async {
            used = u;
            if (p != 'right') throw Exception('bad');
          },
        ),
      ),
    );
    await t.tap(find.text('Sign in'));
    await t.pump();
    expect(find.text('Please enter your username'), findsOneWidget);

    await t.enterText(find.byType(TextField).at(0), 'siti');
    await t.enterText(find.byType(TextField).at(1), 'wrong');
    await t.tap(find.text('Sign in'));
    await t.pumpAndSettle();
    expect(used, 'siti');
    expect(find.text('Wrong username or password.'), findsOneWidget);
  });

  testWidgets(
    'reply page asks for message when blank and shows daily limit message',
    (t) async {
      await start(
        t,
        app(
          (_) async => throw const AiUnavailable('daily_limit'),
          ComplaintBox(),
        ),
      );

      await t.tap(find.text('Draft reply'));
      await t.pumpAndSettle();
      expect(find.text("Paste the customer's message first."), findsOneWidget);

      await paste(t, 'Do you have pandan cake?');
      await t.tap(find.text('Draft reply'));
      await t.pumpAndSettle();
      expect(
        find.text("Today's 100 AI drafts are used up. Use a template reply."),
        findsOneWidget,
      );

      await tapText(t, templateReplies[1]);
      await t.pump();
      expect(find.text('Approve and copy'), findsOneWidget);
    },
  );

  testWidgets('complaints page Handled filter shows handled items only', (
    t,
  ) async {
    final store = MemoryComplaintStore();
    final open = await store.add('Open issue', byHand: false);
    final done = await store.add('Resolved issue', byHand: true);
    await store.markHandled(done!);
    final box = ComplaintBox(store: store);

    currentRole.value = Role.owner;
    t.view.physicalSize = const Size(800, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);

    await t.pumpWidget(app(fakeAi, box));
    await t.pumpAndSettle();
    await t.tap(find.text('Complaints').last);
    await t.pumpAndSettle();

    expect(find.text('Open issue'), findsOneWidget);
    expect(find.text('Resolved issue'), findsOneWidget);

    await t.tap(find.text('Handled').first);
    await t.pumpAndSettle();
    expect(open!.status, ComplaintStatus.newComplaint);
    expect(find.text('Open issue'), findsNothing);
    expect(find.text('Resolved issue'), findsOneWidget);
    expect(find.text('Mark handled'), findsNothing);
  });

  testWidgets(
    'owner release opens Reply with released status and sign out triggers callback',
    (t) async {
      final store = MemoryComplaintStore();
      await store.add('Late pickup', byHand: false);
      final box = ComplaintBox(store: store);
      var signedOut = 0;

      currentRole.value = Role.owner;
      t.view.physicalSize = const Size(800, 2400);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);

      await t.pumpWidget(
        MaterialApp(
          home: HomePage(
            draft: fakeAi,
            complaints: box,
            onSignOut: () => signedOut++,
          ),
        ),
      );
      await t.pumpAndSettle();

      expect(find.text('1'), findsOneWidget);
      await t.tap(find.text('Complaints').last);
      await t.pumpAndSettle();

      await t.tap(find.text('Release to reply flow'));
      await t.pumpAndSettle();
      expect(box.items.single.status, ComplaintStatus.released);
      expect(box.newCount, 0);
      expect(find.text('Late pickup'), findsOneWidget);
      expect(find.text('Draft reply'), findsOneWidget);

      await t.tap(find.byTooltip('Sign out'));
      await t.pumpAndSettle();
      expect(signedOut, 1);
    },
  );

  testWidgets('staff can open enquiries from HomePage and log reply comms', (
    t,
  ) async {
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async => null,
    );
    final enquiries = EnquiryBox();
    var aiApproved = 0;
    Uri? opened;

    currentRole.value = Role.staff;
    t.view.physicalSize = const Size(800, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);

    await t.pumpWidget(
      MaterialApp(
        home: HomePage(
          draft: fakeAi,
          complaints: ComplaintBox(),
          enquiries: enquiries,
          onAiApproved: () async => aiApproved++,
        ),
      ),
    );
    await t.pumpAndSettle();

    await t.tap(find.byTooltip('Enquiries'));
    await t.pumpAndSettle();
    expect(find.text('New enquiry'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();

    await t.tap(find.byIcon(Icons.chat_bubble_outline));
    await t.pumpAndSettle();
    await paste(t, 'Got pandan cake?');
    await t.tap(find.text('Draft reply'));
    await t.pumpAndSettle();
    await tapText(t, 'Approve and copy');
    await t.pumpAndSettle();
    expect(aiApproved, 1);
    expect(enquiries.commLog.single.channel, CommChannel.ai);

    final msgCtrl = TextEditingController(text: 'Any cakes?');
    addTearDown(msgCtrl.dispose);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ReplyPage(
            draft: (_) async => throw const AiUnavailable('network'),
            complaints: ComplaintBox(),
            message: msgCtrl,
            released: false,
            onChecked: () {},
            onApproved: () async => aiApproved++,
            enquiries: enquiries,
            onOpenUrl: (uri) async {
              opened = uri;
              return true;
            },
          ),
        ),
      ),
    );
    await t.tap(find.text('Draft reply'));
    await t.pumpAndSettle();
    await tapText(t, templateReplies.first);
    await t.pump();
    await tapText(t, 'Approve and copy');
    await t.pumpAndSettle();
    expect(aiApproved, 1);
    expect(enquiries.commLog.first.channel, CommChannel.template);

    await tapText(t, 'Open in WhatsApp');
    await t.pumpAndSettle();
    expect(opened?.host, 'wa.me');
    expect(enquiries.commLog.first.channel, CommChannel.whatsapp);
    expect(enquiries.commLog, hasLength(3));
  });
}
