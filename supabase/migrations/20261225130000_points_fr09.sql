-- FR-09 points (SRS 3.2 FR-09; owner decisions 21-22 Dec 2026).
-- 1 point = 10 sen. Earn: quantity x product points value, rounded down, once an order is
-- Completed and fully paid; expires 12 months after completion. Use: minimum 100 points, cap
-- 10% of the grand total after vouchers incl. SST, points reduce the balance (counted as paid).
-- Points are held when an order is created, used when Completed, released when Cancelled.
-- Reopening a Completed order reverses its earned points and returns the used points to their
-- original lots (only if still valid). Points customers are identified by phone number.
-- Voucher point costs are removed: create_order_with_voucher no longer deducts points.
-- Test points in points_ledger are cleared (owner confirmed test data, 25 Dec 2026).

alter table public.products add column if not exists points_value integer not null default 0
  check (points_value >= 0);
alter table public.orders add column if not exists points_applied integer not null default 0
  check (points_applied >= 0);

create table if not exists public.points_lots (
  id              bigint generated always as identity primary key,
  customer_phone  text not null,
  earned_order_id bigint references public.orders (id) on delete set null,
  points          integer not null check (points > 0),
  points_left     integer not null check (points_left >= 0),
  expires_at      timestamptz not null,
  voided          boolean not null default false,
  created_at      timestamptz not null default pg_catalog.now()
);
create index if not exists points_lots_phone_idx on public.points_lots (customer_phone);
create index if not exists points_lots_order_idx on public.points_lots (earned_order_id);

create table if not exists public.points_holds (
  id         bigint generated always as identity primary key,
  order_id   bigint not null references public.orders (id) on delete cascade,
  lot_id     bigint not null references public.points_lots (id),
  points     integer not null check (points > 0),
  status     text not null default 'held' check (status in ('held', 'used', 'released')),
  created_at timestamptz not null default pg_catalog.now()
);
create index if not exists points_holds_order_idx on public.points_holds (order_id);

alter table public.points_lots enable row level security;
alter table public.points_holds enable row level security;
drop policy if exists "staff read points lots" on public.points_lots;
create policy "staff read points lots" on public.points_lots
  for select to authenticated using (public.is_staff());
drop policy if exists "staff read points holds" on public.points_holds;
create policy "staff read points holds" on public.points_holds
  for select to authenticated using (public.is_staff());
revoke all on public.points_lots, public.points_holds from anon;

-- Balance = points still usable (not voided, not expired). Staff see only this total.
create or replace view public.points_balance with (security_invoker = true) as
  select customer_phone, sum(points_left)::integer as balance
  from public.points_lots
  where not voided and expires_at > pg_catalog.now()
  group by customer_phone;

-- Internal helpers (called by the functions below, not by the app).
create or replace function public.allocate_points(p_phone text, p_order_id bigint, p_points integer)
returns void
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_remaining integer := p_points;
  v_lot record;
  v_take integer;
begin
  if p_points <= 0 then
    return;
  end if;

  -- Earliest-expiring lots first (FIFO by expiry).
  for v_lot in
    select id, points_left
    from public.points_lots
    where customer_phone = p_phone
      and not voided
      and points_left > 0
      and expires_at > pg_catalog.now()
    order by expires_at asc, id asc
    for update
  loop
    exit when v_remaining <= 0;
    v_take := least(v_remaining, v_lot.points_left);
    update public.points_lots set points_left = points_left - v_take where id = v_lot.id;
    insert into public.points_holds (order_id, lot_id, points, status)
    values (p_order_id, v_lot.id, v_take, 'held');
    v_remaining := v_remaining - v_take;
  end loop;

  if v_remaining > 0 then
    raise exception 'Not enough points. Required: %, available: %.',
      p_points, p_points - v_remaining;
  end if;
end;
$$;

create or replace function public.reserve_order_points(p_order_id bigint)
returns void
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_phone text;
  v_points integer;
begin
  select customer_phone, points_applied into v_phone, v_points
  from public.orders where id = p_order_id;

  if coalesce(v_points, 0) <= 0 then
    return;
  end if;
  if exists (
    select 1 from public.points_holds
    where order_id = p_order_id and status in ('held', 'used')
  ) then
    return;
  end if;

  perform public.allocate_points(v_phone, p_order_id, v_points);
