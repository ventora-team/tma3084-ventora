-- Reply templates and categories (FR-20).
-- Active staff can read and use templates. Only owner/admin (public.is_owner()) can edit or delete.
-- New templates default to Unassigned (category_id is null).
-- Deleting a category moves its templates to Unassigned via ON DELETE SET NULL.

create table public.template_categories (
  id         bigint generated always as identity primary key,
  name       text not null unique check (length(trim(name)) between 1 and 60),
  created_at timestamptz not null default now()
);

create table public.reply_templates (
  id          bigint generated always as identity primary key,
  category_id bigint references public.template_categories (id) on delete set null,
  title       text not null check (length(trim(title)) between 1 and 80),
  body        text not null check (length(trim(body)) between 1 and 1000),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

create index reply_templates_category_idx on public.reply_templates (category_id);

alter table public.template_categories enable row level security;
alter table public.reply_templates enable row level security;

-- Active staff (including owner/admin via is_staff()) can read categories and templates.
create policy "staff read template categories" on public.template_categories
  for select to authenticated
  using (public.is_staff());

create policy "owner inserts template categories" on public.template_categories
  for insert to authenticated
  with check (public.is_owner());

create policy "owner updates template categories" on public.template_categories
  for update to authenticated
  using (public.is_owner())
  with check (public.is_owner());

create policy "owner deletes template categories" on public.template_categories
  for delete to authenticated
  using (public.is_owner());

create policy "staff read reply templates" on public.reply_templates
  for select to authenticated
  using (public.is_staff());

create policy "owner inserts reply templates" on public.reply_templates
  for insert to authenticated
  with check (public.is_owner());

create policy "owner updates reply templates" on public.reply_templates
  for update to authenticated
  using (public.is_owner())
  with check (public.is_owner());

create policy "owner deletes reply templates" on public.reply_templates
  for delete to authenticated
  using (public.is_owner());

-- Seed the 3 existing fallback templates in Unassigned (idempotent).
insert into public.reply_templates (category_id, title, body)
select null, v.title, v.body
from (values
  ('General check-in', 'Hi, thank you for messaging Mawar Cake House! Let me check and get back to you shortly.'),
  ('Cake unavailable', 'Sorry, that cake is not available today. Would you like to see what we have instead?'),
  ('Order deposit reminder', 'Thank you for your order. A deposit confirms it, and we will message you when it is ready.')
) as v(title, body)
where not exists (
  select 1 from public.reply_templates rt where rt.body = v.body
);
