-- Units list
create table if not exists public.units (
  code       text primary key check (code ~ '^[a-z]{1,10}$'),
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now()
);

insert into public.units (code) values ('kg'), ('pcs')
  on conflict (code) do nothing;

-- Products must use a listed unit; a unit in use cannot be deleted
alter table public.products
  drop constraint if exists products_unit_fk;
alter table public.products
  add constraint products_unit_fk
  foreign key (unit) references public.units(code) on delete restrict;

-- Access: active owner, admin and staff only
alter table public.units enable row level security;

create policy "units access"
  on public.units for all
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