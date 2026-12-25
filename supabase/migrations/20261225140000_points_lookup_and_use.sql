-- FR-09: staff look up a points customer and apply points to an order.
-- Staff see only name, points balance and whether the customer can redeem (SRS FR-09).
-- Lookup works only for a +60 phone number that has an order on record (owner, 21 Dec).

create or replace function public.points_lookup(p_phone text)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_name text;
  v_balance integer;
begin
  if auth.uid() is null or not public.is_staff() then
    raise exception 'Only active staff can look up points.';
  end if;
  if p_phone is null or p_phone !~ '^\+60[0-9]{8,10}$' then
    raise exception 'Enter the phone number in +60 format.';
  end if;
  if not exists (select 1 from public.orders where customer_phone = p_phone) then
    return jsonb_build_object('found', false);
  end if;

  select customer_name into v_name
  from public.orders
  where customer_phone = p_phone and coalesce(customer_name, '') <> ''
  order by id desc
  limit 1;

  select coalesce(sum(points_left), 0)::integer into v_balance
  from public.points_lots
  where customer_phone = p_phone and not voided and expires_at > pg_catalog.now();

  return jsonb_build_object(
    'found', true,
    'name', coalesce(v_name, ''),
    'balance', v_balance,
    'can_redeem', v_balance >= 100
  );
end;
$$;

revoke all on function public.points_lookup(text) from public, anon;
grant execute on function public.points_lookup(text) to authenticated;

-- Walk-in quick sale now takes points as well.
drop function if exists public.create_walk_in_sale(text, text, text, jsonb, bigint);

create or replace function public.create_walk_in_sale(
  p_customer_name  text,
  p_customer_phone text,
  p_allergies      text,
  p_items          jsonb,
  p_voucher_id     bigint default null::bigint,
  p_points         integer default 0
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
    p_voucher_id,
    p_points
  );
  v_order_id := (v_result->>'order_id')::bigint;

  perform public.record_payment(v_order_id, 'full', 'cash');
  perform public.set_order_status(v_order_id, 'preparing', 'Walk-in sale');
  perform public.set_order_status(v_order_id, 'ready', 'Walk-in sale');
  perform public.set_order_status(v_order_id, 'completed', 'Walk-in sale');

  return v_result || jsonb_build_object('status', 'completed');
end;
$$;

revoke all on function public.create_walk_in_sale(text, text, text, jsonb, bigint, integer) from public, anon;
grant execute on function public.create_walk_in_sale(text, text, text, jsonb, bigint, integer) to authenticated;
