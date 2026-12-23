import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mawar_cake_house/features/admin/presentation/staff_roles_page.dart';

typedef _Invoke = Future<void> Function(String fn, Map<String, dynamic> body);

List<Map<String, dynamic>> _sampleRows() => [
  {'id': '1', 'username': 'owner', 'role': 'owner', 'active': true},
  {'id': '2', 'username': 'nasriq', 'role': 'staff', 'active': true},
  {'id': '3', 'username': 'habib', 'role': 'staff', 'active': false},
];

/// Wraps the page in a Scaffold, the same way AdminPage does in the app.
/// The Scaffold provides the ScaffoldMessenger used for error messages.
Widget _app({bool isOwner = true, _Invoke? invoke}) {
  return MaterialApp(
    home: Scaffold(
      body: StaffRolesPage(
        isOwner: isOwner,
        loadStaff: () async => _sampleRows(),
        invoke: invoke ?? (String fn, Map<String, dynamic> body) async {},
      ),
    ),
  );
}

/// Makes the test window tall enough that the whole page is on screen.
void _tallScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _tapRegister(WidgetTester tester) async {
  final button = find.widgetWithText(FilledButton, 'Register New Staff');
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pump();
}

void main() {
  testWidgets('lists staff without the owner', (tester) async {
    _tallScreen(tester);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    expect(find.text('owner'), findsNothing);
    expect(find.text('nasriq'), findsWidgets);
    expect(find.text('habib (inactive)'), findsOneWidget);
    expect(find.text('Staff members (2)'), findsOneWidget);
  });

  testWidgets('owner sees role dropdowns, others do not', (tester) async {
    _tallScreen(tester);
    await tester.pumpWidget(_app(isOwner: true));
    await tester.pumpAndSettle();
    // Two role dropdowns (one per staff row) plus the reset-password dropdown.
    // Two role dropdowns (one per staff row) plus the reset-password dropdown.
    expect(find.byType(DropdownButton<String>), findsNWidgets(3));
    expect(find.text('RESET PASSWORD'), findsOneWidget);

    await tester.pumpWidget(_app(isOwner: false));
    await tester.pumpAndSettle();
    // Admins see no role or reset dropdowns; only the owner resets passwords.
    expect(find.byType(DropdownButton<String>), findsNothing);
    expect(find.text('RESET PASSWORD'), findsNothing);
  });

  testWidgets('deactivate calls admin-set-active with active false', (
    tester,
  ) async {
    _tallScreen(tester);
    String? calledFn;
    Map<String, dynamic>? calledBody;

    await tester.pumpWidget(
      _app(
        invoke: (String fn, Map<String, dynamic> body) async {
          calledFn = fn;
          calledBody = body;
        },
      ),
    );
    await tester.pumpAndSettle();

    final button = find.text('Deactivate');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(calledFn, 'admin-set-active');
    expect(calledBody?['active'], false);
  });

  testWidgets('blocks a username that already exists', (tester) async {
    _tallScreen(tester);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(2), 'nasriq');
    await tester.enterText(find.byType(TextField).at(3), 'longpassword');
    await _tapRegister(tester);

    expect(find.text('Username already exists.'), findsOneWidget);
  });

  testWidgets('rejects a short password', (tester) async {
    _tallScreen(tester);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(2), 'newstaff');
    await tester.enterText(find.byType(TextField).at(3), '1234');
    await _tapRegister(tester);

    expect(
      find.text('Password must be at least 8 characters.'),
      findsOneWidget,
    );
  });
}
