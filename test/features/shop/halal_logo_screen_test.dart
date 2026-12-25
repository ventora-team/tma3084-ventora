import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mawar_cake_house/features/shop/data/shop_logo_store.dart';
import 'package:mawar_cake_house/features/shop/presentation/halal_logo_screen.dart';

/// Stands in for the Supabase-backed store. No logo is uploaded yet.
class _NoLogoStore extends ShopLogoStore {
  @override
  Future<String?> fetchHalalLogoUrl() async => null;
}

void main() {
  testWidgets('halal logo screen says no logo is uploaded yet', (t) async {
    await t.pumpWidget(
      MaterialApp(home: HalalLogoScreen(store: _NoLogoStore())),
    );
    await t.pump();

    expect(find.text('Halal logo'), findsWidgets);
    expect(find.text('No logo uploaded yet.'), findsOneWidget);
    expect(find.text('Choose logo'), findsOneWidget);
  });
}
