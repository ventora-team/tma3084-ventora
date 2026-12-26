-- FR-09 item 7 (SRS v1.0 3.2 FR-09; SDS 5.3.2): a points reservation still pending
-- after 7 days is released and staff are alerted.
-- Decision, 26 Dec 2026 (team, against SRS and SDS v1.0 defaults): the hold is released,
-- so the points return to the customer's balance. The order keeps its own record for staff to check.
-- Runs every 15 minutes through pg_cron. Re-running this migration replaces the job.

create or replace function public.expire_stale_points_holds()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  r record;
begin
  for r in
    select distinct h.order_id
      from public.points_holds h
     where h.status = 'held'
       and h.created_at < pg_catalog.now() - interval '7 days'
  loop
    perform public.release_order_points(r.order_id);

    insert into public.notifications (kind, title, detail, dedupe_key)
    values (
      'points_reservation_pending',
      'Points reservation released after 7 days',
      'Order ' || r.order_id || ': points reservation released after 7 days. Check the order.',
      'points_hold_stale:' || r.order_id
    )
    on conflict (dedupe_key) do update
      set resolved_at = null,
          title = excluded.title,
          detail = excluded.detail;
  end loop;
end;
$$;

revoke all on function public.expire_stale_points_holds() from public, anon, authenticated;

select cron.schedule(
  'points-hold-alerts',
  '*/15 * * * *',
  $$select public.expire_stale_points_holds();$$
);
