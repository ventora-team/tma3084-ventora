-- FR-10 (SRS v1.0 section 3.2.4): vouchers are fixed RM or percentage, and apply to
-- all products, selected products, or selected categories. The points cost and the
-- terms are removed from the voucher (points are used on an order under FR-09).
-- create_order_with_voucher is copied from 20261225100000 with three changes:
-- category scope, and percentage discounts.

alter table public.vouchers
  add column if not exists discount_kind text not null default 'fixed';

alter table public.vouchers drop constraint if exists vouchers_discount_kind_check;
alter table public.vouchers add constraint vouchers_discount_kind_check
  check (discount_kind in ('fixed', 'percent'));

alter table public.vouchers drop constraint if exists vouchers_percent_range_check;
alter table public.vouchers add constraint vouchers_percent_range_check
  check (discount_kind = 'fixed' or discount_amount <= 100);

alter table public.vouchers alter column points_cost set default 0;

create table if not exists public.voucher_categories (
  voucher_id bigint not null references public.vouchers (id) on delete cascade,
  category   text   not null,
  primary key (voucher_id, category)
);

alter table public.voucher_categories enable row level security;

revoke all on table public.voucher_categories from anon;
grant select on table public.voucher_categories to authenticated;

create policy "staff read voucher categories"
  on public.voucher_categories for select
  to authenticated
  using (public.is_staff());

drop function if exists public.save_voucher(
  bigint, text, numeric, integer, date, date, timestamp with time zone,
  text, text, boolean, bigint[]
);

create or replace function public.save_voucher (
  p_voucher_id              bigint,
  p_code                    text,
  p_discount_amount         numeric,
  p_discount_kind           text,
  p_start_date              date,
  p_end_date                date,
  p_expires_at              timestamp with time zone,
  p_status                  text,
  p_applies_to_all_products boolean,
  p_product_ids             bigint[],
  p_category_names          text[]
)
  returns bigint
  language plpgsql
  set search_path to ''
as $function$
declare
    v_voucher_id bigint;
begin
    if not public.is_voucher_owner() then
        raise exception 'Only active owners can save vouchers.';
    end if;

    if p_discount_kind not in ('fixed', 'percent') then
        raise exception 'Choose RM or percent for the discount.';
    end if;
    if p_discount_kind = 'percent' and (p_discount_amount <= 0 or p_discount_amount > 100) then
        raise exception 'A percentage discount must be between 1 and 100.';
    end if;

    if p_voucher_id is null then
        insert into public.vouchers (
            code, discount_amount, discount_kind, points_cost, start_date,
            end_date, expires_at, status, applies_to_all_products
        )
        values (
            p_code, p_discount_amount, p_discount_kind, 0, p_start_date,
            p_end_date, p_expires_at, p_status, p_applies_to_all_products
        )
        returning id into v_voucher_id;
    else
        update public.vouchers
        set
            code = p_code,
            discount_amount = p_discount_amount,
            discount_kind = p_discount_kind,
            start_date = p_start_date,
            end_date = p_end_date,
            expires_at = p_expires_at,
            status = p_status,
            applies_to_all_products = p_applies_to_all_products
        where id = p_voucher_id
        returning id into v_voucher_id;

        if v_voucher_id is null then
            raise exception 'Voucher not found.';
        end if;
    end if;

    -- Replace the product and category links.
    delete from public.voucher_products where voucher_id = v_voucher_id;
    delete from public.voucher_categories where voucher_id = v_voucher_id;

    if not p_applies_to_all_products then
        if coalesce(cardinality(p_product_ids), 0) > 0 then
            insert into public.voucher_products (voucher_id, product_id)
            select distinct v_voucher_id, product_id
            from unnest(p_product_ids) as product_id;
        end if;

        if coalesce(cardinality(p_category_names), 0) > 0 then
            insert into public.voucher_categories (voucher_id, category)
            select distinct v_voucher_id, category
            from unnest(p_category_names) as category;
        end if;
    end if;

    return v_voucher_id;
end;
$function$;

revoke all on function public.save_voucher(
  bigint, text, numeric, text, date, date, timestamp with time zone,
  text, boolean, bigint[], text[]
) from public, anon;

grant execute on function public.save_voucher(
  bigint, text, numeric, text, date, date, timestamp with time zone,
  text, boolean, bigint[], text[]
) to authenticated, service_role;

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