end;
$$;

create or replace function public.release_order_points(p_order_id bigint)
returns void
language plpgsql
security definer
set search_path to ''
as $$
begin
  update public.points_lots l
  set points_left = l.points_left + h.points
  from public.points_holds h
  where h.lot_id = l.id and h.order_id = p_order_id and h.status = 'held';

  update public.points_holds
  set status = 'released'
  where order_id = p_order_id and status = 'held';
end;
$$;

create or replace function public.earn_order_points(p_order_id bigint)
returns void
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_phone text;
  v_points integer;
begin
  select o.customer_phone,
         coalesce((
           select sum(oi.quantity * p.points_value)
           from public.order_items oi
           join public.products p on p.id = oi.product_id
           where oi.order_id = o.id
         ), 0)::integer
  into v_phone, v_points
  from public.orders o
  where o.id = p_order_id;

  if coalesce(v_phone, '') = '' or coalesce(v_points, 0) <= 0 then
    return;
  end if;
  -- A customer who withdrew consent earns nothing new (existing points stay usable).
  if exists (
    select 1 from public.loyalty_consents c
    where c.customer_phone = v_phone and not c.consent_given
  ) then
    return;
  end if;
  -- Each completion earns once.
  if exists (
    select 1 from public.points_lots
    where earned_order_id = p_order_id and not voided
  ) then
    return;
  end if;

  insert into public.points_lots (customer_phone, earned_order_id, points, points_left, expires_at)
  values (v_phone, p_order_id, v_points, v_points, pg_catalog.now() + interval '12 months');
end;
$$;

create or replace function public.reverse_order_points(p_order_id bigint)
returns void
language plpgsql
security definer
set search_path to ''
as $$
begin
  -- Points earned on this order are reversed.
  update public.points_lots
  set voided = true, points_left = 0
  where earned_order_id = p_order_id and not voided;

  -- Points used on this order go back to their lots, with the original expiry.
  if exists (
    select 1
    from public.points_holds h
    join public.points_lots l on l.id = h.lot_id
    where h.order_id = p_order_id
      and h.status = 'used'
      and (l.voided or l.expires_at <= pg_catalog.now())
  ) then
    raise exception 'These points have expired, so the order cannot be reopened.';
  end if;

  update public.points_lots l
  set points_left = l.points_left + h.points
  from public.points_holds h
  where h.lot_id = l.id and h.order_id = p_order_id and h.status = 'used';

  update public.points_holds
  set status = 'released'
  where order_id = p_order_id and status = 'used';
end;
$$;

revoke all on function public.allocate_points(text, bigint, integer) from public, anon, authenticated;
revoke all on function public.reserve_order_points(bigint) from public, anon, authenticated;
revoke all on function public.release_order_points(bigint) from public, anon, authenticated;
revoke all on function public.earn_order_points(bigint) from public, anon, authenticated;
revoke all on function public.reverse_order_points(bigint) from public, anon, authenticated;

-- Order creation: the function signature gains p_points, so the old one is replaced.
drop function if exists public.create_order_with_voucher(text, text, text, timestamptz, text, text, jsonb, bigint);

