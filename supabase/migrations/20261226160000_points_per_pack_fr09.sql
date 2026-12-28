-- FR-09 points per pack (SRS v1.1 FR-09 item 3; owner instruction 26 Dec 2026).
-- Points are set for each size of a product, as whole points per pack, regardless of price.
-- Earned at Completion = sum over the order's items of (packs ordered x points_per_pack of the
-- size bought). Items with no size earn nothing. Everything else in FR-09 is unchanged.
--
-- Transition: the current menu form still edits products.points_value. Until the per-size form
-- is built (SRS v1.1 FR-02/FR-06), that value is copied to every size of the product, so earning
-- keeps working. Once the per-size form writes points_per_pack, drop the two sync triggers below.

alter table public.product_sizes
  add column if not exists points_per_pack integer not null default 0
  check (points_per_pack >= 0);

-- Starting values: copy each product's current points value to its sizes (owner to change).
update public.product_sizes s
   set points_per_pack = p.points_value
  from public.products p
 where p.id = s.product_id
   and s.points_per_pack = 0
   and p.points_value > 0;

-- A new size takes the product's current points value until the owner sets its own.
create or replace function public.size_points_default()
returns trigger
language plpgsql
security definer
set search_path to ''
as $$
begin
  if new.points_per_pack = 0 then
    select p.points_value into new.points_per_pack
    from public.products p
    where p.id = new.product_id;
  end if;
  return new;
end;
$$;

-- Transitional only: a change to the product's points value is copied to all its sizes.
create or replace function public.sync_size_points_from_product()
returns trigger
language plpgsql
security definer
set search_path to ''
as $$
begin
  if new.points_value is distinct from old.points_value then
    update public.product_sizes
       set points_per_pack = new.points_value
     where product_id = new.id;
  end if;
  return new;
end;
$$;

revoke all on function public.size_points_default() from public, anon, authenticated;
revoke all on function public.sync_size_points_from_product() from public, anon, authenticated;

drop trigger if exists product_sizes_points_default on public.product_sizes;
create trigger product_sizes_points_default
  before insert on public.product_sizes
  for each row execute function public.size_points_default();

drop trigger if exists products_sync_size_points on public.products;
create trigger products_sync_size_points
  after update of points_value on public.products
  for each row execute function public.sync_size_points_from_product();

-- Earn: points come from the size bought, not from the product.
create or replace function public.earn_order_points(p_order_id bigint)
returns void
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_phone text;
  v_points integer;
begin
  select o.customer_phone,
         coalesce((
           select sum(oi.quantity * ps.points_per_pack)
           from public.order_items oi
           join public.product_sizes ps on ps.id = oi.size_id
           where oi.order_id = o.id
         ), 0)::integer
  into v_phone, v_points
  from public.orders o
  where o.id = p_order_id;

  if coalesce(v_phone, '') = '' or coalesce(v_points, 0) <= 0 then
    return;
  end if;
  -- A customer who withdrew consent earns nothing new (existing points stay usable).
  if exists (
    select 1 from public.loyalty_consents c
    where c.customer_phone = v_phone and not c.consent_given
  ) then
    return;
  end if;
  -- Each completion earns once.
  if exists (
    select 1 from public.points_lots
    where earned_order_id = p_order_id and not voided
  ) then
    return;
  end if;

  insert into public.points_lots (customer_phone, earned_order_id, points, points_left, expires_at)
  values (v_phone, p_order_id, v_points, v_points, pg_catalog.now() + interval '12 months');
end;
$$;
