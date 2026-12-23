-- Enquiries and communication history (FR-17, UI-14, UC-13).
-- Reference format: ENQ-YYYY-MM-XXXX (atomic monthly counter, Kuching time).
-- Statuses: open, resolved.
-- Owner/Admin assign enquiries and reopen resolved ones; Staff cannot reopen.
-- Deactivating a staff member moves their open enquiries to unassigned.
-- Staff see their own communication history; Owner/Admin see all.
-- Only Owner soft-deletes history entries (30-day Trash via deleted_at).
-- Retention policy: history archived after 12 months; WhatsApp status kept 3 months.
-- Follow-up: schedule purge_expired_communication_trash() (e.g. pg_cron) and
-- implement the 12-month archive job in a later migration.

-- ---------------------------------------------------------------------------
-- 1. Enquiry reference counter
-- ---------------------------------------------------------------------------

create table if not exists public.enquiry_number_counters (
  period      text primary key,
  last_value  integer not null default 0 check (last_value >= 0)
);

alter table public.enquiry_number_counters enable row level security;
revoke all on table public.enquiry_number_counters from anon, authenticated;

create or replace function public.next_enquiry_reference(p_at timestamptz default now())
returns text
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_period text := to_char(p_at at time zone 'Asia/Kuching', 'YYYY-MM');
  v_next integer;
begin
  insert into public.enquiry_number_counters (period, last_value)
  values (v_period, 1)
  on conflict (period) do update
    set last_value = public.enquiry_number_counters.last_value + 1
  returning last_value into v_next;

  return 'ENQ-' || v_period || '-' || lpad(v_next::text, 4, '0');
end;
$$;

-- Grant EXECUTE to authenticated because enquiries.reference calls this as a column default.
revoke all on function public.next_enquiry_reference(timestamptz) from public, anon;
grant execute on function public.next_enquiry_reference(timestamptz) to authenticated;

-- Helper: true only for an active owner (stricter than is_owner(), which also includes admin).
create or replace function public.is_strict_owner()
returns boolean
language sql
stable
security definer
set search_path to ''
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid()
      and active = true
      and role = 'owner'
  );
$$;

revoke all on function public.is_strict_owner() from public, anon;
grant execute on function public.is_strict_owner() to authenticated;

-- ---------------------------------------------------------------------------
-- 2. Enquiries table
-- ---------------------------------------------------------------------------

create table public.enquiries (
  id             bigint generated always as identity primary key,
  reference      text not null unique default public.next_enquiry_reference(),
  customer_name  text check (customer_name is null or length(trim(customer_name)) between 1 and 120),
  customer_phone text check (customer_phone is null or length(trim(customer_phone)) between 1 and 30),
  order_id       bigint references public.orders (id) on delete set null,
  message        text not null check (length(trim(message)) between 1 and 2000),
  status         text not null default 'open' check (status in ('open', 'resolved')),
  assigned_to    uuid references public.profiles (id) on delete set null,
  created_by     uuid not null default auth.uid() references public.profiles (id),
  reopened_by    uuid references public.profiles (id) on delete set null,
  resolved_at    timestamptz,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now()
);

create index enquiries_status_idx on public.enquiries (status);
create index enquiries_assigned_idx on public.enquiries (assigned_to);
create index enquiries_order_idx on public.enquiries (order_id);

alter table public.enquiries enable row level security;

create policy "staff read enquiries" on public.enquiries
  for select to authenticated
  using (public.is_staff());

create policy "staff insert enquiries" on public.enquiries
  for insert to authenticated
  with check (public.is_staff() and created_by = auth.uid());

create policy "owner updates enquiries" on public.enquiries
  for update to authenticated
  using (public.is_owner())
  with check (public.is_owner());

create policy "staff resolve open enquiries" on public.enquiries
  for update to authenticated
  using (
    public.is_staff()
    and status = 'open'
    and (assigned_to = auth.uid() or created_by = auth.uid())
  )
  with check (
    public.is_staff()
    and status = 'resolved'
  );

