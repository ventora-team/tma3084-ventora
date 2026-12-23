-- FR-11: temporary passwords for staff and admin accounts.
-- A temporary password forces a change at next login and ends existing sessions.

alter table public.profiles
  add column if not exists must_change_password boolean not null default false;

-- A user clears their own flag after changing their password.
-- Only the caller's own row is touched.
create or replace function public.clear_must_change_password()
returns void
language sql
security definer
set search_path = ''
as $$
  update public.profiles
     set must_change_password = false
   where id = auth.uid();
$$;

revoke all on function public.clear_must_change_password() from public, anon;
grant execute on function public.clear_must_change_password() to authenticated;

-- Ends every session of an account. Called by the server (service role) only.
create or replace function public.revoke_user_sessions(p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from auth.refresh_tokens where user_id = p_user_id::text;
  delete from auth.sessions where user_id = p_user_id;
end;
$$;

revoke all on function public.revoke_user_sessions(uuid) from public, anon, authenticated;
grant execute on function public.revoke_user_sessions(uuid) to service_role;
