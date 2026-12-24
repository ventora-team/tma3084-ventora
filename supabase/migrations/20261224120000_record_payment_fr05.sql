-- FR-05 (SRS 3.2, 3.5): record a payment on an existing order, and verify pending ones.
-- Mode 'deposit': 30% of the grand total, half up (SRS FR-05).
-- Mode 'full': the whole balance. When no deposit exists yet, it is stored as the deposit
--   (100% upfront, SRS FR-05); otherwise it is stored as the balance.
-- Cash is confirmed when recorded. DuitNow, bank transfer and other wait for verify_payment.
-- The first recorded payment moves a Pending Confirmation order to Confirmed.
-- Not included: partial balance payments (payments allow one row per stage).

create or replace function public.record_payment(
  p_order_id       bigint,
  p_mode           text,
  p_payment_method text
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_staff_id     uuid := auth.uid();
  v_grand        integer;
  v_order_status text;
  v_paid         integer;
  v_balance      integer;
  v_has_deposit  boolean;
  v_stage        text;
  v_amount       integer;
  v_status       text;
  v_payment_id   bigint;
begin
  if v_staff_id is null or not public.is_staff() then
    raise exception 'Only active staff can record payments.';
  end if;
  if p_payment_method not in ('cash', 'duitnow_qr', 'bank_transfer', 'other') then
    raise exception 'Invalid payment method.';
  end if;
  if p_mode not in ('deposit', 'full') then
    raise exception 'Invalid payment mode.';
  end if;

  select grand_total_sen, status into v_grand, v_order_status
  from public.orders where id = p_order_id for update;
  if not found then
    raise exception 'Order not found.';
  end if;
  if v_order_status in ('cancelled', 'completed') then
    raise exception 'This order cannot take payments.';
  end if;

  select coalesce(sum(amount_sen), 0) into v_paid
  from public.payments
  where order_id = p_order_id and status in ('confirmed', 'pending_verification');
  v_balance := v_grand - v_paid;
  if v_balance <= 0 then
    raise exception 'This order is already fully paid.';
  end if;

  select exists (
    select 1 from public.payments
    where order_id = p_order_id and payment_stage = 'deposit'
      and status in ('confirmed', 'pending_verification')
  ) into v_has_deposit;
  if v_has_deposit and p_mode = 'deposit' then
    raise exception 'The deposit is already recorded.';
  end if;

  if p_mode = 'deposit' then
    v_stage := 'deposit';
    v_amount := ((v_grand * 30 + 50) / 100)::integer;
  elsif v_has_deposit then
    v_stage := 'balance';
    v_amount := v_balance;
  else
    v_stage := 'deposit';
    v_amount := v_balance;
  end if;

  if v_amount > v_balance then
    raise exception 'The amount is above the balance.';
  end if;

  v_status := case when p_payment_method = 'cash' then 'confirmed' else 'pending_verification' end;

  insert into public.payments (
    order_id, payment_stage, amount_sen, payment_method,
    recorded_by, status, verified_by, verified_at
  )
  values (
    p_order_id, v_stage, v_amount, p_payment_method,
    v_staff_id, v_status,
    case when v_status = 'confirmed' then v_staff_id end,
    case when v_status = 'confirmed' then pg_catalog.now() end
  )
  returning id into v_payment_id;

  update public.orders
  set payment_method = p_payment_method,
      status = case when status = 'pending_confirmation' then 'confirmed' else status end
  where id = p_order_id;

  insert into public.order_history (order_id, from_status, to_status, action, actor_id, note)
  values (
    p_order_id, null, null, 'payment recorded', v_staff_id,
    v_stage || ' ' || p_payment_method || ' ' || v_status
  );

  return jsonb_build_object(
    'payment_id', v_payment_id,
    'stage', v_stage,
    'amount_sen', v_amount,
    'status', v_status,
    'balance_due_sen', v_balance - v_amount
  );
end;
$$;

create or replace function public.verify_payment(p_payment_id bigint)
returns void
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_staff_id uuid := auth.uid();
  v_order_id bigint;
begin
  if v_staff_id is null or not public.is_staff() then
    raise exception 'Only active staff can verify payments.';
  end if;

  update public.payments
  set status = 'confirmed', verified_by = v_staff_id, verified_at = pg_catalog.now()
  where id = p_payment_id and status = 'pending_verification'
  returning order_id into v_order_id;
  if not found then
    raise exception 'Payment not found or already verified.';
  end if;

  insert into public.order_history (order_id, from_status, to_status, action, actor_id, note)
  values (v_order_id, null, null, 'payment verified', v_staff_id, 'payment ' || p_payment_id);
end;
$$;

revoke all on function public.record_payment(bigint, text, text) from public, anon;
revoke all on function public.verify_payment(bigint) from public, anon;
grant execute on function public.record_payment(bigint, text, text) to authenticated;
grant execute on function public.verify_payment(bigint) to authenticated;
