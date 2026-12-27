import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mawar_cake_house/features/menu/data/category_store.dart';
import 'package:mawar_cake_house/features/menu/data/menu_repository.dart';
import 'package:mawar_cake_house/features/menu/presentation/menu_item_form_screen.dart';

void main() {
  Future<void> pumpForm(WidgetTester t, {MenuItem? item}) async {
    // Tall enough that the Save button is on screen without scrolling.
    t.view.physicalSize = const Size(800, 1400);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);

    await t.pumpWidget(
      MaterialApp(
        home: MenuItemFormScreen(
          item: item,
          categoryStore: MemoryCategoryStore(),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> tapSave(WidgetTester t) async {
    await t.ensureVisible(find.text('Save Changes'));
    await t.tap(find.text('Save Changes'));
    await t.pump();
  }

  Future<void> addSize(WidgetTester t) async {
    await t.ensureVisible(find.text('Add size'));
    await t.tap(find.text('Add size'));
    await t.pumpAndSettle();
  }

  Future<void> fillValidSize(WidgetTester t) async {
    await t.enterText(find.widgetWithText(TextField, 'Size label'), 'Small');
    await t.enterText(find.widgetWithText(TextField, 'Price'), '10');
  }

  Finder loyaltyPointsField() {
    return find.byWidgetPredicate(
      (w) =>
          w is TextField &&
          w.decoration?.labelText == 'Points per pack (loyalty)',
    );
  }

  testWidgets('a new item shows the new-item title', (t) async {
    await pumpForm(t);
    expect(find.text('New menu item'), findsOneWidget);
  });

  testWidgets('editing an item fills in its name and price', (t) async {
    await pumpForm(
      t,
      item: MenuItem(
        id: '3',
        name: 'Chiffon',
        category: 'Cake',
        priceSen: 1250,
      ),
    );

    expect(find.text('Edit menu item'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is TextField && w.controller?.text == 'Chiffon',
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (w) => w is TextField && w.controller?.text == '12.50',
      ),
      findsOneWidget,
    );
  });

  testWidgets('a blank name is rejected before any save', (t) async {
    await pumpForm(t);
    await tapSave(t);
    expect(find.text('Enter a name.'), findsOneWidget);
  });

  testWidgets('a price that is not a number is rejected', (t) async {
    await pumpForm(t);
    await t.enterText(find.widgetWithText(TextField, 'Name'), 'Cake');
    await addSize(t);

    await t.enterText(find.widgetWithText(TextField, 'Size label'), 'Small');
    await t.enterText(find.widgetWithText(TextField, 'Price'), 'abc');
    await tapSave(t);

    expect(find.text('Enter a valid price.'), findsOneWidget);
  });

  testWidgets('negative loyalty points are rejected', (t) async {
    await pumpForm(t);
    await t.enterText(find.widgetWithText(TextField, 'Name'), 'Cake');
    await addSize(t);
    await fillValidSize(t);

    await t.enterText(loyaltyPointsField(), '-5');
    await tapSave(t);

    expect(find.text('Enter whole points, 0 or more.'), findsOneWidget);
  });

  testWidgets('decimal loyalty points are rejected', (t) async {
    await pumpForm(t);
    await t.enterText(find.widgetWithText(TextField, 'Name'), 'Cake');
    await addSize(t);
    await fillValidSize(t);

    await t.enterText(loyaltyPointsField(), '2.5');
    await tapSave(t);

    expect(find.text('Enter whole points, 0 or more.'), findsOneWidget);
  });

  testWidgets('non-numeric loyalty points are rejected', (t) async {
    await pumpForm(t);
    await t.enterText(find.widgetWithText(TextField, 'Name'), 'Cake');
    await addSize(t);
    await fillValidSize(t);

    await t.enterText(loyaltyPointsField(), 'abc');
    await tapSave(t);

    expect(find.text('Enter whole points, 0 or more.'), findsOneWidget);
  });

  testWidgets('a weight pack without a pack weight is rejected', (t) async {
    await pumpForm(t);
    await t.enterText(find.widgetWithText(TextField, 'Name'), 'Cake');
    await addSize(t);

    await t.enterText(find.widgetWithText(TextField, 'Size label'), 'Half kg');
    await t.enterText(find.widgetWithText(TextField, 'Price'), '20');

    await t.ensureVisible(find.text('Count (per piece or box)'));
    await t.tap(find.text('Count (per piece or box)'));
    await t.pumpAndSettle();
    await t.tap(find.text('Weight pack').last);
    await t.pumpAndSettle();

    await tapSave(t);
    expect(find.text('Enter the pack weight in whole grams.'), findsOneWidget);
  });
}
