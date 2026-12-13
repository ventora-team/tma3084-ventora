-- Admin role: owner-level access granted by the owner. Only the owner changes roles.

-- 1. Allow the admin value.
alter table public.profiles drop constraint if exists profiles_role_check;
alter table public.profiles
  add constraint profiles_role_check check (role in ('owner', 'admin', 'staff'));

-- 2. Exactly one owner. A partial unique index means a second owner row cannot be inserted.
create unique index if not exists profiles_single_owner
  on public.profiles (role) where role = 'owner';

-- 3. Owner-level access for owner and admin. Used by every owner-only policy.
create or replace function public.is_owner() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role in ('owner', 'admin') and active
  )
$$;

-- 4. Only the owner may change a role, and the owner's own role never changes.
create or replace function public.guard_profile_role() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.role is distinct from old.role then
    if not exists (
      select 1 from public.profiles where id = auth.uid() and role = 'owner' and active
    ) then
      raise exception 'Only the owner can change roles';
    end if;
    if old.role = 'owner' then
      raise exception 'The owner role cannot be changed';
    end if;
    if new.role = 'owner' then
      raise exception 'Use a single owner account; the owner role cannot be given';
    end if;
  end if;
  return new;
end $$;

drop trigger if exists profiles_guard_role on public.profiles;
create trigger profiles_guard_role
  before update on public.profiles
  for each row execute function public.guard_profile_role();