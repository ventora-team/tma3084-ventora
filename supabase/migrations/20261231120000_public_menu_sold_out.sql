-- public_menu: add sold_out. Stock is read by a definer function that returns only true or false,
-- so anonymous visitors never see quantities. Same stock rule as the app (stockFor <= 0).
create or replace function public.product_is_sold_out(p_product_id bigint)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((
    select sum(b.quantity)
      from public.inventory_batch b
     where b.product_id = p_product_id
       and b.removed_at is null
       and b.replace_by >= current_date
       and b.early_status is null
  ), 0) <= 0
$$;

revoke all on function public.product_is_sold_out(bigint) from public;
grant execute on function public.product_is_sold_out(bigint) to anon, authenticated;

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
    public.product_is_sold_out(p.id) as sold_out,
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
