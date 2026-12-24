-- FR-21 (SRS v1.0 section 3.2, SDS 5.7): in-app notifications.
-- A notifications table holds the alerts. refresh_alerts() runs every 15 minutes
-- (pg_cron) and opens or resolves the condition-based alerts. A trigger on enquiries
-- writes one alert per reassignment after a staff member is deactivated.
-- Read-only for staff: no alert changes stock, batches, orders or enquiries.
-- Points reservation pending 7 days: the kind exists so FR-09 can write it; no rule here yet.

create table if not exists public.notifications (
  id           bigint generated always as identity primary key,
  kind         text not null check (kind in (
                 'low_stock', 'expiring_batch', 'ready_not_collected',
                 'enquiry_reassigned', 'points_reservation_pending')),
  title        text not null,
  detail       text not null default '',
  dedupe_key   text not null unique,
  created_at   timestamptz not null default now(),
  resolved_at  timestamptz
);

alter table public.notifications enable row level security;
revoke all on table public.notifications from anon, authenticated;
grant select on table public.notifications to authenticated;

create policy "staff read notifications" on public.notifications
  for select to authenticated using (public.is_staff());

-- Opens, updates or resolves condition-based alerts. Runs as the cron owner.
create or replace function public.refresh_alerts()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_today date := (now() at time zone 'Asia/Kuala_Lumpur')::date;
begin
  -- Resolve every condition-based alert first. The upserts below reopen any that still apply.
  -- All of this runs in one transaction, so the app never sees the intermediate state.
  update public.notifications
     set resolved_at = now()
   where resolved_at is null
     and kind in ('low_stock', 'expiring_batch', 'ready_not_collected');

  -- Low stock: active stock above 0 and at or below the product's low_stock_level, set per
  -- product by Admin or Owner (SRS 3.2 FR-06, FR-07). No level set means no alert.
  -- Zero stock is shown as Out of Stock, not alerted.
  insert into public.notifications (kind, title, detail, dedupe_key)
  select
    'low_stock',
    p.name || ' is low on stock',
    'Only ' || trim(to_char(s.total, 'FM999990.###')) || ' left in active batches.',
    'low_stock:' || p.id
  from (
    select b.product_id, sum(b.quantity) as total
    from public.inventory_batch b
    where b.removed_at is null and b.replace_by > v_today
    group by b.product_id
  ) s
  join public.products p on p.id = s.product_id
  where s.total > 0 and p.low_stock_level is not null and s.total <= p.low_stock_level
  on conflict (dedupe_key) do update
    set resolved_at = null, title = excluded.title, detail = excluded.detail;

  -- Expiring Soon: replace-by is after today and within 3 days, with stock left (SRS 3.5, S3).
  -- On the replace-by date the batch is Expired, so it is not alerted here.
  insert into public.notifications (kind, title, detail, dedupe_key)
  select
    'expiring_batch',
    p.name || ' batch expires soon',
    'Replace by ' || to_char(b.replace_by, 'DD Mon YYYY') || ', '
      || trim(to_char(b.quantity, 'FM999990.###')) || ' left.',
    'expiring:' || b.id
  from public.inventory_batch b
  join public.products p on p.id = b.product_id
  where b.removed_at is null
    and b.quantity > 0
    and b.replace_by > v_today
    and b.replace_by <= v_today + 3
  on conflict (dedupe_key) do update
    set resolved_at = null, title = excluded.title, detail = excluded.detail;

  -- Ready for more than 24 hours and not collected. Ready time is the latest
  -- order_history row that moved the order to 'ready', else the order's created_at.
  insert into public.notifications (kind, title, detail, dedupe_key)
  select
    'ready_not_collected',
    'Ready order for ' || o.customer_name || ' not collected',
    'Ready since '
      || to_char(coalesce(r.ready_at, o.created_at) at time zone 'Asia/Kuala_Lumpur', 'DD Mon HH24:MI')
      || '.',
    'ready:' || o.id
  from public.orders o
  left join lateral (
    select max(h.occurred_at) as ready_at
    from public.order_history h
    where h.order_id = o.id and h.to_status = 'ready'
  ) r on true
  where o.status = 'ready'
    and coalesce(r.ready_at, o.created_at) < now() - interval '24 hours'
  on conflict (dedupe_key) do update
    set resolved_at = null, title = excluded.title, detail = excluded.detail;
end;
$$;

revoke all on function public.refresh_alerts() from public, anon, authenticated;

-- Schedule every 15 minutes. Re-running this migration replaces the job.
select cron.schedule('refresh-alerts', '*/15 * * * *', $$select public.refresh_alerts();$$);

-- One alert per reassignment. The FR-17 trigger unassigns the enquiries of a deactivated
-- staff member; this trigger fires after that update and writes the alert.
create or replace function public.notify_enquiry_reassigned()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if old.assigned_to is not null
     and new.assigned_to is null
     and exists (
       select 1 from public.profiles p
       where p.id = old.assigned_to and not p.active
     )
  then
    insert into public.notifications (kind, title, detail, dedupe_key)
    values (
      'enquiry_reassigned',
      'Enquiry ' || new.reference || ' reassigned',
      'Its staff member was deactivated. The enquiry is now unassigned.',
      'enquiry_reassigned:' || new.id || ':' || (extract(epoch from clock_timestamp()) * 1000)::bigint
    );
  end if;
  return new;
end;
$$;

drop trigger if exists enquiries_notify_reassigned on public.enquiries;
create trigger enquiries_notify_reassigned
  after update of assigned_to on public.enquiries
  for each row execute function public.notify_enquiry_reassigned();
