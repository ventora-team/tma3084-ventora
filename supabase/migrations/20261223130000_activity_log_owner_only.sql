-- Activity log (SRS FR-12): Owner only, kept one month.
-- Replaces two policies that were too wide:
--   "owner reads activity" used is_owner(), which also includes Admin;
--   "staff read own activity" let any staff member read rows about themselves.

drop policy if exists "owner reads activity" on public.activity_log;
drop policy if exists "staff read own activity" on public.activity_log;

create policy "strict owner reads activity" on public.activity_log
  for select to authenticated
  using (public.is_strict_owner());

-- Deletes entries older than one month and returns how many were removed.
create or replace function public.purge_expired_activity_log()
returns integer
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_count integer;
begin
  delete from public.activity_log
  where created_at < now() - interval '1 month';
  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

revoke all on function public.purge_expired_activity_log() from public, anon, authenticated;

-- Follow-up, not in this migration: schedule purge_expired_activity_log() daily (for example with pg_cron).
