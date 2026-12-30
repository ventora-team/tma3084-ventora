# Backend: Supabase

Owner: Nasriq (backend and AI). Covers the tasks from 14 Nov: tables, username login, public QR menu, Gemini test call.

Live project: `mawar-cake-house` (free plan, Singapore), https://pdnhqcjlyszohoxnxzeg.supabase.co , in Nasriq's Supabase organization. All 43 migrations through `20261227100000_batch_restore_fr07.sql` are applied live (including `20261223150000_activity_log_purge_schedule.sql`, `20261226110000`/`120000` FR-16, `20261226150000` Trash purge cron, `20261226160000` FR-09 points per pack, `20261226170000` FR-06 sizes and packs pushed 28 Dec 2026, and `20261227100000` FR-07 batch restore pushed 30 Dec 2026). All five `pg_cron` jobs (`customer-retention`, `points-hold-alerts`, `purge-activity-log`, `purge-communication-trash`, `refresh-alerts`) are active, `ai-reply-draft` v2 is active, and the legacy `gemini-test` function has been deleted. Ask Nasriq or Adam for dashboard access if needed.

## Files

| File | What it does |
|---|---|
| `supabase/migrations/20261114042351_core_tables.sql` | Tables for users (`profiles`), menu (`products`, `product_sizes`), orders (`orders`, `order_items`) and points (`points_ledger`, `points_balance`), with access rules |
| `supabase/migrations/20261114042355_public_menu.sql` | The read-only `public_menu` view for the QR page |
| `supabase/migrations/20261114042448_security_fixes.sql` | Fixes from the Supabase security advisor |
| `supabase/migrations/20261114055735_payment_methods.sql`, `...060134_payment_methods_wireframe.sql` | Payment options follow the wireframe: `cash`, `qr` (covers e-wallets), `card`. Not confirmed with the client yet |
| `supabase/migrations/20261120055354_ai_daily_cap.sql` | Shared daily AI cap: `ai_usage` counter table and `use_ai_quota()` (100 requests a day for the whole shop, SRS AI-10) |
| `supabase/migrations/20261129000000_admin_role.sql` | `admin` role sharing owner-level RLS via `is_owner()`, single-owner index, and role change guard |
| `supabase/migrations/20261129000100_activity_log.sql` | Append-only `activity_log` table (owner-readable) and `log_event()` RPC |
| `supabase/migrations/20261201000000_complaints.sql` | `complaints` table (staff `INSERT`-only RLS; owner/admin `SELECT`/`UPDATE`/`DELETE`) |
| `supabase/migrations/20261222230000_reply_templates.sql` | `template_categories` and `reply_templates` tables (nullable `category_id` = `Unassigned`, `ON DELETE SET NULL`, RLS `is_staff()` read / `is_owner()` write, 3 seeded fallback templates). Merged in PR #70; live 23 Dec |
| `supabase/migrations/20261223120000_enquiries_fr17.sql`, `...26150000_comm_log_trash_purge_schedule.sql` | `enquiries` (`ENQ-YYYY-MM-XXXX`, open/resolved, nullable `order_id`, owner/admin assign & reopen, auto-unassign on deactivate), `communication_log` (staff own / owner & admin all / owner-only 30-day Trash soft-delete), and daily `pg_cron` Trash purge schedule. `20261223120000` merged in PR #73 and live 23 Dec; `20261226150000` merged in PR #93 and live (active `purge-communication-trash` cron) |
| `supabase/migrations/20261223130000_complaints_released_fr_ai_02.sql` | Updates `complaints` (`released` status, nullable `order_id`, staff read own flagged rows) and allows `complaint_release` in `activity_log`. Merged in PR #77; live 23 Dec |
| `supabase/migrations/20261223140000_activity_log_owner_only.sql`, `...23150000_activity_log_purge_schedule.sql` | `is_strict_owner()` activity log read policy, 1-month purge function, and daily `pg_cron` schedule (`FR-12`) |
| `supabase/migrations/20261227100000_batch_restore_fr07.sql` | Adds `early_marked_at`, `early_marked_by`, `early_status` on `inventory_batch`, plus `inventory_batch_guard_early`, `mark_batch_early`, and `restore_batch` (`FR-07`). Merged in PR #105; live 30 Dec |
| `supabase/functions/ai-reply-draft/` | AI reply draft Edge Function (`is_staff`, server-side complaint guard before quota/Gemini unless `released: true`, `use_ai_quota`, `products` + `product_sizes(label)` menu context without prices, `language` `en`/`ms`, financial/phone/self-intro name redaction, distinct error `reason` codes, 7.5 s timeout, key in Supabase secrets; renamed from `gemini-test` in PR #65 and deployed live 23 Dec) |
| `supabase/functions/admin-create-staff/`, `admin-set-active/`, `admin-delete-staff/`, `admin-set-role/`, `admin-reset-password/` | Owner/admin staff account creation, activation/deactivation, role change, temporary password reset, and removal with activity logging |

Money is stored in sen (`6000` = RM 60.00) so totals never round wrong.

## Who can do what

| | Not logged in (QR page) | Staff | Owner |
|---|---|---|---|
| Menu | `public_menu` only, available items, no points | Read, change photo and availability | Everything |
| Orders | No | Read, add, update | Also delete |
| Points | No | Read, add earn or redeem rows | Also delete mistakes |
| Staff accounts | No | Read names | Add, edit, deactivate |
| Enquiries & templates | No | Read/create/resolve own enquiries, read own history, use templates | Assign/reopen enquiries, manage templates & categories, owner-only 30-day Trash |
| Complaints | No | Insert complaints, read own flagged complaints | Read all, mark handled, release to reply flow (logged) |

## Username login (checked against the Supabase docs, 14 Nov)

Supabase Auth has **no username login**. It signs people in with email, phone, social accounts or anonymously. The usual workaround, which we use:

1. Each staff account gets a hidden email made from the username: `siti` becomes `siti@mawarcake.example.com`. `example.com` is reserved, so no real mail can ever go there.
2. The app shows only a username box. Before signing in it does:
   ```dart
   await supabase.auth.signInWithPassword(
     email: '${username.trim().toLowerCase()}@mawarcake.example.com',
     password: password,
   );
   ```
3. A database trigger makes the `profiles` row from the email (or from `username` in the account metadata). Usernames are 3 to 30 characters, lower case letters, numbers and `_`. A second account with the same username is rejected; the staff screen shows that as the duplicate-name warning.
4. **Every new account starts as inactive staff** and can see nothing until it is switched on. The role is never taken from the sign-up details, because whoever signs up types those.

Settings to change in the Supabase dashboard (Authentication):
- Turn **off** "Allow new users to sign up", so only the owner can add staff.
- Turn **off** "Confirm email", since the emails are not real.

Adding staff for Demo 1: Dashboard, Authentication, Add user, email `<username>@mawarcake.example.com`, set a password, tick auto confirm. Then in the SQL editor switch them on (and make the owner an owner once):
```sql
update profiles set active = true where username = '<username>';
update profiles set role = 'owner', active = true where username = '<owner username>';
```

In-app staff creation, activation/deactivation, role changes, and temporary password resets are implemented via the `admin-*` Edge Functions (`FR-11`).

## Public QR menu API

No login. The QR code opens a small web page that calls:

```
GET https://<project-ref>.supabase.co/rest/v1/public_menu?select=*
apikey: <publishable (anon) key>
```

Example answer:
```json
[{ "id": 1, "name": "Chocolate cake", "description": "", "category": "",
   "photo_url": null, "halal": true,
   "sizes": [{ "label": "6 inch", "price_sen": 6000 }, { "label": "8 inch", "price_sen": 8500 }] }]
```

Filter by category: `...public_menu?category=eq.Cakes`. The publishable key is safe to put in the web page; the access rules above stop it from reading anything else.

Logged-out visitors can read only available products and only the columns in the example (no points), and sizes of those products. Checked on the live project 14 Nov: `public_menu` works, while `products?select=points`, `orders` and `profiles` give "permission denied" or an empty list.

The Supabase security advisor still shows two warnings: signed-in users can call `is_owner` and `is_staff`. That is on purpose: the access rules need them, and they only answer yes or no about the caller. Expect the same warning for `use_ai_quota`: the Edge Function calls it with the user's token. Calling it directly only uses up one of the day's requests, and only for active staff.

## Gemini test call

Setup (the owner of the Supabase project does this, the key never goes in the repo or the app):
```
supabase secrets set GEMINI_API_KEY=<your key>
supabase functions deploy ai-reply-draft
```

Deployed on 14 Nov (works without the key, it just answers "GEMINI_API_KEY is not set"). Supabase's own login check also lets the public key through, so the function checks that the caller is an **active staff** account first and answers 401 "Staff login required" otherwise. Checked live: no token and the public key both get 401.

Call it as a signed-in staff member:
```
POST https://<project-ref>.supabase.co/functions/v1/ai-reply-draft
Authorization: Bearer <user's access token>
{"question": "Do you have pandan cake on Saturday?", "language": "en"}
```
`language` accepts `"en"` (default, polite English) or `"ms"` (polite Bahasa Melayu). Before calling Gemini, `stripSensitiveData()` redacts financial numbers (`[amount]`), Malaysian mobile and landline phone numbers (`[phone]`), and self-introduced customer names (`[name]`) on both client (`lib/features/ai/data/ai_service.dart`) and server (`supabase/functions/ai-reply-draft/index.ts`).

Answer: `{"question": "...", "draft": "..."}`. Error responses include a machine-readable `reason` so the app shows a clear message and falls back to the reply templates (FR-AI-01, FR-20):
- `401` `"reason": "unauthorized"` (missing/invalid/inactive staff token)
- `422` `"reason": "complaint"` (complaint keywords detected before quota/Gemini call, unless `released: true`)
- `502` `"reason": "daily_limit"` (shop's 100 drafts/day cap reached)
- `502` `"reason": "timeout"` (Gemini exceeded 7.5 s server timeout)
- `502` / `503` `"reason": "unavailable"` (quota check error, Gemini outage/empty response, or auth check error)

**Daily cap:** the whole shop shares 100 AI requests a day (SRS Table 11, AI-10), well under Gemini's free tier. Before calling Gemini the function asks the database `use_ai_quota()`, which adds one to today's count and says no once 100 are used. Then the answer is 502 with `"reason": "daily_limit"`, so the app can show the templates. "Today" is shop time (Kuching, UTC+8): the count starts again at midnight. If the count cannot be checked, the function also sends staff to the templates instead of calling Gemini. To change the number, edit `100` in a new migration that replaces `use_ai_quota()`. Today's count: `select * from ai_usage order by day desc;` in the SQL editor.

Browser calls (the Flutter web build) work too: the function answers the browser's OPTIONS pre-check and sends CORS headers. Any site may call it, which is safe because every POST still needs an active staff member's own login token. Current `ai-reply-draft` includes the daily cap, CORS, server-side complaint rejection (with `released: true` bypass for Owner/Admin-released messages), menu availability context (`products` + `product_sizes(label)` without prices, or `body.menu` fallback), `stripSensitiveData()` redaction, and a 7.5 s Gemini timeout (10 s app timeout per NFR-01).

It uses the fixed model `gemini-3.5-flash-lite` (about 1.5 s per reply). Do not use `gemini-flash-latest`: on 17 Nov it moved to a newer, slower model that hung for free-tier keys. Time limits: 3 s for staff/quota checks, 2 s for menu lookup, 7.5 s for Gemini, after which the app gets the "use a template reply" answer.

## How this was tested

- `deno test --allow-env --allow-net supabase/functions` across `ai-reply-draft` (17), `admin-create-staff` (6), `admin-set-active` (6), `admin-reset-password` (4), and `admin-set-role` (4): 37 tests (`admin-delete-staff` has no `index_test.ts`).
- `flutter test --no-pub test/features/ai/ai_service_test.dart test/features/templates/reply_templates_test.dart test/features/enquiries/enquiry_test.dart test/features/complaints/complaint_box_test.dart` (plus full suite in `docs/LOGTEST.md`).
- Daily cap (18 Nov): all migrations run in PGlite with Supabase's default table rights, checking: requests 1 to 100 pass and 101 is refused, the count stops at 100, a new day starts again, inactive accounts are refused without using the count, the public key cannot call it, and signed-in users can neither read nor reset the counter.
- The migrations were run in an in-memory Postgres (PGlite) with a stand-in for Supabase's `auth` schema, checking: the trigger makes profiles, duplicate usernames fail, not-logged-in users see only `public_menu`, staff add orders but cannot delete them or change points, expired points do not count, staff cannot make themselves owner.
- On the live project: the security advisor (only the two intended warnings left) and the public menu calls above. Tested live on 14 Nov and 20 Nov (pre-rename `gemini-test`), 26 Dec (`ai-reply-draft`), and 28 Dec (`ai-reply-draft` v2, `20/20` drafts, `1.23-5.36 s`, avg `2.39 s`): username login and real Gemini drafts.

## Follow-ups

- Implement 12-month `communication_log` archiving and 3-month WhatsApp status purge (`FR-17`) once the retention schedule is finalized.
- Add `sold_out` handling to `public_menu` once Mawar signs off (`FR-08` PR #100 currently falls back without `sold_out`, dropping `display_unit`).
