-- Walk-in quick sale: one call creates a walk-in order, records the full cash
-- payment and moves it to Collected (completed). Runs in one transaction, so a
-- failure part-way leaves no half-finished order.
-- Cash only: other methods wait for verification, and an order cannot be completed
-- until its payment is confirmed (set_order_status rule).
-- Calls the existing functions, so their rules (voucher, totals, transitions) still apply.

create or replace function public.create_walk_in_sale(
  p_customer_name  text,
  p_customer_phone text,
  p_allergies      text,
  p_items          jsonb,
  p_voucher_id     bigint default null::bigint
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_staff_id uuid := auth.uid();
  v_result   jsonb;
  v_order_id bigint;
begin
  if v_staff_id is null or not public.is_staff() then
    raise exception 'Only active staff can create orders.';
  end if;

  v_result := public.create_order_with_voucher(
    p_customer_name,
    p_customer_phone,
    'walk_in',
    null,
    p_allergies,
    '',
    p_items,
    p_voucher_id
  );
  v_order_id := (v_result->>'order_id')::bigint;

  -- Full cash payment, confirmed at once.
  perform public.record_payment(v_order_id, 'full', 'cash');

  -- Walk-in goes straight through to Collected (stored as completed).
  perform public.set_order_status(v_order_id, 'preparing', 'Walk-in sale');
  perform public.set_order_status(v_order_id, 'ready', 'Walk-in sale');
  perform public.set_order_status(v_order_id, 'completed', 'Walk-in sale');

  return v_result || jsonb_build_object('status', 'completed');
end;
$$;

revoke all on function public.create_walk_in_sale(text, text, text, jsonb, bigint) from public, anon;
grant execute on function public.create_walk_in_sale(text, text, text, jsonb, bigint) to authenticated;
