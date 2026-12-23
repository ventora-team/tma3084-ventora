-- FR-17 local DB verification script (run after `supabase db reset`).
-- Wraps all writes in a transaction and rolls back at the end.

begin;

-- Setup three auth/profile fixtures: owner, admin, staff.
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-000000000001', 'fr17-owner@example.com'),
  ('00000000-0000-0000-0000-000000000002', 'fr17-admin@example.com'),
  ('00000000-0000-0000-0000-000000000003', 'fr17-staff@example.com')
on conflict (id) do nothing;

insert into public.profiles (id, username, full_name, role, active) values
  ('00000000-0000-0000-0000-000000000001', 'fr17_owner', 'FR17 Owner', 'owner', true),
  ('00000000-0000-0000-0000-000000000002', 'fr17_admin', 'FR17 Admin', 'admin', true),
  ('00000000-0000-0000-0000-000000000003', 'fr17_staff', 'FR17 Staff', 'staff', true)
on conflict (id) do update
  set role = excluded.role, active = excluded.active;

-- 1. Staff can insert an enquiry using the ENQ-YYYY-MM-XXXX column default.
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000003';
insert into public.enquiries (message, customer_name, customer_phone)
values ('Custom chocolate cake?', 'Test Customer', '012-3456789');

do $$
declare
  v_ref text;
begin
  select reference into v_ref from public.enquiries where message = 'Custom chocolate cake?';
  if v_ref !~ '^ENQ-\d{4}-\d{2}-\d{4}$' then
    raise exception 'Unexpected enquiry reference: %', v_ref;
  end if;
end $$;

-- 2. Staff cannot edit non-status columns on their own enquiry.
do $$
begin
  update public.enquiries set message = 'Tampered' where message = 'Custom chocolate cake?';
  raise exception 'Expected staff non-status edit to fail';
exception
  when others then
    if sqlerrm not like '%Staff can only mark their open enquiries as resolved%' then
      raise;
    end if;
end $$;

-- 3. Staff can resolve their open enquiry, and cannot reopen it.
update public.enquiries set status = 'resolved' where message = 'Custom chocolate cake?';

do $$
begin
  update public.enquiries set status = 'open' where message = 'Custom chocolate cake?';
  raise exception 'Expected staff reopen to fail';
exception
  when check_violation then null;
  when others then
    if sqlerrm not like '%Only Owner or Admin can reopen%' then
      raise;
    end if;
end $$;

-- 4. Owner can reopen and assign to staff.
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';
update public.enquiries
set status = 'open', assigned_to = '00000000-0000-0000-0000-000000000003'
where message = 'Custom chocolate cake?';

-- 5. Staff logs communication entry; Owner soft-deletes it to Trash.
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000003';
insert into public.communication_log (channel, summary, customer_phone)
values ('ai', 'Drafted reply', '012-3456789');

set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';
update public.communication_log
set deleted_at = now(), deleted_by = '00000000-0000-0000-0000-000000000001'
where summary = 'Drafted reply';

-- 6. Admin MUST NOT see soft-deleted Trash rows; Owner MUST see them.
set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000002';
do $$
declare
  v_count integer;
begin
  select count(*) into v_count from public.communication_log where summary = 'Drafted reply';
  if v_count <> 0 then
    raise exception 'Admin should not see Trash rows, saw %', v_count;
  end if;
end $$;

set local request.jwt.claim.sub = '00000000-0000-0000-0000-000000000001';
do $$
declare
  v_count integer;
begin
  select count(*) into v_count from public.communication_log where summary = 'Drafted reply';
  if v_count <> 1 then
    raise exception 'Owner should see Trash row, saw %', v_count;
  end if;
end $$;

-- 7. Deactivating staff clears assigned_to on open enquiries.
reset role;
update public.profiles set active = false where id = '00000000-0000-0000-0000-000000000003';

do $$
declare
  v_assigned uuid;
begin
  select assigned_to into v_assigned from public.enquiries where message = 'Custom chocolate cake?';
  if v_assigned is not null then
    raise exception 'Expected open enquiry to be unassigned after staff deactivation';
  end if;
end $$;

rollback;
