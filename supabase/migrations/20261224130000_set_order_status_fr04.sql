-- FR-04 (SRS v1.0 section 3.5): order status changes, enforced in the database.
-- Allowed path: Pending Confirmation -> Confirmed -> Preparing -> Ready -> Completed.
-- Confirmed needs a deposit recorded. Completed needs the balance fully paid.
-- Completed can be reopened to Ready only.
-- Cancel from any status except Completed: a reason is required. The deposit is forfeited.
--   A fully paid order can only be cancelled by the Owner (the Owner decides the money outcome).
-- Reopen a Cancelled order: back to Confirmed if a deposit was recorded, otherwise Pending Confirmation.
--   Forfeited deposits return to Confirmed.
-- Not included yet: points reversal and voucher release (FR-09, FR-10), pickup-change logging.

create or replace function public.set_order_status(
  p_order_id  bigint,
  p_to_status text,
  p_note      text default ''
)
returns text
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_staff_id    uuid := auth.uid();
  v_from        text;
  v_grand       integer;
  v_paid        integer;
  v_deposit_sen integer;
  v_has_deposit boolean;
  v_new         text;
begin
  if v_staff_id is null or not public.is_staff() then
    raise exception 'Only active staff can change order status.';
  end if;

  select status, grand_total_sen into v_from, v_grand
  from public.orders where id = p_order_id for update;
  if not found then
    raise exception 'Order not found.';
  end if;

  select coalesce(sum(amount_sen), 0) into v_paid
  from public.payments where order_id = p_order_id and status = 'confirmed';

  select coalesce(sum(amount_sen), 0),
         exists (
           select 1 from public.payments
           where order_id = p_order_id and payment_stage = 'deposit'
             and status in ('confirmed', 'pending_verification', 'forfeited')
         )
    into v_deposit_sen, v_has_deposit
  from public.payments
  where order_id = p_order_id and payment_stage = 'deposit';

  if p_to_status = 'cancelled' then
    if v_from = 'completed' then
      raise exception 'Reopen a completed order before cancelling it.';
    end if;
    if v_from = 'cancelled' then
      raise exception 'This order is already cancelled.';
    end if;
    if btrim(coalesce(p_note, '')) = '' then
      raise exception 'A reason is needed to cancel an order.';
    end if;
    if v_paid >= v_grand and not public.is_owner() then
      raise exception 'Only the Owner can cancel a fully paid order.';
    end if;

    -- Deposit: confirmed money is forfeited; a deposit not yet verified is voided.
    update public.payments
    set status = case when status = 'confirmed' then 'forfeited' else 'voided' end
    where order_id = p_order_id and payment_stage = 'deposit'
      and status in ('confirmed', 'pending_verification');

    update public.orders set status = 'cancelled' where id = p_order_id;
    v_new := 'cancelled';

  elsif v_from = 'cancelled' then
    -- Reopen: restore forfeited deposits and go back to the status the deposit allows.
    update public.payments set status = 'confirmed'
    where order_id = p_order_id and payment_stage = 'deposit' and status = 'forfeited';

    v_new := case when v_has_deposit then 'confirmed' else 'pending_confirmation' end;
    update public.orders set status = v_new where id = p_order_id;

  else
    if not (
      (v_from, p_to_status) in (
        ('pending_confirmation', 'confirmed'),
        ('confirmed', 'preparing'),
        ('preparing', 'ready'),
        ('ready', 'completed'),
        ('completed', 'ready')
      )
    ) then
      raise exception 'Cannot move an order from % to %.', v_from, p_to_status;
    end if;
    if p_to_status = 'confirmed' and not v_has_deposit then
      raise exception 'Record the deposit before confirming the order.';
    end if;
    if p_to_status = 'completed' and v_paid < v_grand then
      raise exception 'The balance must be paid before the order can be completed.';
    end if;

    update public.orders set status = p_to_status where id = p_order_id;
    v_new := p_to_status;
  end if;

  insert into public.order_history (order_id, from_status, to_status, action, actor_id, note)
  values (p_order_id, v_from, v_new, 'status change', v_staff_id, coalesce(p_note, ''));

  return v_new;
end;
$$;

revoke all on function public.set_order_status(bigint, text, text) from public, anon;
grant execute on function public.set_order_status(bigint, text, text) to authenticated;
