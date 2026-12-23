-- FR-01, FR-05 and BR-02 (SRS 3.2; decisions register sections 4, 5 and 6).
--
-- Live data at drafting (22 Dec 2026): 2 voucher rows, 1 order with status
-- 'new', 0 payments. So the only data change is the status mapping below.
--
-- Changes:
--   * MCH-YYYY-MM-XXXX order numbers, counter restarts each month (3C.6)
--   * SST stored per order at 6% (owner-set rate, default 6), applied after
--     the voucher and before the deposit; deposit is 30% of the grand total
--   * six order statuses (SRS 4 and 5)
--   * payment methods: cash, duitnow_qr, bank_transfer, other (card removed)
--   * payments carry a status, a verifier and a verification time
--   * customer name and phone optional at order level; the function enforces
--     the SRS rule (walk-in: no name or phone; same-day: name; future pickup:
--     name and phone)
--   * order_history table, append-only
--
-- Not in this migration (later PRs): loyalty point reservation (FR-09; the
-- points deduction in create_order_with_voucher is kept as it is), the
-- staff confirm and status-change functions (FR-04), and dropping old columns.

-- ---------------------------------------------------------------------------
-- 1. Order numbers
-- ---------------------------------------------------------------------------

create table if not exists public.order_number_counters (
  period      text primary key,              -- 'YYYY-MM', Kuching time
  last_value  integer not null default 0 check (last_value >= 0)
);

alter table public.order_number_counters enable row level security;
revoke all on table public.order_number_counters from anon, authenticated;

create or replace function public.next_order_number(p_at timestamptz default now())
returns text
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_period text := to_char(p_at at time zone 'Asia/Kuching', 'YYYY-MM');
  v_next integer;
begin
  insert into public.order_number_counters (period, last_value)
  values (v_period, 1)
  on conflict (period) do update
    set last_value = public.order_number_counters.last_value + 1
  returning last_value into v_next;

  return 'MCH-' || v_period || '-' || lpad(v_next::text, 4, '0');
end;
$$;

revoke all on function public.next_order_number(timestamptz) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 2. Orders: new columns, backfill, status and payment method
-- ---------------------------------------------------------------------------

alter table public.orders add column if not exists order_number text;
alter table public.orders add column if not exists sst_rate integer not null default 6
  check (sst_rate between 0 and 100);
alter table public.orders add column if not exists net_sen integer;
alter table public.orders add column if not exists sst_sen integer;
alter table public.orders add column if not exists grand_total_sen integer;

-- Existing rows were priced without SST, so they get a 0% rate and no SST.
update public.orders
set order_number = public.next_order_number(created_at)
where order_number is null;

update public.orders
set net_sen = total_sen,
    sst_rate = 0,
    sst_sen = 0,
    grand_total_sen = total_sen
where net_sen is null
  and total_sen is not null;

alter table public.orders alter column order_number set not null;

alter table public.orders drop constraint if exists orders_order_number_key;
alter table public.orders add constraint orders_order_number_key unique (order_number);

-- Statuses: new -> pending_confirmation, in_progress -> preparing, collected -> completed.
alter table public.orders drop constraint if exists orders_status_check;

update public.orders
set status = case status
  when 'new' then 'pending_confirmation'
  when 'in_progress' then 'preparing'
  when 'collected' then 'completed'
  else status
end;

alter table public.orders add constraint orders_status_check
  check (status in ('pending_confirmation', 'confirmed', 'preparing', 'ready', 'completed', 'cancelled'));

alter table public.orders alter column status set default 'pending_confirmation';

-- Payment methods on orders: qr -> duitnow_qr, card -> other (no rows expected).
alter table public.orders drop constraint if exists orders_payment_method_check;

update public.orders set payment_method = 'duitnow_qr' where payment_method = 'qr';
update public.orders set payment_method = 'other' where payment_method = 'card';

alter table public.orders add constraint orders_payment_method_check
  check (payment_method in ('cash', 'duitnow_qr', 'bank_transfer', 'other'));

