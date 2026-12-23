-- Complaints v0.2 update (FR-AI-02, SDS Table 3.1/4.1).
-- Releasing a complaint sets status='released' instead of deleting the row,
-- preserving the audit trail alongside log_event.
-- Active staff can read their own flagged complaints; owner/admin read all.

alter table public.complaints
  add column if not exists order_id bigint references public.orders (id) on delete set null;

alter table public.complaints drop constraint if exists complaints_status_check;
alter table public.complaints add constraint complaints_status_check
  check (status in ('new', 'handled', 'released'));

create policy "staff reads own flagged complaints" on public.complaints
  for select to authenticated
  using (
    public.is_staff()
    and flagged_by_id = auth.uid()
  );

-- Allow complaint_release audit entries via log_event().
alter table public.activity_log drop constraint if exists activity_log_event_type_check;
alter table public.activity_log add constraint activity_log_event_type_check
  check (event_type in (
    'login', 'status', 'deposit', 'payment', 'availability',
    'points', 'menu', 'inventory', 'account', 'role_change',
    'ai_approval', 'complaint_release'
  ));
