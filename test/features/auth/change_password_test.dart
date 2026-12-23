import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mawar_cake_house/features/auth/presentation/change_password_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  late List<String> saved;
  var done = 0;
  var signedOut = 0;

  setUp(() {
    saved = [];
    done = 0;
    signedOut = 0;
  });

  Future<void> pumpScreen(
    WidgetTester t, {
    Future<void> Function(String)? save,
  }) async {
    t.view.physicalSize = const Size(800, 1200);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        home: ChangePasswordScreen(
          onDone: () => done++,
          onSignOut: () => signedOut++,
          save:
              save ??
              (p) async {
                saved.add(p);
              },
        ),
      ),
    );
  }

  Future<void> fill(WidgetTester t, String first, String second) async {
    await t.enterText(find.byType(TextField).at(0), first);
    await t.enterText(find.byType(TextField).at(1), second);
    await t.tap(find.text('Change password'));
    await t.pump();
  }

  testWidgets('rejects a password shorter than 8 characters', (t) async {
    await pumpScreen(t);
    await fill(t, 'short', 'short');

    expect(
      find.text('Password must be at least 8 characters.'),
      findsOneWidget,
    );
    expect(saved, isEmpty);
    expect(done, 0);
  });

  testWidgets('rejects a confirmation that does not match', (t) async {
    await pumpScreen(t);
    await fill(t, 'newpassword1', 'newpassword2');

    expect(find.text('Passwords must match.'), findsOneWidget);
    expect(saved, isEmpty);
    expect(done, 0);
  });

  testWidgets('saves a valid password and reports done', (t) async {
    await pumpScreen(t);
    await fill(t, 'newpassword1', 'newpassword1');
    await t.pumpAndSettle();

    expect(saved, ['newpassword1']);
    expect(done, 1);
  });

  testWidgets('shows an error and stays when saving fails', (t) async {
    await pumpScreen(t, save: (_) async => throw Exception('network'));
    await fill(t, 'newpassword1', 'newpassword1');
    await t.pumpAndSettle();

    expect(find.text('Could not change password. Try again.'), findsOneWidget);
    expect(done, 0);
  });

  testWidgets('sign out calls onSignOut without saving', (t) async {
    await pumpScreen(t);
    await t.tap(find.text('Sign out'));
    await t.pump();

    expect(signedOut, 1);
    expect(saved, isEmpty);
  });

  testWidgets(
    'says why the new password was refused (same as temporary)',
    (t) async {
      await pumpScreen(
        t,
        save: (_) async => throw AuthException(
          'New password should be different from the old password.',
          code: 'same_password',
        ),
      );
      await fill(t, 'newpassword1', 'newpassword1');
      await t.pumpAndSettle();

      expect(
        find.text('Choose a password different from your temporary one.'),
        findsOneWidget,
      );
      expect(done, 0);
    },
  );

  test('maps known auth codes and keeps the generic message otherwise', () {
    expect(
      changePasswordErrorMessage(AuthException('weak', code: 'weak_password')),
      'That password is too weak. Choose a stronger one.',
    );
    expect(
      changePasswordErrorMessage(Exception('network')),
      'Could not change password. Try again.',
    );
  });
}