-- Customer details are optional at table level; the function enforces the SRS rule.
alter table public.orders alter column customer_name drop not null;
alter table public.orders alter column customer_phone drop not null;

-- ---------------------------------------------------------------------------
-- 3. Payments: methods, status, verifier
-- ---------------------------------------------------------------------------

alter table public.payments drop constraint if exists payments_payment_method_check;

update public.payments set payment_method = 'duitnow_qr' where payment_method = 'qr';
update public.payments set payment_method = 'other' where payment_method = 'card';

alter table public.payments add constraint payments_payment_method_check
  check (payment_method in ('cash', 'duitnow_qr', 'bank_transfer', 'other'));

alter table public.payments add column if not exists status text not null default 'confirmed'
  check (status in ('pending_verification', 'confirmed', 'voided', 'forfeited'));
alter table public.payments add column if not exists verified_by uuid references public.profiles (id);
alter table public.payments add column if not exists verified_at timestamptz;

-- ---------------------------------------------------------------------------
-- 4. Order history: append-only (SRS 4: nobody can delete these records)
-- ---------------------------------------------------------------------------

create table if not exists public.order_history (
  id          bigint generated always as identity primary key,
  order_id    bigint not null references public.orders (id) on delete restrict,
  from_status text,
  to_status   text,
  action      text not null,
  actor_id    uuid references public.profiles (id),
  occurred_at timestamptz not null default now(),
  note        text not null default ''
);

alter table public.order_history enable row level security;
revoke all on table public.order_history from anon, authenticated;
grant select on table public.order_history to authenticated;

create policy "staff read order history" on public.order_history
  for select to authenticated using (public.is_staff());

-- No insert, update or delete policies: rows are written only by the
-- security definer functions below.

-- ---------------------------------------------------------------------------
-- 5. create_order_with_voucher: SST, order numbers, statuses, history
-- ---------------------------------------------------------------------------

create or replace function public.create_order_with_voucher(
  p_customer_name  text,
  p_customer_phone text,
  p_channel        text,
  p_pickup_at      timestamptz,
  p_allergies      text,
  p_notes          text,
  p_items          jsonb,
  p_voucher_id     bigint default null::bigint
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
            JOIN public.voucher_products vp
                ON vp.voucher_id = p_voucher_id
               AND vp.product_id = item.product_id;

        END IF;

        IF v_eligible_subtotal <= 0 THEN
            RAISE EXCEPTION
                'No products in this order are eligible for this voucher.';
        END IF;

        -- discount_amount is in RM; convert to sen
        v_discount := LEAST(
            pg_catalog.round(v_voucher.discount_amount * 100)::bigint,
            v_eligible_subtotal
        );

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

    -- 11. Deduct loyalty points (unchanged from the live function; FR-09 will change this)
    IF p_voucher_id IS NOT NULL THEN

        v_remaining := v_voucher.points_cost;

        -- Lock customer's existing valid point entries
        PERFORM 1
        FROM public.points_ledger
        WHERE customer_phone = v_phone
          AND (expires_at IS NULL OR expires_at > pg_catalog.now())
        FOR UPDATE;

        SELECT COALESCE(SUM(points), 0)::bigint
        INTO v_available
        FROM public.points_ledger
        WHERE customer_phone = v_phone
          AND (expires_at IS NULL OR expires_at > pg_catalog.now());

        IF v_available < v_remaining THEN
            RAISE EXCEPTION
                'Insufficient points. Required: %, available: %.',
                v_remaining, v_available;
        END IF;

        -- Deduct earliest-expiring points first
        FOR v_bucket IN
            SELECT
                expires_at,
                SUM(points)::bigint AS balance
            FROM public.points_ledger
            WHERE customer_phone = v_phone
              AND (expires_at IS NULL OR expires_at > pg_catalog.now())
            GROUP BY expires_at
            HAVING SUM(points) > 0
            ORDER BY expires_at ASC NULLS LAST
        LOOP

            EXIT WHEN v_remaining <= 0;

            v_take := LEAST(v_remaining, v_bucket.balance);

            INSERT INTO public.points_ledger (
                customer_phone,
                order_id,
                points,
                expires_at,
                reason,
                created_by
            )
            VALUES (
                v_phone,
                v_order_id,
                -v_take::integer,
                v_bucket.expires_at,
                'Voucher redemption: ' || v_voucher.code,
                v_staff_id
            );

            v_remaining := v_remaining - v_take;

        END LOOP;

        IF v_remaining > 0 THEN
            RAISE EXCEPTION
                'Point deduction incomplete. Remaining points: %.',
                v_remaining;
        END IF;

        -- 12. Save voucher redemption history
        INSERT INTO public.voucher_redemptions (
            voucher_id,
            customer_phone,
            order_id,
            points_spent,
            created_by
        )
        VALUES (
            p_voucher_id,
            v_phone,
            v_order_id,
            v_voucher.points_cost,
            v_staff_id
        );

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
        'points_spent',
            CASE
                WHEN p_voucher_id IS NOT NULL
                THEN v_voucher.points_cost
                ELSE 0
            END
    );

