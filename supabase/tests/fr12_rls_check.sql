begin;

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'fr12_admin@example.com')
on conflict (id) do nothing;

alter table public.profiles disable trigger profiles_guard_role;
insert into public.profiles (id, username, full_name, role, active) values
  ('00000000-0000-0000-0000-00000000000a', 'fr12_admin', 'FR12 Admin', 'admin', true)
on conflict (id) do update set role = excluded.role, active = excluded.active;
alter table public.profiles enable trigger profiles_guard_role;

insert into public.activity_log (event_type, summary)
values ('account', 'FR12 test row');

select role, active from public.profiles where id = '00000000-0000-0000-0000-00000000000a';

set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-0000-0000-00000000000a';
select auth.uid() as uid, public.is_strict_owner() as strict_owner;
select count(*) as admin_rows from public.activity_log;

rollback;
