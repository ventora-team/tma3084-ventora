import 'package:flutter_test/flutter_test.dart';
import 'package:mawar_cake_house/features/orders/data/supabase_order_store.dart';
import 'package:mawar_cake_house/features/orders/domain/order.dart';

void main() {
  test('app status maps to the database status for each step (FR-04)', () {
    expect(
      SupabaseOrderStore.statusToDb(OrderStatus.received),
      'pending_confirmation',
    );
    expect(SupabaseOrderStore.statusToDb(OrderStatus.depositPaid), 'confirmed');
    expect(SupabaseOrderStore.statusToDb(OrderStatus.preparing), 'preparing');
    expect(SupabaseOrderStore.statusToDb(OrderStatus.ready), 'ready');
    expect(SupabaseOrderStore.statusToDb(OrderStatus.collected), 'completed');
  });
}
