-- FR-01: staff must be able to create orders. The 16 Dec remote schema revoked
-- EXECUTE on create_order_with_voucher from authenticated, and no later migration
-- granted it back, so the app got "permission denied for function".
-- Staff-only check is inside the function (is_staff), so granting to authenticated is safe.

grant execute on function public.create_order_with_voucher(
  text, text, text, timestamptz, text, text, jsonb, bigint
) to authenticated;
