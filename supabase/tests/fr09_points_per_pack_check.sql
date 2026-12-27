-- FR-09 points per pack local check (SRS v1.1 FR-09 item 3).
-- Run after `supabase migration up --include-all` on the local database. Everything is
-- rolled back at the end, so no test data is kept. If an insert fails on a column that was
-- added after this was written, add that column to the insert and run again.

begin;

do $$
declare
  v_prod    bigint;
  v_small   bigint;
  v_large   bigint;
  v_order   bigint;
  v_order2  bigint;
  v_points  integer;
begin
  -- Product with two sizes: 6 points per pack for Small, 10 for Large (different prices).
  insert into public.products (name, category) values ('FR09 test cake', 'test')
  returning id into v_prod;
  insert into public.product_sizes (product_id, label, price_sen, points_per_pack)
  values (v_prod, 'Small', 1000, 6) returning id into v_small;
  insert into public.product_sizes (product_id, label, price_sen, points_per_pack)
  values (v_prod, 'Large', 9000, 10) returning id into v_large;

  -- Order: 2 packs Small and 1 pack Large. Expected: 2 x 6 + 1 x 10 = 22 points.
  insert into public.orders (customer_name, customer_phone, channel, pickup_at)
  values ('FR09 Test', '0123456789', 'walk_in', now())
  returning id into v_order;
  insert into public.order_items (order_id, product_id, size_id, quantity, unit_price_sen)
  values (v_order, v_prod, v_small, 2, 1000),
         (v_order, v_prod, v_large, 1, 9000);

  perform public.earn_order_points(v_order);
  select coalesce(sum(points), 0) into v_points
    from public.points_lots where earned_order_id = v_order and not voided;
  if v_points <> 22 then
    raise exception 'FAIL 1: expected 22 points, got %', v_points;
  end if;

  -- Each order earns once: a second call adds nothing.
  perform public.earn_order_points(v_order);
  select coalesce(sum(points), 0) into v_points
    from public.points_lots where earned_order_id = v_order and not voided;
  if v_points <> 22 then
    raise exception 'FAIL 2: a second call changed the points to %', v_points;
  end if;

  -- An item with no size earns nothing.
  insert into public.orders (customer_name, customer_phone, channel, pickup_at)
  values ('FR09 Test', '0123456789', 'walk_in', now())
  returning id into v_order2;
  insert into public.order_items (order_id, product_id, size_id, quantity, unit_price_sen)
  values (v_order2, v_prod, null, 3, 1000);
  perform public.earn_order_points(v_order2);
  if exists (select 1 from public.points_lots where earned_order_id = v_order2) then
    raise exception 'FAIL 3: an order with no size earned points';
  end if;

  -- Transitional sync: changing the product's points value updates every size.
  update public.products set points_value = 3 where id = v_prod;
  if exists (select 1 from public.product_sizes
             where product_id = v_prod and points_per_pack <> 3) then
    raise exception 'FAIL 4: product points value did not reach every size';
  end if;

  raise notice 'FR-09 points per pack: all 4 checks passed';
end;
$$;

rollback;
