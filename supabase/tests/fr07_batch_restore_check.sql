-- FR-07 batch early-mark and restore check.
-- Run after `supabase migration up --include-all` on the local database.
-- Everything is rolled back at the end, so no test data is kept.

begin;

-- Setup (runs as the database owner, before switching to a signed-in role).
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-000000000007', 'fr07-staff@example.com'),
  ('00000000-0000-0000-0000-000000000008', 'fr07-admin@example.com')
on conflict (id) do nothing;

insert into public.profiles (id, username, full_name, role, active) values
  ('00000000-0000-0000-0000-000000000007', 'fr07_staff', 'FR07 Staff', 'staff', true),
  ('00000000-0000-0000-0000-000000000008', 'fr07_admin', 'FR07 Admin', 'admin', true)
on conflict (id) do nothing;

insert into public.products (name, category) values ('FR07 test cake', 'test');

-- Batch A: live, 4 units, replace-by in 10 days.
insert into public.inventory_batch (id, product_id, quantity, received_on, replace_by)
select '00000000-0000-0000-0000-00000000000a', p.id, 4, current_date, current_date + 10
from public.products p where p.name = 'FR07 test cake';

-- Batch B: already past replace-by, but marked expired early (a restore must fail).
insert into public.inventory_batch (id, product_id, quantity, received_on, replace_by,
                                    early_status, early_marked_at)
select '00000000-0000-0000-0000-00000000000b', p.id, 2, current_date - 5, current_date - 1,
       'expired', now()
from public.products p where p.name = 'FR07 test cake';

-- Signed-in checks from here on.
set local role authenticated;

-- 1. Stock before any mark: 4 (batch A only; batch B is past replace-by).
do $$
declare v_stock numeric;
begin
  select stock into v_stock from public.product_stock
  where product_id = (select id from public.products where name = 'FR07 test cake');
  if v_stock is distinct from 4 then
    raise exception 'FAIL 1: expected stock 4 before marking, got %', v_stock;
  end if;
end $$;

-- 2. Staff marks batch A unusable; stock drops to 0.
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000007', true);
select public.mark_batch_early('00000000-0000-0000-0000-00000000000a', 'unusable');

do $$
declare v_stock numeric;
begin
  select stock into v_stock from public.product_stock
  where product_id = (select id from public.products where name = 'FR07 test cake');
  if v_stock is distinct from 0 then
    raise exception 'FAIL 2: expected stock 0 after marking unusable, got %', v_stock;
  end if;
end $$;

-- 3. Marking the same batch again is refused.
do $$
begin
  perform public.mark_batch_early('00000000-0000-0000-0000-00000000000a', 'expired');
  raise exception 'FAIL 3: a second mark was accepted';
exception when others then
  if sqlerrm not like '%already marked%' then raise; end if;
end $$;

-- 4. Staff cannot restore: the RPC refuses.
do $$
begin
  perform public.restore_batch('00000000-0000-0000-0000-00000000000a');
  raise exception 'FAIL 4: staff restored a batch through restore_batch';
exception when others then
  if sqlerrm not like '%Only the Owner or Admin%' then raise; end if;
end $$;

-- 5. Staff cannot restore by a direct update: the trigger refuses.
do $$
begin
  update public.inventory_batch
  set early_status = null, early_marked_at = null, early_marked_by = null
  where id = '00000000-0000-0000-0000-00000000000a';
  raise exception 'FAIL 5: staff restored a batch by direct update';
exception when others then
  if sqlerrm not like '%Only the Owner or Admin%' then raise; end if;
end $$;

-- 6. Admin restores batch A before its replace-by date; stock returns to 4.
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000008', true);
select public.restore_batch('00000000-0000-0000-0000-00000000000a');

do $$
declare v_stock numeric;
begin
  select stock into v_stock from public.product_stock
  where product_id = (select id from public.products where name = 'FR07 test cake');
  if v_stock is distinct from 4 then
    raise exception 'FAIL 6: expected stock 4 after admin restore, got %', v_stock;
  end if;
end $$;

-- 7. Restore of batch B (past its replace-by date) is refused, even for the Owner or Admin.
do $$
begin
  perform public.restore_batch('00000000-0000-0000-0000-00000000000b');
  raise exception 'FAIL 7: a batch past its replace-by date was restored';
exception when others then
  if sqlerrm not like '%passed its expiry date%' then raise; end if;
end $$;

rollback;
