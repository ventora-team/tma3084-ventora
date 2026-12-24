-- FR-21 (v1): in-app alerts for signed-in staff and owner.
-- Read-only: the function never changes stock, batches or orders.
-- Alerts: low stock, expiring batch, expired batch, Ready order not collected in 24 hours.
-- Points-reservation and enquiry-reassignment alerts are out of scope for v1.

create or replace function public.staff_alerts()
returns table (kind text, title text, detail text)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_today date := (now() at time zone 'Asia/Kuala_Lumpur')::date;
begin
  if not public.is_staff() then
    raise exception 'Not allowed';
  end if;

  return query
  -- Low stock: active stock is above 0 and at or below the product's low_stock_level
  -- (FR-06, FR-07). Falls back to 3 (kLowStockLevel) if the product has none set.
  select
    'low_stock'::text,
    p.name || ' is low on stock',
    'Only ' || trim(to_char(s.total, 'FM999990.###')) || ' left in active batches.'
  from (
    select b.product_id, sum(b.quantity) as total
    from public.inventory_batch b
    where b.removed_at is null and b.replace_by >= v_today
    group by b.product_id
  ) s
  join public.products p on p.id = s.product_id
  where s.total > 0 and s.total <= coalesce(p.low_stock_level, 3)

  union all

  -- Expiring soon: replace-by is after today and within 3 days (SRS 3.5, S3).
  select
    'expiring_batch'::text,
    p.name || ' batch expires soon',
    'Replace by ' || to_char(b.replace_by, 'DD Mon YYYY') || ', '
      || trim(to_char(b.quantity, 'FM999990.###')) || ' left.'
  from public.inventory_batch b
  join public.products p on p.id = b.product_id
  where b.removed_at is null
    and b.quantity > 0
    and b.replace_by > v_today
    and b.replace_by <= v_today + 3

  union all

  -- Expired: on or after replace-by (SRS 3.5), with stock still recorded.
  select
    'expired_batch'::text,
    p.name || ' batch has expired',
    'Replace by ' || to_char(b.replace_by, 'DD Mon YYYY') || ', '
      || trim(to_char(b.quantity, 'FM999990.###')) || ' still recorded.'
  from public.inventory_batch b
  join public.products p on p.id = b.product_id
  where b.removed_at is null
    and b.quantity > 0
    and b.replace_by <= v_today

  union all

  -- Ready for more than 24 hours and not collected.
  -- Ready time is the latest order_history row that moved the order to 'ready'.
  -- Falls back to the order's created_at if no such row exists.
  select
    'ready_not_collected'::text,
    'Ready order for ' || o.customer_name || ' not collected',
    'Ready since '
      || to_char(coalesce(r.ready_at, o.created_at) at time zone 'Asia/Kuala_Lumpur', 'DD Mon HH24:MI')
      || '.'
  from public.orders o
  left join lateral (
    select max(h.occurred_at) as ready_at
    from public.order_history h
    where h.order_id = o.id and h.to_status = 'ready'
  ) r on true
  where o.status = 'ready'
    and coalesce(r.ready_at, o.created_at) < now() - interval '24 hours'

  order by 1, 2;
end;
$$;

revoke all on function public.staff_alerts() from anon;
grant execute on function public.staff_alerts() to authenticated;
