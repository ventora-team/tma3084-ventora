import 'package:flutter_test/flutter_test.dart';
import 'package:mawar_cake_house/features/orders/data/supabase_order_store.dart';
import 'package:mawar_cake_house/features/orders/domain/order.dart';

void main() {
  test('database order statuses map to app statuses', () {
    expect(
      SupabaseOrderStore.statusFromDb('pending_confirmation'),
      OrderStatus.received,
    );
    expect(
      SupabaseOrderStore.statusFromDb('confirmed'),
      OrderStatus.depositPaid,
    );
    expect(SupabaseOrderStore.statusFromDb('preparing'), OrderStatus.preparing);
    expect(SupabaseOrderStore.statusFromDb('ready'), OrderStatus.ready);
    expect(SupabaseOrderStore.statusFromDb('completed'), OrderStatus.collected);
  });

  test('an unknown database status shows as received', () {
    expect(
      SupabaseOrderStore.statusFromDb('something_new'),
      OrderStatus.received,
    );
  });
}
