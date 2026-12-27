-- FR-06 sizes and packs (SRS v1.1 sections 2 and 3; owner instruction 26 Dec 2026).
-- Each size is either a count pack (price per piece or unit) or a weight pack (a fixed pack of a
-- set weight, priced per pack). There is no loose weight. Pack weights are whole grams.
-- Each product has a display unit (g or kg) used only for showing weight; it is never used in a
-- calculation. A size can be switched off: it is hidden from the QR menu and kept on old orders.
-- Price and points per pack are unchanged here; points were set per size in 20261226160000.

alter table public.products
  add column if not exists display_unit text not null default 'g'
  check (display_unit in ('g', 'kg'));

alter table public.product_sizes
  add column if not exists pricing_basis text not null default 'count'
  check (pricing_basis in ('count', 'weight')),
  add column if not exists pack_weight_g integer
  check (pack_weight_g is null or pack_weight_g > 0),
  add column if not exists active boolean not null default true;

alter table public.product_sizes drop constraint if exists product_sizes_weight_needs_grams;
alter table public.product_sizes add constraint product_sizes_weight_needs_grams
  check (pricing_basis = 'count' or pack_weight_g is not null);

-- Logged-out visitors read the new columns through the public view and the size policy.
grant select (pricing_basis, pack_weight_g, active) on public.product_sizes to anon;
grant select (display_unit) on public.products to anon;

drop policy if exists "public reads sizes of available products" on public.product_sizes;
create policy "public reads sizes of available products" on public.product_sizes
  for select to anon
  using (
    active
    and exists (select 1 from public.products p where p.id = product_id and p.available)
  );

-- public_menu: each size shows its pricing basis and pack weight; switched-off sizes are hidden.
-- Points stay hidden. Recreated with the same access settings as 20261114042448.
drop view if exists public.public_menu;
create view public.public_menu as
  select
    p.id,
    p.name,
    p.description,
    p.category,
    p.photo_url,
    p.halal,
    p.display_unit,
    coalesce(
      (select jsonb_agg(
                jsonb_build_object(
                  'label', s.label,
                  'price_sen', s.price_sen,
                  'pricing_basis', s.pricing_basis,
                  'pack_weight_g', s.pack_weight_g
                )
                order by s.sort_order, s.label)
         from public.product_sizes s
        where s.product_id = p.id and s.active),
      '[]'::jsonb
    ) as sizes
  from public.products p
  where p.available;

alter view public.public_menu set (security_invoker = true);
revoke all on public.public_menu from anon, authenticated;
grant select on public.public_menu to anon, authenticated;