-- Guard: only owner/admin can reopen a resolved enquiry or edit non-status fields;
-- auto-stamp resolved/reopened timestamps.
create or replace function public.guard_enquiry_update()
returns trigger
language plpgsql
security definer
set search_path to ''
as $$
begin
  if not public.is_owner() then
    if new.reference is distinct from old.reference
       or new.customer_name is distinct from old.customer_name
       or new.customer_phone is distinct from old.customer_phone
       or new.order_id is distinct from old.order_id
       or new.message is distinct from old.message
       or new.created_by is distinct from old.created_by
       or new.created_at is distinct from old.created_at then
      raise exception 'Staff can only mark their open enquiries as resolved.';
    end if;

    -- Allow the automatic deactivation trigger to clear assigned_to when called
    -- without an authenticated user (e.g. service/SQL context). When an owner or
    -- admin deactivates a user via the app, is_owner() is already true above.
    if new.assigned_to is distinct from old.assigned_to and auth.uid() is not null then
      raise exception 'Only Owner or Admin can assign enquiries.';
    end if;
  end if;

  if old.status = 'resolved' and new.status = 'open' then
    if not public.is_owner() then
      raise exception 'Only Owner or Admin can reopen a resolved enquiry.';
    end if;
    new.reopened_by := auth.uid();
    new.resolved_at := null;
  elsif old.status = 'open' and new.status = 'resolved' then
    new.resolved_at := coalesce(new.resolved_at, now());
  end if;

  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists enquiries_guard_update on public.enquiries;
create trigger enquiries_guard_update
  before update on public.enquiries
  for each row execute function public.guard_enquiry_update();

-- Reassign open enquiries to unassigned when a staff member is deactivated.
create or replace function public.reassign_open_enquiries_on_deactivate()
returns trigger
language plpgsql
security definer
set search_path to ''
as $$
begin
  if old.active = true and new.active = false then
    update public.enquiries
    set assigned_to = null,
        updated_at = now()
    where assigned_to = new.id
      and status = 'open';
  end if;
  return new;
end;
$$;

drop trigger if exists profiles_reassign_enquiries on public.profiles;
create trigger profiles_reassign_enquiries
  after update of active on public.profiles
  for each row execute function public.reassign_open_enquiries_on_deactivate();

-- ---------------------------------------------------------------------------
-- 3. Communication history (30-day Trash soft-delete, Owner-only delete)
-- ---------------------------------------------------------------------------

create table public.communication_log (
  id             bigint generated always as identity primary key,
  enquiry_id     bigint references public.enquiries (id) on delete set null,
  channel        text not null check (channel in ('ai', 'template', 'whatsapp')),
  summary        text not null check (length(trim(summary)) between 1 and 1000),
  customer_phone text check (customer_phone is null or length(trim(customer_phone)) between 1 and 30),
  actor_id       uuid not null default auth.uid() references public.profiles (id),
  created_at     timestamptz not null default now(),
  deleted_at     timestamptz,
  deleted_by     uuid references public.profiles (id) on delete set null
);

create index comm_log_enquiry_idx on public.communication_log (enquiry_id);
create index comm_log_actor_idx on public.communication_log (actor_id);
create index comm_log_deleted_idx on public.communication_log (deleted_at);

alter table public.communication_log enable row level security;

create policy "strict owner reads all communication log" on public.communication_log
  for select to authenticated
  using (public.is_strict_owner());

create policy "admin reads active communication log" on public.communication_log
  for select to authenticated
  using (
    public.is_owner()
    and not public.is_strict_owner()
    and deleted_at is null
  );

create policy "staff reads own communication log" on public.communication_log
  for select to authenticated
  using (
    public.is_staff()
    and actor_id = auth.uid()
    and deleted_at is null
  );

create policy "staff inserts own communication log" on public.communication_log
  for insert to authenticated
  with check (
    public.is_staff()
    and actor_id = auth.uid()
    and deleted_at is null
  );

-- Only Owner (strict) can soft-delete or restore communication history entries.
create policy "strict owner updates communication log" on public.communication_log
  for update to authenticated
  using (public.is_strict_owner())
  with check (public.is_strict_owner());

-- Permanent cleanup helper for Trash entries older than 30 days.
create or replace function public.purge_expired_communication_trash()
returns integer
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_count integer;
begin
  delete from public.communication_log
  where deleted_at is not null
    and deleted_at < now() - interval '30 days';
  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

revoke all on function public.purge_expired_communication_trash() from public, anon, authenticated;
