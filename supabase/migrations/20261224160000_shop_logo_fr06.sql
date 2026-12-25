-- FR-06 / FR-08: the shop-wide halal logo. The Owner or Admin uploads it in the
-- app; the QR menu shows it in the corner. The logo file is public (the QR menu
-- is open to customers); only the Owner or Admin can change it.

-- Public bucket for shop images
insert into storage.buckets (id, name, public)
values ('shop-assets', 'shop-assets', true)
on conflict (id) do nothing;

-- Key/value shop settings. The QR menu reads them with the anon key.
create table if not exists public.shop_settings (
  key         text primary key,
  value       text not null,
  updated_at  timestamptz not null default now(),
  updated_by  uuid references auth.users (id)
);

alter table public.shop_settings enable row level security;

create policy "anyone reads shop settings"
  on public.shop_settings for select
  to anon, authenticated
  using (true);

create policy "owner manages shop settings"
  on public.shop_settings for all
  to authenticated
  using (public.is_owner())
  with check (public.is_owner());

-- Only the Owner or Admin can upload or replace files in the shop bucket
create policy "owner uploads shop assets"
  on storage.objects for insert
  to authenticated
  with check (bucket_id = 'shop-assets' and public.is_owner());

create policy "owner replaces shop assets"
  on storage.objects for update
  to authenticated
  using (bucket_id = 'shop-assets' and public.is_owner())
  with check (bucket_id = 'shop-assets' and public.is_owner());
