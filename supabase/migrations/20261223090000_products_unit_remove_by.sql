-- FR-06: unit of sale and remove-by date for menu products.
-- Stock stays out of this change; FR-07 batches will own it.

alter table public.products
  add column if not exists unit text not null default 'pcs',
  add column if not exists remove_by date;
