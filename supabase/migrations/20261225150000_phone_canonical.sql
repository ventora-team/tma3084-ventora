-- Phone numbers are stored in one form: 0 followed by the mobile digits (e.g. 0192684698).
-- Typing +60192684698 or 60192684698 is accepted and converted to the same form.
-- Orders, points lots and lookups all use this form, so a customer is always found.

create or replace function public.canonical_phone(p text)
returns text
language plpgsql
immutable
set search_path to ''
as $$
declare
  v_digits text;
begin
  if p is null then
    return null;
  end if;
  v_digits := pg_catalog.regexp_replace(p, '[^0-9]', '', 'g');
  if v_digits = '' then
    return null;
  end if;
  if v_digits like '60%' then
    return '0' || pg_catalog.substr(v_digits, 3);
  end if;
  if v_digits like '0%' then
    return v_digits;
  end if;
  return '0' || v_digits;
end;
$$;

-- Keep orders in the canonical form from now on.
create or replace function public.orders_canonical_phone()
returns trigger
language plpgsql
set search_path to ''
as $$
begin
  new.customer_phone := public.canonical_phone(new.customer_phone);
  return new;
end;
$$;

drop trigger if exists orders_canonical_phone on public.orders;
create trigger orders_canonical_phone
  before insert or update of customer_phone on public.orders
  for each row execute function public.orders_canonical_phone();

-- Existing rows.
update public.orders
set customer_phone = public.canonical_phone(customer_phone)
where customer_phone is not null
  and customer_phone is distinct from public.canonical_phone(customer_phone);

-- Points lots are matched by the canonical phone too.
update public.points_lots
set customer_phone = public.canonical_phone(customer_phone)
where customer_phone is distinct from public.canonical_phone(customer_phone);

-- Allocation uses the canonical phone whatever form it is given in.
create or replace function public.allocate_points(p_phone text, p_order_id bigint, p_points integer)
returns void
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_phone text := public.canonical_phone(p_phone);
  v_remaining integer := p_points;
  v_lot record;
  v_take integer;
begin
  if p_points <= 0 then
    return;
  end if;

  for v_lot in
    select id, points_left
    from public.points_lots
    where customer_phone = v_phone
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

-- Lookup accepts 0… or +60… and matches the canonical form.
create or replace function public.points_lookup(p_phone text)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_phone text := public.canonical_phone(p_phone);
  v_name text;
  v_balance integer;
begin
  if auth.uid() is null or not public.is_staff() then
    raise exception 'Only active staff can look up points.';
  end if;
  if v_phone is null or v_phone !~ '^0[0-9]{8,10}$' then
    raise exception 'Enter a valid Malaysian mobile number, such as 0192684698.';
  end if;
  if not exists (select 1 from public.orders where customer_phone = v_phone) then
    return jsonb_build_object('found', false);
  end if;

  select customer_name into v_name
  from public.orders
  where customer_phone = v_phone and coalesce(customer_name, '') <> ''
  order by id desc
  limit 1;

  select coalesce(sum(points_left), 0)::integer into v_balance
  from public.points_lots
  where customer_phone = v_phone and not voided and expires_at > pg_catalog.now();

  return jsonb_build_object(
    'found', true,
    'name', coalesce(v_name, ''),
    'balance', v_balance,
    'can_redeem', v_balance >= 100
  );
end;
$$;
