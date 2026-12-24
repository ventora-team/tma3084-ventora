import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mawar_cake_house/features/inventory/domain/unit_repository.dart';
import 'package:mawar_cake_house/features/inventory/presentation/manage_units_dialog.dart';

void main() {
  testWidgets('adds, rejects and removes units in the dialog', (t) async {
    t.view.devicePixelRatio = 1.0;
    t.view.physicalSize = const Size(800, 1600);
    addTearDown(() {
      t.view.resetPhysicalSize();
      t.view.resetDevicePixelRatio();
    });

    // Units are shared static state, so this test removes what it adds.
    final repo = UnitRepository(isInUse: (_) => false);

    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showManageUnits(context, repo),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Open'));
    await t.pumpAndSettle();

    expect(find.text('Units'), findsOneWidget);
    expect(find.text('kg'), findsOneWidget);

    await t.enterText(find.byType(TextField), 'box');
    await t.tap(find.text('Add unit'));
    await t.pumpAndSettle();
    expect(find.text('box'), findsOneWidget);

    await t.enterText(find.byType(TextField), '1x');
    await t.tap(find.text('Add unit'));
    await t.pumpAndSettle();
    expect(find.text('Use letters only, up to 10 characters.'), findsOneWidget);

    await t.tap(find.byTooltip('Remove box'));
    await t.pumpAndSettle();
    expect(find.text('box'), findsNothing);

    await t.tap(find.text('Done'));
    await t.pumpAndSettle();
    expect(find.text('Units'), findsNothing);
  });
}
