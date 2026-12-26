-- FR-16 customer records (SRS 3.2 FR-16; SDS 4.2; register section 15, 21 Dec 20:59 answer).
-- Retention: a customer with no points has name and phone removed 1 year after their last
-- order. A customer with points has them removed 1 year after their points expire.
-- Identifiers on retained orders are removed. Customers with open orders are never removed.
-- Owner and Admin handle personal data requests; each request is written to the activity log.
-- Not in this migration: app screens, and saving new customers when an order is created.

-- Event type for personal data requests (review of PR #91, blocker). Same list as
-- 20261223130000 plus 'personal_data'. Replaces that constraint so this migration works
-- whether or not 20261223130000 has run.
alter table public.activity_log drop constraint if exists activity_log_event_type_check;
alter table public.activity_log add constraint activity_log_event_type_check
  check (event_type in (
    'login', 'status', 'deposit', 'payment', 'availability',
    'points', 'menu', 'inventory', 'account', 'role_change',
    'ai_approval', 'complaint_release', 'personal_data'
  ));

create table if not exists public.customers (
  phone      text primary key,
  name       text,
  created_at timestamptz not null default pg_catalog.now()
);

alter table public.customers enable row level security;
revoke all on table public.customers from anon, authenticated;
grant select on table public.customers to authenticated;
drop policy if exists "staff read customers" on public.customers;
create policy "staff read customers" on public.customers
  for select to authenticated using (public.is_staff());

-- Backfill from existing orders: one row per phone, name from the latest order.
insert into public.customers (phone, name)
select distinct on (o.customer_phone) o.customer_phone, o.customer_name
from public.orders o
where coalesce(o.customer_phone, '') <> ''
order by o.customer_phone, o.created_at desc
on conflict (phone) do nothing;

-- The date retention is counted from: the later of the last order and the last points expiry.
create or replace function public.customer_last_activity(p_phone text)
returns timestamptz
language sql
stable
security definer
set search_path = ''
as $$
  select greatest(
    (select max(o.created_at) from public.orders o where o.customer_phone = p_phone),
    (select max(l.expires_at) from public.points_lots l where l.customer_phone = p_phone)
  );
$$;

create or replace function public.customer_has_open_orders(p_phone text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.orders o
    where o.customer_phone = p_phone
      and o.status not in ('completed', 'cancelled')
  );
$$;

-- Removes name and phone from the customer's orders, points lots and consents, and deletes
-- the customer row. Order amounts, dates and payments are kept.
create or replace function public.anonymise_customer(p_phone text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.orders
     set customer_name = null, customer_phone = null
   where customer_phone = p_phone;

  -- The enquiries guard trigger refuses name and phone changes from a non-owner. The
  -- retention job runs with no user, so the guard is switched off for these two updates only.
  alter table public.enquiries disable trigger enquiries_guard_update;
  update public.enquiries
     set customer_name = null, customer_phone = null
   where customer_phone = p_phone;
  alter table public.enquiries enable trigger enquiries_guard_update;

  update public.communication_log
     set customer_phone = null
   where customer_phone = p_phone;

  update public.points_lots
     set customer_phone = 'anonymised'
   where customer_phone = p_phone;

  delete from public.loyalty_consents where customer_phone = p_phone;
  delete from public.customers where phone = p_phone;
end;
$$;

-- Daily retention job. Returns how many customers were anonymised.
create or replace function public.apply_customer_retention()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_phone text;
  v_count integer := 0;
begin
  for v_phone in
    select c.phone
    from public.customers c
    where public.customer_last_activity(c.phone) < pg_catalog.now() - interval '1 year'
      and not public.customer_has_open_orders(c.phone)
  loop
    perform public.anonymise_customer(v_phone);
    v_count := v_count + 1;
  end loop;
  return v_count;
end;
$$;

-- Personal data request (Owner or Admin). 'view' shows what is held; 'delete' removes it.
-- A customer with open orders or points left cannot be deleted by request.
create or replace function public.customer_data_request(p_phone text, p_action text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_name text;
  v_orders integer;
  v_points integer;
begin
  if not public.is_owner() then
    raise exception 'Only the Owner or Admin can handle personal data requests.';
  end if;
  p_phone := public.canonical_phone(p_phone);
  if coalesce(p_phone, '') = '' then
    raise exception 'A phone number is needed.';
  end if;

  select name into v_name from public.customers where phone = p_phone;
  select count(*)::integer into v_orders from public.orders where customer_phone = p_phone;
  select coalesce(sum(points_left), 0)::integer into v_points
  from public.points_lots
  where customer_phone = p_phone and not voided and expires_at > pg_catalog.now();

  if p_action = 'view' then
    perform public.log_event('personal_data', 'Viewed personal data, customer ending ' || pg_catalog.right(p_phone, 4));
    return pg_catalog.jsonb_build_object(
      'phone', p_phone,
      'name', v_name,
      'orders', v_orders,
      'points_balance', v_points
    );
  elsif p_action = 'delete' then
    if public.customer_has_open_orders(p_phone) then
      raise exception 'This customer has open orders. Finish or cancel them first.';
    end if;
    if v_points > 0 then
      raise exception 'This customer still has points. Decide how to handle them first.';
    end if;
    perform public.anonymise_customer(p_phone);
    perform public.log_event('personal_data', 'Removed personal data, customer ending ' || pg_catalog.right(p_phone, 4));
    return pg_catalog.jsonb_build_object('removed', true, 'orders_anonymised', v_orders);
  else
    raise exception 'Unknown request.';
  end if;
end;
$$;

revoke all on function public.customer_last_activity(text) from public, anon, authenticated;
revoke all on function public.customer_has_open_orders(text) from public, anon, authenticated;
revoke all on function public.anonymise_customer(text) from public, anon, authenticated;
revoke all on function public.apply_customer_retention() from public, anon, authenticated;
revoke all on function public.customer_data_request(text, text) from public, anon;
grant execute on function public.customer_data_request(text, text) to authenticated;

-- Runs daily at 03:10 Kuching time (19:10 UTC). Re-running this migration replaces the job.
select cron.schedule(
  'customer-retention',
  '10 19 * * *',
  $$select public.apply_customer_retention();$$
);