create or replace function public.create_order_with_voucher(
  p_customer_name  text,
  p_customer_phone text,
  p_channel        text,
  p_pickup_at      timestamptz,
  p_allergies      text,
  p_notes          text,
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
    v_staff_id uuid;
    v_name text;
    v_phone text;
    v_item_count integer;
    v_valid_count integer;

    v_subtotal bigint := 0;
    v_eligible_subtotal bigint := 0;
    v_discount bigint := 0;
    v_net bigint := 0;
    v_sst bigint := 0;
    v_grand bigint := 0;
    v_deposit integer := 0;
    v_sst_rate integer := 6;

    v_order_id bigint;
    v_number text;
    v_voucher public.vouchers%ROWTYPE;

    v_available bigint := 0;
    v_remaining bigint := 0;
    v_take bigint;
    v_bucket record;
    v_today date;
    v_future boolean;
    v_points_applied integer := 0;
BEGIN
    -- 1. Validate staff
    v_staff_id := auth.uid();

    IF v_staff_id IS NULL OR NOT public.is_staff() THEN
        RAISE EXCEPTION 'Only active staff can create orders.';
    END IF;

    -- 2. Validate customer information (SRS FR-01 rules)
    v_name := pg_catalog.btrim(COALESCE(p_customer_name, ''));
    v_phone := pg_catalog.btrim(COALESCE(p_customer_phone, ''));
    v_today := (pg_catalog.now() AT TIME ZONE 'Asia/Kuching')::date;

    -- Walk-in orders with no collection time default to now (SRS FR-01; TO CONFIRM by owner)
    IF p_pickup_at IS NULL AND p_channel = 'walk_in' THEN
        p_pickup_at := pg_catalog.now();
    END IF;

    IF p_pickup_at IS NULL THEN
        RAISE EXCEPTION 'Pickup date and time are required.';
    END IF;

    v_future := (p_pickup_at AT TIME ZONE 'Asia/Kuching')::date > v_today;

    IF p_channel IS NULL OR p_channel NOT IN (
        'walk_in', 'whatsapp', 'phone',
        'tiktok', 'facebook', 'other'
    ) THEN
        RAISE EXCEPTION 'Invalid order channel.';
    END IF;

    IF p_channel <> 'walk_in' AND v_name = '' THEN
        RAISE EXCEPTION 'A customer name is needed for this order.';
    END IF;

    IF v_future AND (v_name = '' OR v_phone = '') THEN
        RAISE EXCEPTION 'A future pickup needs the customer name and phone number.';
    END IF;

    -- 3. Validate products
    IF p_items IS NULL
       OR pg_catalog.jsonb_typeof(p_items) <> 'array'
       OR pg_catalog.jsonb_array_length(p_items) = 0 THEN
        RAISE EXCEPTION 'At least one product is required.';
    END IF;

    -- Serialize redemption attempts for this customer
    PERFORM pg_catalog.pg_advisory_xact_lock(
        pg_catalog.hashtext(v_phone), 0
    );

    SELECT COUNT(*)::integer
    INTO v_item_count
    FROM pg_catalog.jsonb_to_recordset(p_items)
    AS item(
        product_id bigint,
        size_id bigint,
        quantity integer,
        flavour text,
        design text,
        cake_message text
    );

    IF EXISTS (
        SELECT 1
        FROM pg_catalog.jsonb_to_recordset(p_items)
        AS item(
            product_id bigint,
            size_id bigint,
            quantity integer,
            flavour text,
            design text,
            cake_message text
        )
        WHERE item.product_id IS NULL
           OR item.size_id IS NULL
           OR item.quantity IS NULL
           OR item.quantity <= 0
    ) THEN
        RAISE EXCEPTION
            'Every product requires a valid size and quantity.';
    END IF;

    SELECT COUNT(*)::integer
    INTO v_valid_count
    FROM pg_catalog.jsonb_to_recordset(p_items)
    AS item(
        product_id bigint,
        size_id bigint,
        quantity integer,
        flavour text,
        design text,
        cake_message text
    )
    JOIN public.products p
        ON p.id = item.product_id
       AND p.available = true
    JOIN public.product_sizes ps
        ON ps.id = item.size_id
       AND ps.product_id = item.product_id;

    IF v_valid_count <> v_item_count THEN
        RAISE EXCEPTION
            'A product is unavailable or its selected size is invalid.';
    END IF;

    -- 4. Calculate subtotal using database prices
    SELECT COALESCE(
        SUM(ps.price_sen::bigint * item.quantity::bigint),
        0
    )
    INTO v_subtotal
    FROM pg_catalog.jsonb_to_recordset(p_items)
    AS item(
        product_id bigint,
        size_id bigint,
        quantity integer,
        flavour text,
        design text,
        cake_message text
    )
    JOIN public.product_sizes ps
        ON ps.id = item.size_id
       AND ps.product_id = item.product_id;

    IF v_subtotal > 2147483647 THEN
        RAISE EXCEPTION 'Order total is too large.';
    END IF;

    -- 5. Validate voucher
    IF p_voucher_id IS NOT NULL THEN

        SELECT *
        INTO v_voucher
        FROM public.vouchers
        WHERE id = p_voucher_id
        FOR UPDATE;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Voucher does not exist.';
        END IF;

        IF v_voucher.status <> 'Active' THEN
            RAISE EXCEPTION 'This voucher is not active.';
        END IF;

        -- Check Malaysia date range
        IF v_today < v_voucher.start_date
           OR v_today > v_voucher.end_date THEN
            RAISE EXCEPTION
                'This voucher is outside its valid date range.';
        END IF;

        -- Check exact expiry timestamp
        IF v_voucher.expires_at IS NOT NULL
           AND pg_catalog.now() > v_voucher.expires_at THEN
            RAISE EXCEPTION 'This voucher has expired.';
        END IF;

        -- 6. Check redemption type
        IF v_voucher.redemption_type = 'once_per_customer'
           AND EXISTS (
               SELECT 1
               FROM public.voucher_redemptions
               WHERE voucher_id = p_voucher_id
                 AND customer_phone = v_phone
                 AND released_at IS NULL
           ) THEN
            RAISE EXCEPTION
                'This customer has already redeemed this voucher.';
        END IF;

        IF v_voucher.redemption_type IS NULL OR v_voucher.redemption_type NOT IN (
            'once_per_customer',
            'unlimited',
            'once_per_order'
        ) THEN
            RAISE EXCEPTION 'Invalid voucher redemption type.';
        END IF;

        -- 7. Calculate eligible subtotal
        IF v_voucher.applies_to_all_products THEN

            v_eligible_subtotal := v_subtotal;

        ELSE

            SELECT COALESCE(
                SUM(ps.price_sen::bigint * item.quantity::bigint),
                0
            )
            INTO v_eligible_subtotal
            FROM pg_catalog.jsonb_to_recordset(p_items)
            AS item(
                product_id bigint,
                size_id bigint,
                quantity integer,
                flavour text,
                design text,
                cake_message text
            )
            JOIN public.product_sizes ps
                ON ps.id = item.size_id
               AND ps.product_id = item.product_id
            JOIN public.products pr
                ON pr.id = item.product_id
            WHERE EXISTS (
                SELECT 1
                FROM public.voucher_products vp
                WHERE vp.voucher_id = p_voucher_id
                  AND vp.product_id = item.product_id
            ) OR EXISTS (
                SELECT 1
                FROM public.voucher_categories vc
                WHERE vc.voucher_id = p_voucher_id
                  AND vc.category = pr.category
            );

        END IF;

        IF v_eligible_subtotal <= 0 THEN
            RAISE EXCEPTION
                'No products in this order are eligible for this voucher.';
        END IF;

        IF v_voucher.discount_kind = 'percent' THEN
            -- Percentage of the eligible items, half up to the sen.
            v_discount := LEAST(
                pg_catalog.round(
                    v_eligible_subtotal::numeric * v_voucher.discount_amount / 100
                )::bigint,
                v_eligible_subtotal
            );
        ELSE
            -- discount_amount is in RM; convert to sen
            v_discount := LEAST(
                pg_catalog.round(v_voucher.discount_amount * 100)::bigint,
                v_eligible_subtotal
            );
        END IF;

    END IF;

    -- 8. Net, SST, grand total and 30% deposit (SRS FR-05; half up to the sen)
    v_net := v_subtotal - v_discount;
    v_sst := (v_net * v_sst_rate + 50) / 100;
    v_grand := v_net + v_sst;
    v_deposit := ((v_grand * 30 + 50) / 100)::integer;

    -- 9. Create order
    INSERT INTO public.orders (
        order_number,
        customer_name,
        customer_phone,
        channel,
        allergies,
        pickup_at,
        status,
        deposit_sen,
        notes,
        created_by,
        subtotal_sen,
        discount_sen,
        total_sen,
        voucher_id,
        sst_rate,
        sst_sen,
        net_sen,
        grand_total_sen
    )
    VALUES (
        public.next_order_number(),
        NULLIF(v_name, ''),
        NULLIF(v_phone, ''),
        p_channel,
        COALESCE(p_allergies, ''),
        p_pickup_at,
        'pending_confirmation',
        v_deposit,
        COALESCE(p_notes, ''),
        v_staff_id,
        v_subtotal::integer,
        v_discount::integer,
        v_net::integer,
        p_voucher_id,
        v_sst_rate,
        v_sst::integer,
        v_net::integer,
        v_grand::integer
    )
    RETURNING id, order_number INTO v_order_id, v_number;

    INSERT INTO public.order_history (
        order_id, from_status, to_status, action, actor_id, note
    )
    VALUES (
        v_order_id, NULL, 'pending_confirmation', 'created', v_staff_id, ''
    );

    -- 10. Insert order items
    INSERT INTO public.order_items (
        order_id,
        product_id,
        size_id,
        quantity,
        unit_price_sen,
        flavour,
        design,
        cake_message
    )
    SELECT
        v_order_id,
        item.product_id,
        item.size_id,
        item.quantity,
        ps.price_sen,
        COALESCE(item.flavour, ''),
        COALESCE(item.design, ''),
        COALESCE(item.cake_message, '')
    FROM pg_catalog.jsonb_to_recordset(p_items)
    AS item(
        product_id bigint,
        size_id bigint,
        quantity integer,
        flavour text,
        design text,
        cake_message text
    )
    JOIN public.product_sizes ps
        ON ps.id = item.size_id
       AND ps.product_id = item.product_id;

    -- 11. Points (FR-09): hold the points the customer uses. One point = 10 sen.
    -- Minimum 100 points; the cap is 10% of the grand total (after vouchers, SST
    -- included), which is grand/100 points rounded down. Above the cap is capped.
    IF p_points IS NULL OR p_points < 0 THEN
        RAISE EXCEPTION 'Points cannot be negative.';
    END IF;

    IF p_points > 0 THEN
        IF v_phone = '' THEN
            RAISE EXCEPTION 'A phone number is needed to earn or use points.';
        END IF;
        IF p_points < 100 THEN
            RAISE EXCEPTION 'At least 100 points are needed to use points.';
        END IF;

        v_points_applied := LEAST(p_points, (v_grand / 100)::integer);

        IF v_points_applied < 100 THEN
            RAISE EXCEPTION 'At least 100 points are needed to use points.';
        END IF;

        PERFORM public.allocate_points(v_phone, v_order_id, v_points_applied);

        UPDATE public.orders
        SET points_applied = v_points_applied
        WHERE id = v_order_id;
    END IF;

    -- 12. Voucher redemption history (points are no longer part of a voucher)
    IF p_voucher_id IS NOT NULL THEN
        INSERT INTO public.voucher_redemptions (
            voucher_id, customer_phone, order_id, points_spent, created_by
        )
        VALUES (p_voucher_id, v_phone, v_order_id, 0, v_staff_id);
    END IF;

    -- 13. Return order details
    RETURN pg_catalog.jsonb_build_object(
        'success', true,
        'order_id', v_order_id,
        'order_number', v_number,
        'subtotal_sen', v_subtotal,
        'discount_sen', v_discount,
        'net_sen', v_net,
        'sst_rate', v_sst_rate,
        'sst_sen', v_sst,
        'total_sen', v_net,
        'grand_total_sen', v_grand,
        'deposit_sen', v_deposit,
        'balance_sen', v_grand - v_deposit,
        'voucher_id', p_voucher_id,
        'points_spent', v_points_applied
    );

END;
$$;

create or replace function public.set_order_status(
  p_order_id  bigint,
  p_to_status text,
  p_note      text default ''
)
returns text
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_staff_id    uuid := auth.uid();
  v_from        text;
  v_grand       integer;
  v_paid        integer;
  v_deposit_sen integer;
  v_has_deposit boolean;
  v_new         text;
  v_redemption  public.voucher_redemptions%ROWTYPE;
  v_voucher     public.vouchers%ROWTYPE;
  v_today       date;
  v_points_sen  integer := 0;
begin
  if v_staff_id is null or not public.is_staff() then
    raise exception 'Only active staff can change order status.';
  end if;

  select status, grand_total_sen into v_from, v_grand
  from public.orders where id = p_order_id for update;
  if not found then
    raise exception 'Order not found.';
  end if;

  select coalesce(points_applied, 0) * 10 into v_points_sen
  from public.orders where id = p_order_id;

  select coalesce(sum(amount_sen), 0) into v_paid
  from public.payments where order_id = p_order_id and status = 'confirmed';

  select coalesce(sum(amount_sen), 0),
         exists (
           select 1 from public.payments
           where order_id = p_order_id and payment_stage = 'deposit'
             and status in ('confirmed', 'pending_verification', 'forfeited')
         )
    into v_deposit_sen, v_has_deposit
  from public.payments
  where order_id = p_order_id and payment_stage = 'deposit';

  if p_to_status = 'cancelled' then
    if v_from = 'completed' then
      raise exception 'Reopen a completed order before cancelling it.';
    end if;
    if v_from = 'cancelled' then
      raise exception 'This order is already cancelled.';
    end if;
    if btrim(coalesce(p_note, '')) = '' then
      raise exception 'A reason is needed to cancel an order.';
    end if;
    if v_paid + v_points_sen >= v_grand and not public.is_owner() then
      raise exception 'Only the Owner can cancel a fully paid order.';
    end if;

    -- Deposit: confirmed money is forfeited; a deposit not yet verified is voided.
    update public.payments
    set status = case when status = 'confirmed' then 'forfeited' else 'voided' end
    where order_id = p_order_id and payment_stage = 'deposit'
      and status in ('confirmed', 'pending_verification');

    -- Voucher: release it so the customer can use it again.
    update public.voucher_redemptions
    set released_at = pg_catalog.now()
    where order_id = p_order_id and released_at is null;

    -- Points: release the holds back to the customer's point lots.
    perform public.release_order_points(p_order_id);

    update public.orders set status = 'cancelled' where id = p_order_id;
    v_new := 'cancelled';

  elsif v_from = 'cancelled' then
    -- Voucher: hold it again only if it is still valid for this order.
    select * into v_redemption
    from public.voucher_redemptions
    where order_id = p_order_id and released_at is not null;

    if found then
      v_today := (pg_catalog.now() AT TIME ZONE 'Asia/Kuching')::date;
      select * into v_voucher from public.vouchers where id = v_redemption.voucher_id;

      if v_voucher.status <> 'Active'
         or v_today < v_voucher.start_date
         or v_today > v_voucher.end_date
         or (v_voucher.expires_at is not null and pg_catalog.now() > v_voucher.expires_at) then
        raise exception 'This voucher is no longer valid, so the order cannot be reopened.';
      end if;

      if v_voucher.redemption_type = 'once_per_customer'
         and exists (
           select 1 from public.voucher_redemptions
           where voucher_id = v_redemption.voucher_id
             and customer_phone = v_redemption.customer_phone
             and released_at is null
             and order_id <> p_order_id
         ) then
        raise exception 'This customer has already used this voucher on another order.';
      end if;

      update public.voucher_redemptions set released_at = null
      where order_id = p_order_id;
    end if;

    -- Points: hold them again for the reopened order.
    perform public.reserve_order_points(p_order_id);

    -- Reopen: restore forfeited deposits and go back to the status the deposit allows.
    update public.payments set status = 'confirmed'
    where order_id = p_order_id and payment_stage = 'deposit' and status = 'forfeited';

    v_new := case when v_has_deposit then 'confirmed' else 'pending_confirmation' end;
    update public.orders set status = v_new where id = p_order_id;

  else
    if not (
      (v_from, p_to_status) in (
        ('pending_confirmation', 'confirmed'),
        ('confirmed', 'preparing'),
        ('preparing', 'ready'),
        ('ready', 'completed'),
        ('completed', 'ready')
      )
    ) then
      raise exception 'Cannot move an order from % to %.', v_from, p_to_status;
    end if;
    if p_to_status = 'confirmed' and not v_has_deposit then
      raise exception 'Record the deposit before confirming the order.';
    end if;
    if p_to_status = 'completed' and v_paid + v_points_sen < v_grand then
      raise exception 'The balance must be paid before the order can be completed.';
    end if;

    if p_to_status = 'completed' then
      -- Points: hold them if not held (reopened orders), use the holds, earn on this order.
      perform public.reserve_order_points(p_order_id);
      update public.points_holds set status = 'used'
      where order_id = p_order_id and status = 'held';
      perform public.earn_order_points(p_order_id);
    end if;

    if v_from = 'completed' and p_to_status = 'ready' then
      perform public.reverse_order_points(p_order_id);
    end if;

    update public.orders set status = p_to_status where id = p_order_id;
    v_new := p_to_status;
  end if;

  insert into public.order_history (order_id, from_status, to_status, action, actor_id, note)
  values (p_order_id, v_from, v_new, 'status change', v_staff_id, coalesce(p_note, ''));

  return v_new;
end;
$$;

create or replace function public.record_payment(
  p_order_id       bigint,
  p_mode           text,
  p_payment_method text
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_staff_id     uuid := auth.uid();
  v_grand        integer;
  v_order_status text;
  v_paid         integer;
  v_balance      integer;
  v_has_deposit  boolean;
  v_stage        text;
  v_amount       integer;
  v_status       text;
  v_payment_id   bigint;
  v_points_sen   integer := 0;
begin
  if v_staff_id is null or not public.is_staff() then
    raise exception 'Only active staff can record payments.';
  end if;
  if p_payment_method not in ('cash', 'duitnow_qr', 'bank_transfer', 'other') then
    raise exception 'Invalid payment method.';
  end if;
  if p_mode not in ('deposit', 'full') then
    raise exception 'Invalid payment mode.';
  end if;

  select grand_total_sen, status into v_grand, v_order_status
  from public.orders where id = p_order_id for update;
  if not found then
    raise exception 'Order not found.';
  end if;
  if v_order_status in ('cancelled', 'completed') then
    raise exception 'This order cannot take payments.';
  end if;

  select coalesce(sum(amount_sen), 0) into v_paid
  from public.payments
  where order_id = p_order_id and status in ('confirmed', 'pending_verification');
  select coalesce(points_applied, 0) * 10 into v_points_sen
  from public.orders where id = p_order_id;
  v_balance := v_grand - v_paid - v_points_sen;
  if v_balance <= 0 then
    raise exception 'This order is already fully paid.';
  end if;

  select exists (
    select 1 from public.payments
    where order_id = p_order_id and payment_stage = 'deposit'
      and status in ('confirmed', 'pending_verification')
  ) into v_has_deposit;
  if v_has_deposit and p_mode = 'deposit' then
    raise exception 'The deposit is already recorded.';
  end if;

  if p_mode = 'deposit' then
    v_stage := 'deposit';
    v_amount := ((v_grand * 30 + 50) / 100)::integer;
  elsif v_has_deposit then
    v_stage := 'balance';
    v_amount := v_balance;
  else
    v_stage := 'deposit';
    v_amount := v_balance;
  end if;

  if v_amount > v_balance then
    raise exception 'The amount is above the balance.';
  end if;

  v_status := case when p_payment_method = 'cash' then 'confirmed' else 'pending_verification' end;

  insert into public.payments (
    order_id, payment_stage, amount_sen, payment_method,
    recorded_by, status, verified_by, verified_at
  )
  values (
    p_order_id, v_stage, v_amount, p_payment_method,
    v_staff_id, v_status,
    case when v_status = 'confirmed' then v_staff_id end,
    case when v_status = 'confirmed' then pg_catalog.now() end
  )
  returning id into v_payment_id;

  update public.orders
  set payment_method = p_payment_method,
      status = case when status = 'pending_confirmation' then 'confirmed' else status end
  where id = p_order_id;

  insert into public.order_history (order_id, from_status, to_status, action, actor_id, note)
  values (
    p_order_id, null, null, 'payment recorded', v_staff_id,
    v_stage || ' ' || p_payment_method || ' ' || v_status
  );

  return jsonb_build_object(
    'payment_id', v_payment_id,
    'stage', v_stage,
    'amount_sen', v_amount,
    'status', v_status,
    'balance_due_sen', v_balance - v_amount
  );
end;
$$;

revoke all on function public.create_order_with_voucher(text, text, text, timestamptz, text, text, jsonb, bigint, integer) from public, anon;
grant execute on function public.create_order_with_voucher(text, text, text, timestamptz, text, text, jsonb, bigint, integer) to authenticated;

-- Test points from before this change are cleared (owner confirmed test data).
delete from public.points_ledger;
