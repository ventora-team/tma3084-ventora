-- FR-16: keep the customers table up to date from orders (SDS 4.2).
-- A trigger on orders saves each order's phone and name to customers, so the order
-- functions do not need to change. A later order with a name updates the stored name.
-- Orders with no phone (walk-ins) are skipped.

create or replace function public.upsert_customer_from_order()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if coalesce(new.customer_phone, '') <> '' then
    insert into public.customers (phone, name)
    values (new.customer_phone, nullif(new.customer_name, ''))
    on conflict (phone) do update
      set name = coalesce(nullif(excluded.name, ''), public.customers.name);
  end if;
  return new;
end;
$$;

revoke all on function public.upsert_customer_from_order() from public, anon, authenticated;

drop trigger if exists orders_upsert_customer on public.orders;
create trigger orders_upsert_customer
  after insert or update of customer_phone, customer_name on public.orders
  for each row execute function public.upsert_customer_from_order();
