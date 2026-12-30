-- FR-07: batches marked expired or unusable early.
-- Rules (SRS index, FR-07): staff can mark a live batch expired or unusable before its
-- replace-by date. Only the Owner or Admin can restore such a batch, and only before its
-- real replace-by date. Marked batches do not count towards stock.

-- 1. Early-mark columns on the batch row (soft delete via removed_at is unchanged).
alter table public.inventory_batch
  add column if not exists early_status text
    check (early_status in ('expired', 'unusable')),
  add column if not exists early_marked_at timestamptz,
  add column if not exists early_marked_by uuid references auth.users (id);

-- 2. Stock ignores batches marked early. Same columns as before, so create or replace works.
create or replace view public.product_stock
  with (security_invoker = true) as
select
  p.id as product_id,
  coalesce(sum(b.quantity) filter (
    where b.removed_at is null
      and b.early_status is null
      and b.replace_by >= current_date
  ), 0) as stock,
  min(b.replace_by) filter (
    where b.removed_at is null
      and b.early_status is null
      and b.quantity > 0
      and b.replace_by >= current_date
  ) as next_replace_by
from public.products p
left join public.inventory_batch b on b.product_id = p.id
group by p.id;

-- 3. Staff, Admin and Owner (active accounts) mark a live batch early.
create or replace function public.mark_batch_early(p_batch uuid, p_status text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not exists (
    select 1 from public.profiles
    where id = auth.uid() and active and role in ('owner', 'admin', 'staff')
  ) then
    raise exception 'Only active staff, admin or owner can mark a batch';
  end if;

  if p_status not in ('expired', 'unusable') then
    raise exception 'Status must be expired or unusable';
  end if;

  update public.inventory_batch
  set early_status = p_status,
      early_marked_at = now(),
      early_marked_by = auth.uid()
  where id = p_batch
    and removed_at is null
    and early_status is null;

  if not found then
    raise exception 'Batch not found, removed, or already marked';
  end if;
end;
$$;

-- 4. Owner or Admin restores a marked batch, before its replace-by date.
create or replace function public.restore_batch(p_batch uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.is_owner() then
    raise exception 'Only the Owner or Admin can restore a batch';
  end if;

  update public.inventory_batch
  set early_status = null,
      early_marked_at = null,
      early_marked_by = null
  where id = p_batch
    and early_status is not null;

  if not found then
    raise exception 'Batch not found or not marked early';
  end if;
end;
$$;

-- 5. Guard for direct table updates: the batch write policy lets staff update rows, so the
--    restore rules are also enforced here.
create or replace function public.inventory_batch_guard_early()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if old.early_status is not null and new.early_status is null then
    if not public.is_owner() then
      raise exception 'Only the Owner or Admin can restore a batch';
    end if;
    if old.replace_by < current_date then
      raise exception 'Batch has passed its expiry date and cannot be restored';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists inventory_batch_guard_early on public.inventory_batch;
create trigger inventory_batch_guard_early
  before update on public.inventory_batch
  for each row execute function public.inventory_batch_guard_early();

-- 6. Grants: signed-in users only.
revoke all on function public.mark_batch_early(uuid, text) from public, anon;
revoke all on function public.restore_batch(uuid) from public, anon;
grant execute on function public.mark_batch_early(uuid, text) to authenticated;
grant execute on function public.restore_batch(uuid) to authenticated;
