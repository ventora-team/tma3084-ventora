alter table public.activity_log
  add column if not exists target_id uuid,
  add column if not exists actor_username text,
  add column if not exists target_username text;

create index if not exists activity_log_target_id_idx
  on public.activity_log (target_id);

drop policy if exists "staff read own activity" on public.activity_log;

create policy "staff read own activity"
  on public.activity_log
  for select
  to authenticated
  using (actor_id = auth.uid() or target_id = auth.uid());