END;
$$;

-- ---------------------------------------------------------------------------
-- 6. Deposit wrapper: new methods, payment status, history
-- ---------------------------------------------------------------------------

create or replace function public.create_order_with_voucher_and_record_deposit(
  p_customer_name  text,
  p_customer_phone text,
  p_channel        text,
  p_pickup_at      timestamptz,
  p_allergies      text,
  p_notes          text,
  p_items          jsonb,
  p_voucher_id     bigint,
  p_payment_method text
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $$
DECLARE
    v_staff_id uuid;
    v_result jsonb;
    v_order_id bigint;
    v_deposit integer;
    v_status text;
BEGIN
    -- 1. Check staff access
    v_staff_id := auth.uid();
    IF v_staff_id IS NULL OR NOT public.is_staff() THEN
        RAISE EXCEPTION 'Only active staff can create orders.';
    END IF;

    -- 2. Validate payment method (SRS 5)
    IF p_payment_method IS NULL OR p_payment_method NOT IN ('cash', 'duitnow_qr', 'bank_transfer', 'other') THEN
        RAISE EXCEPTION 'Invalid payment method.';
    END IF;

    -- 3. Create order
    v_result := public.create_order_with_voucher(
        p_customer_name,
        p_customer_phone,
        p_channel,
        p_pickup_at,
        p_allergies,
        p_notes,
        p_items,
        p_voucher_id
    );

    v_order_id := (v_result ->> 'order_id')::bigint;
    v_deposit := (v_result ->> 'deposit_sen')::integer;

    -- 4. Record the deposit. Cash is confirmed when recorded; the others wait
    --    for staff to check the bank or merchant app (SRS 5, owner 21 Dec).
    IF v_deposit > 0 THEN
        v_status := CASE WHEN p_payment_method = 'cash'
                         THEN 'confirmed' ELSE 'pending_verification' END;

        INSERT INTO public.payments (
            order_id,
            payment_stage,
            amount_sen,
            payment_method,
            recorded_by,
            status,
            verified_by,
            verified_at
        )
        VALUES (
            v_order_id,
            'deposit',
            v_deposit,
            p_payment_method,
            v_staff_id,
            v_status,
            CASE WHEN v_status = 'confirmed' THEN v_staff_id END,
            CASE WHEN v_status = 'confirmed' THEN pg_catalog.now() END
        );

        UPDATE public.orders
        SET payment_method = p_payment_method
        WHERE id = v_order_id;

        INSERT INTO public.order_history (
            order_id, from_status, to_status, action, actor_id, note
        )
        VALUES (
            v_order_id, NULL, NULL, 'deposit recorded', v_staff_id,
            p_payment_method || ' ' || v_status
        );
    END IF;

    -- 5. Return order and payment information
    RETURN v_result ||
        pg_catalog.jsonb_build_object(
            'payment_method', p_payment_method,
            'deposit_paid', v_deposit > 0,
            'deposit_paid_sen', v_deposit,
            'balance_due_sen',
                (v_result ->> 'balance_sen')::integer
        );
END;
$$;
