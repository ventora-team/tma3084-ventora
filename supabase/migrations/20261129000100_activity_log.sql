-- Activity log (FR-12): owner-only, read-only in the app.
-- Rows only enter through log_event(), so the app cannot edit history (NFR-11).

create table public.activity_log (
  id          bigint generated always as identity primary key,
  actor_id    uuid references public.profiles (id),
  event_type  text not null check (event_type in (
    'login', 'status', 'deposit', 'payment', 'availability',
    'points', 'menu', 'inventory', 'account', 'role_change', 'ai_approval'
  )),
  summary     text not null check (length(summary) between 1 and 300),
  created_at  timestamptz not null default now()
);

create index activity_log_created_idx on public.activity_log (created_at desc);

alter table public.activity_log enable row level security;

-- Only the owner (and admin, via is_owner) can read the log.
create policy "owner reads activity" on public.activity_log
  for select to authenticated using (public.is_owner());

-- No insert, update or delete for signed-in users.
revoke insert, update, delete on public.activity_log from anon, authenticated;

-- The one way in: an active account records its own action.
create function public.log_event(p_type text, p_summary text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null or not public.is_staff() then
    raise exception 'Not signed in as an active account';
  end if;
  insert into public.activity_log (actor_id, event_type, summary)
  values (auth.uid(), p_type, p_summary);
end $$;

revoke execute on function public.log_event(text, text) from public, anon;
grant execute on function public.log_event(text, text) to authenticated;