-- Units on each product (chosen when the item is created)
alter table public.products
  add column if not exists unit text not null default 'pcs';

-- One row per restock. Stock is the sum of live, unexpired batches.
create table if not exists public.inventory_batch (
  id           uuid primary key default gen_random_uuid(),
  product_id   bigint not null references public.products(id) on delete restrict,
  quantity     numeric(10,3) not null check (quantity >= 0),
  received_on  date not null default current_date,
  replace_by   date not null,
  created_by   uuid references auth.users(id),
  removed_at   timestamptz,            -- soft delete (Remove batch)
  removed_by   uuid references auth.users(id),
  created_at   timestamptz not null default now(),
  constraint replace_by_after_received check (replace_by >= received_on)
);

create index if not exists inventory_batch_product_idx
  on public.inventory_batch (product_id)
  where removed_at is null;

-- Stock per product: live batches that have not passed replace-by
create or replace view public.product_stock
  with (security_invoker = true) as
select
  p.id as product_id,
  coalesce(sum(b.quantity) filter (
    where b.removed_at is null
      and b.replace_by >= current_date
  ), 0) as stock,
  min(b.replace_by) filter (
    where b.removed_at is null
      and b.quantity > 0
      and b.replace_by >= current_date
  ) as next_replace_by
from public.products p
left join public.inventory_batch b on b.product_id = p.id
group by p.id;

-- Access: active owner, admin and staff only
alter table public.inventory_batch enable row level security;

create policy "inventory read"
  on public.inventory_batch for select
  using (exists (
    select 1 from public.profiles pr
    where pr.id = auth.uid()
      and pr.active = true
      and pr.role in ('owner', 'admin', 'staff')
  ));

create policy "inventory write"
  on public.inventory_batch for all
  using (exists (
    select 1 from public.profiles pr
    where pr.id = auth.uid()
      and pr.active = true
      and pr.role in ('owner', 'admin', 'staff')
  ))
  with check (exists (
    select 1 from public.profiles pr
    where pr.id = auth.uid()
      and pr.active = true
      and pr.role in ('owner', 'admin', 'staff')
  ));