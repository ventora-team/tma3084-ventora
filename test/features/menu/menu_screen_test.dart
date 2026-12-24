import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mawar_cake_house/features/menu/data/category_store.dart';
import 'package:mawar_cake_house/features/menu/presentation/menu_screen.dart';

void main() {
  testWidgets('menu screen shows the category chips and an Add button', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(body: MenuScreen(categoryStore: MemoryCategoryStore())),
      ),
    );
    await t.pump(const Duration(milliseconds: 50));

    expect(find.text('All'), findsOneWidget);
    expect(find.text('Cake'), findsWidgets);
    expect(find.text('Add item'), findsOneWidget);
  });

  testWidgets('menu screen reports a load failure when there is no database', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(body: MenuScreen(categoryStore: MemoryCategoryStore())),
      ),
    );
    // Two frames: the failed load completes, then the screen rebuilds.
    await t.pump(const Duration(milliseconds: 50));
    await t.pump(const Duration(milliseconds: 50));

    expect(find.text('Could not load menu'), findsOneWidget);
  });
}
