-- FR-21 / FR-09 item 7: a points hold older than 7 days is released and alerted once.
-- Runs in one transaction and rolls back, so no test data is kept.

begin;

do $$
declare
  v_a    bigint;
  v_b    bigint;
  v_lot  bigint;
  v_left integer;
  v_status text;
  v_n    integer;
  v_phone text := '0199000021';
begin
  insert into public.orders (order_number, customer_name, customer_phone, channel, pickup_at)
  values ('MCH-2026-12-9201', 'FR21 Test', v_phone, 'walk_in', now())
  returning id into v_a;
  insert into public.orders (order_number, customer_name, customer_phone, channel, pickup_at)
  values ('MCH-2026-12-9202', 'FR21 Test', v_phone, 'walk_in', now())
  returning id into v_b;

  insert into public.points_lots (customer_phone, earned_order_id, points, points_left, expires_at)
  values (v_phone, v_a, 10, 10, now() + interval '12 months')
  returning id into v_lot;

  perform public.allocate_points(v_phone, v_a, 4);
  perform public.allocate_points(v_phone, v_b, 3);   -- lot now has 3 left

  -- Order A's hold is 8 days old (stale). Order B's is 6 days old (not stale).
  update public.points_holds set created_at = now() - interval '8 days' where order_id = v_a;
  update public.points_holds set created_at = now() - interval '6 days' where order_id = v_b;

  perform public.expire_stale_points_holds();

  -- 1. The stale hold is released.
  select status into v_status from public.points_holds where order_id = v_a limit 1;
  if v_status <> 'released' then
    raise exception 'FAIL 1: 8-day hold should be released, got %', v_status;
  end if;

  -- 2. The points go back to the lot (3 + 4 = 7).
  select points_left into v_left from public.points_lots where id = v_lot;
  if v_left <> 7 then
    raise exception 'FAIL 2: expected 7 points back on the lot, got %', v_left;
  end if;

  -- 3. The 6-day hold is untouched.
  select status into v_status from public.points_holds where order_id = v_b limit 1;
  if v_status <> 'held' then
    raise exception 'FAIL 3: 6-day hold should stay held, got %', v_status;
  end if;

  -- 4. Exactly one alert for the stale order, none for the non-stale one.
  select count(*) into v_n from public.notifications
   where dedupe_key = 'points_hold_stale:' || v_a;
  if v_n <> 1 then
    raise exception 'FAIL 4: expected 1 alert for order A, got %', v_n;
  end if;

  select count(*) into v_n from public.notifications
   where dedupe_key = 'points_hold_stale:' || v_b;
  if v_n <> 0 then
    raise exception 'FAIL 5: order B should have no alert, got %', v_n;
  end if;

  -- 5. Running the job again does not add a second alert.
  perform public.expire_stale_points_holds();
  select count(*) into v_n from public.notifications
   where dedupe_key = 'points_hold_stale:' || v_a;
  if v_n <> 1 then
    raise exception 'FAIL 6: re-run created a duplicate alert, count is %', v_n;
  end if;

  raise notice 'FR-21 points hold alert: all 6 checks passed';
end;
$$;

rollback;