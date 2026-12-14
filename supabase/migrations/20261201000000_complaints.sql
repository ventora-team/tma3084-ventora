-- Complaints (FR-AI-02): staff and AI flag customer complaints; only owner/admin reads or marks handled.
-- No AI reply column: flagged messages never get an AI reply.

create table public.complaints (
  id            bigint generated always as identity primary key,
  message       text not null check (length(trim(message)) between 1 and 2000),
  flagged_by    text not null check (flagged_by in ('ai', 'staff')),
  flagged_by_id uuid default auth.uid(),
  flagged_at    timestamptz not null default now(),
  status        text not null default 'new' check (status in ('new', 'handled')),
  handled_at    timestamptz,
  handled_by    uuid,
  constraint complaints_flagged_by_fkey foreign key (flagged_by_id) references public.profiles (id),
  constraint complaints_handled_by_fkey foreign key (handled_by) references public.profiles (id)
);

create index complaints_status_flagged_idx on public.complaints (status, flagged_at desc);

alter table public.complaints enable row level security;

-- Active staff (including owner/admin via is_staff()) can flag a new complaint.
create policy "staff add complaints" on public.complaints
  for insert to authenticated
  with check (
    public.is_staff()
    and status = 'new'
    and handled_at is null
    and handled_by is null
    and (flagged_by_id is null or flagged_by_id = auth.uid())
  );

-- Only the owner (and admin, via is_owner()) can read, update, or release complaints.
create policy "owner reads complaints" on public.complaints
  for select to authenticated
  using (public.is_owner());

create policy "owner updates complaints" on public.complaints
  for update to authenticated
  using (public.is_owner())
  with check (public.is_owner());

create policy "owner deletes complaints" on public.complaints
  for delete to authenticated
  using (public.is_owner());
