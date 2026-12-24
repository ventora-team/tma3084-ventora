-- FR-06: menu categories are rows, so the Owner or Admin can add, reorder and
-- remove them, and the order is kept. Products keep their category as text
-- (products.category), which must match a name here or be 'Unassigned'.

create table if not exists public.menu_categories (
  id          bigint generated always as identity primary key,
  name        text not null,
  sort_order  integer not null,
  created_at  timestamptz not null default now(),
  constraint menu_categories_name_length check (char_length(name) between 1 and 50)
);

-- Names are unique ignoring case
create unique index if not exists menu_categories_name_key
  on public.menu_categories (lower(name));

insert into public.menu_categories (name, sort_order) values
  ('Limited', 0), ('Cake', 1), ('Cookie', 2), ('Special', 3)
on conflict do nothing;

alter table public.menu_categories enable row level security;

-- Active staff (including owner and admin) can read the list
create policy "staff read menu categories"
  on public.menu_categories for select
  to authenticated
  using (public.is_staff());

-- Owner and Admin (is_owner() covers both) manage it
create policy "owner manages menu categories"
  on public.menu_categories for all
  to authenticated
  using (public.is_owner())
  with check (public.is_owner());

-- Removing a category moves its products to Unassigned and deletes the row,
-- in one transaction, so nothing is left half-done.
create or replace function public.remove_menu_category(p_name text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.is_owner() then
    raise exception 'Only the Owner or Admin can remove a category.';
  end if;

  update public.products
  set category = 'Unassigned'
  where category = p_name;

  delete from public.menu_categories where name = p_name;
  if not found then
    raise exception 'Category not found.';
  end if;
end;
$$;

revoke all on function public.remove_menu_category(text) from public, anon;
grant execute on function public.remove_menu_category(text) to authenticated;
