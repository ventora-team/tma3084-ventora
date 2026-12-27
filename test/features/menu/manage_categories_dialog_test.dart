import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mawar_cake_house/features/menu/data/category_store.dart';
import 'package:mawar_cake_house/features/menu/data/menu_repository.dart';
import 'package:mawar_cake_house/features/menu/domain/category_repository.dart';
import 'package:mawar_cake_house/features/menu/presentation/manage_categories_dialog.dart';

/// Any menu store call returns an empty success.
class _StubStore implements MenuStore {
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

void main() {

  testWidgets('rejects duplicate category names', (t) async {
    t.view.devicePixelRatio = 1.0;
    t.view.physicalSize = const Size(800, 1600);
addTearDown(() {
  t.view.resetPhysicalSize();
  t.view.resetDevicePixelRatio();
});
    final repo = CategoryRepository(
      menu: MenuRepository(_StubStore()),
      store: MemoryCategoryStore(),
    );
    await repo.load();

    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showManageCategories(context, repo),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await t.tap(find.text('Open'));
    await t.pumpAndSettle();

    await t.enterText(find.byType(TextField), 'Limited');
    await t.tap(find.text('Add category'));
    await t.pumpAndSettle();

    expect(
      find.text('"Limited" is already in the list.'),
      findsOneWidget,
    );

    await t.tap(find.text('Done'));
    await t.pumpAndSettle();
  });

  testWidgets('rejects reserved category names', (t) async {
     t.view.devicePixelRatio = 1.0;
     t.view.physicalSize = const Size(800, 1600);
  addTearDown(() {
    t.view.resetPhysicalSize();
    t.view.resetDevicePixelRatio();
  });
    final repo = CategoryRepository(
      menu: MenuRepository(_StubStore()),
      store: MemoryCategoryStore(),
    );
    await repo.load();

    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showManageCategories(context, repo),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await t.tap(find.text('Open'));
    await t.pumpAndSettle();

    await t.enterText(find.byType(TextField), 'Unassigned');
    await t.tap(find.text('Add category'));
    await t.pumpAndSettle();

    expect(
      find.text('"Unassigned" is reserved.'),
      findsOneWidget,
    );

    await t.tap(find.text('Done'));
    await t.pumpAndSettle();
  });

  testWidgets('owner adds, removes and closes categories in the dialog', (
    t,
  ) async {
    t.view.devicePixelRatio = 1.0;
    t.view.physicalSize = const Size(800, 1600);
    addTearDown(() {
      t.view.resetPhysicalSize();
      t.view.resetDevicePixelRatio();
    });

    final repo = CategoryRepository(
      menu: MenuRepository(_StubStore()),
      store: MemoryCategoryStore(),
    );
    await repo.load();

    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showManageCategories(context, repo),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Open'));
    await t.pumpAndSettle();

    expect(find.text('Categories'), findsOneWidget);
    expect(find.text('Limited'), findsOneWidget);

    await t.enterText(find.byType(TextField), 'Seasonal');
    await t.tap(find.text('Add category'));
    await t.pumpAndSettle();
    expect(find.text('Seasonal'), findsOneWidget);

    await t.tap(find.byTooltip('Remove Seasonal'));
    await t.pumpAndSettle();
    expect(find.text('Seasonal'), findsNothing);

    await t.tap(find.text('Done'));
    await t.pumpAndSettle();
    expect(find.text('Categories'), findsNothing);
  });
}
