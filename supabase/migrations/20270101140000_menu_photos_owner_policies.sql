-- Owner uploads, replaces and removes product photos in the menu-photos bucket.
insert into storage.buckets (id, name, public)
values ('menu-photos', 'menu-photos', true)
on conflict (id) do nothing;

create policy "owner uploads menu photos" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'menu-photos' and is_owner());

create policy "owner replaces menu photos" on storage.objects
  for update to authenticated
  using (bucket_id = 'menu-photos' and is_owner())
  with check (bucket_id = 'menu-photos' and is_owner());

create policy "owner deletes menu photos" on storage.objects
  for delete to authenticated
  using (bucket_id = 'menu-photos' and is_owner());