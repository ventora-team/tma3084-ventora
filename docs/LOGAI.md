# AI Usage Log (LOGAI)

One entry per significant AI-assisted piece of work, using the fields from section 4.2 of the assessment guidelines. Add new entries at the bottom with the next ID (AI-002, AI-003, ...).

---

## AI-001

- **Date:** 14 Nov 2026
- **Owner:** Nasriq (Backend and AI)
- **Target Feature / Module:** Supabase backend: tables and access rules (`supabase/migrations/`), public QR menu view, username login, `gemini-test` Edge Function (FR-AI-01 base)
- **AI Tool & Model Used:** Claude Code, model Claude Opus 5.5
- **Specification / Prompt Provided:** Adam's task list of 14 Nov for Nasriq (Supabase tables for menu, orders, points and users; confirm username login; public read-only menu API for QR; one Gemini test call through an Edge Function with the key in server secrets), the client meeting 2 minutes (points per product with owner-set expiry, staff and owner photos, 7 staff, no email login), and issue #11 (FR-AI-01, template fallback when AI is down).
- **AI Output Summary:** Three SQL migrations (profiles, products, product sizes, orders, order items, points ledger and balance view, row level security, `public_menu` view, security fixes); a Deno Edge Function that checks the caller is active staff and asks Gemini for a reply draft, falling back to "use a template reply" on error or timeout; Deno unit tests; `docs/BACKEND_SUPABASE.md`.
- **Human Refinement & Debugging:**
  - Problems found during review and testing and fixed before merge: the first trigger let anyone who signs up choose the owner role (now every new account is inactive staff); a column-permission approach blocked the owner too (replaced by a trigger); the Supabase security advisor flagged the public menu view and callable helper functions (fixed in the third migration); Supabase's built-in login check also accepts the public key, so the function now checks for active staff itself.
  - Live test by Nasriq with a PowerShell test script (own account and password): username login worked; the Gemini call first hung (504, then 20 s timeout). Logs and a network probe showed Supabase reached Google in about 20 ms, so the cause was the model's "thinking" step; turned it off and added time limits. Retested: real draft returned.
  - Username login: checked in the Supabase docs that Supabase Auth has no username sign-in; chose to map usernames to hidden `@mawarcake.example.com` emails.
- **Verification & GitHub PR Link:**
  - `deno test --allow-env` in `supabase/functions/gemini-test`: 7 passed.
  - Migrations run in an in-memory Postgres (PGlite) with a stand-in auth schema: 16 access checks passed.
  - Live project checks: public menu readable without login; orders, profiles and points column denied; advisor shows only 2 intended warnings.
  - LOGTEST entries: to be added when the LOGTEST file is merged.
  - PR: https://github.com/ventora-team/tma3084-ventora/pull/18 (reviewer: Zulirfan)

---

## AI-002

- **Date:** 18 Nov 2026
- **Owner:** Nasriq (Backend and AI)
- **Target Feature / Module:** Shared daily AI cap for the `gemini-test` Edge Function (FR-AI-01, SRS Table 11 AI-10)
- **AI Tool & Model Used:** Claude Code, model Claude Opus 5.5
- **Specification / Prompt Provided:** "add the daily cap to the edge function", after the team set AI-10 to 100 requests a day for the whole shop (one cap shared by the business, as in issue #11 and the proposal's Table 6).
- **AI Output Summary:** A migration with an `ai_usage` counter table (one row per day, no direct access) and a `use_ai_quota()` database function that counts one request and refuses after 100 a day in shop time (Kuching); the Edge Function checks it before calling Gemini and answers "use a template reply" with `reason: "daily_limit"` when the cap is used up or cannot be checked; two new Deno tests; doc update in `docs/BACKEND_SUPABASE.md`.
- **Human Refinement & Debugging:**
  - Cap kept inside the database function, not passed in by the caller, so nobody can raise it from the app.
  - Count and check happen in one SQL statement, so two staff asking at once cannot both take the last request.
  - First PGlite run failed with "permission denied for table ai_usage": the test setup lacked Supabase's default table rights, not a fault in the migration. Added them and reran.
- **Verification & GitHub PR Link:**
  - `deno test --allow-env` in `supabase/functions/gemini-test`: 11 passed.
  - All migrations run in PGlite: requests 1 to 100 pass, 101 refused, count stays 100, new day starts again, inactive account refused without using the count, public key refused, users cannot read or reset the counter.
  - Live project: not applied or deployed yet.
  - PR: https://github.com/ventora-team/tma3084-ventora/pull/20 (reviewer: Zulirfan)

---

## AI-003

- **Date:** 19 Nov 2026
- **Owner:** Nasriq (Backend and AI)
- **Target Feature / Module:** First Flutter project and the Demo 1 screens for FR-AI-01 (reply drafts) and FR-AI-02 (complaint hand-over): `lib/`, `test/`
- **AI Tool & Model Used:** Claude Code, model Claude Opus 5.5
- **Specification / Prompt Provided:** Adam's Demo 1 split (Nasriq: "Reply draft and complaint hand-over", FR-AI-01 and FR-AI-02), the lecturer's rule that the Flutter app must partly run, and the agreed SRS wording: staff edit and approve every draft, complaints get no AI reply and go to the owner's Complaints page (New or Handled), staff can flag by hand or release a wrongly flagged message back to the reply flow, templates when the AI is down or the 100-a-day cap is used up.
- **AI Output Summary:** `flutter create` at the repo root (Android, Windows and web); CORS headers in the `gemini-test` Edge Function so the web build can call it, with one more Deno test; staff login by username (hidden email, as in `docs/BACKEND_SUPABASE.md`); Reply screen that calls the `gemini-test` Edge Function, shows an editable draft and copies it on approval, or shows template replies when the AI is unavailable; complaint check (English and Malay keywords) that skips the AI; Complaints screen with New and Handled, "Mark handled" and "Release to reply flow"; 7 tests.
- **Human Refinement & Debugging:**
  - Complaints are kept in memory for Demo 1 (marked as a shortcut in the code); the complaints table comes with the full FR-AI-02.
  - A released message is not flagged again, so staff are not stuck in a loop.
  - Two tests first failed: the buttons sat below the small test screen, and the clipboard call never finished without a fake clipboard. Fixed in the tests, not the app.
  - CI on Flutter 3.50 failed twice: `flutter analyze` flagged the deprecated `package:flutter/material.dart` (switched to `material_ui`), then the coverage step stopped because lcov now treats a filter that matches no files (`*.g.dart`) as an error (added `--ignore-errors unused` in `ci.yml`).
- **Verification & GitHub PR Link:**
  - `dart format`, `flutter analyze` (no issues), `flutter test --coverage`: 7 passed, 91% line coverage on the tested files.
  - `deno test --allow-env` in `supabase/functions/gemini-test`: 10 passed; the live function answered the browser pre-check with 405 before the change. Deployed 19 Nov (version 8): pre-check 200 with CORS headers, public key and no login still 401.
  - Web build served locally: login screen and its empty-field check work in the browser. Signed-in run with the live AI (20 Nov, Nasriq): real draft returned.
  - PR: https://github.com/ventora-team/tma3084-ventora/pull/21


## AI-004

- **Date:** 29 Nov 2026
- **Owner:** Adam Zackery (Team Leader)
- **Target Feature / Module:** Project structure (`lib/` restructure into `app/`, `core/`, `features/`), order deposit and allergy rules, and the split of login, reply and complaint pages out of `router.dart` (SRS Section 3.1 and FR-03, FR-05, FR-11)
- **AI Tool & Model Used:** Claude (chat assistant)
- **Specification / Prompt Provided:** Asked how to restructure the Flutter `lib/` folder into feature folders, how to move files safely with Git on Windows, how to split `router.dart`, how to fix analyzer, format and coverage errors in CI, and how to extract the deposit and allergy rules into a testable file.
- **AI Output Summary:** A proposed folder layout; PowerShell and Git commands for moving files; code for `order_rules.dart` and its unit tests; widget test drafts for the order form; import fixes after the split; a PR description and template answers.
- **Human Refinement & Debugging:**
  - Ran every command myself and pasted the output back when something failed (a PowerShell parse error, a wrong `Select-String` flag, and a wrong branch name). Each fix was checked against the real output.
  - Corrected a first test that used a positional field index, which failed; changed it to a label-based finder.
  - Checked `pubspec.yaml` before accepting the analyzer's advice on the `material_ui` import.
  - Kept `LoginScreen` (wireframe) and did not delete it, because it is a team decision.
- **Verification & GitHub PR Link:**
  - `dart format --output=none --set-exit-if-changed .`: 0 changes.
  - `flutter analyze`: no issues.
  - `flutter test`: 16 passed, 1 skipped (release-to-reply, pending a team decision).
  - CI on the refactor PR: format, analyze, tests and coverage passed.
  - PR: [https://github.com/ventora-team/tma3084-ventora/pull/29] (reviewer: `<teammate name>`)

## AI-005

- **Date:** 29 Nov 2026
- **Owner:** Adam Zackery (Team Leader)
- **Target Feature / Module:** Supabase migration history (`supabase/migrations/`) and the admin role (FR-11, SRS Section 3.2.5)
- **AI Tool & Model Used:** Claude (chat assistant)
- **Specification / Prompt Provided:** Asked how to resolve a Supabase CLI error ("Remote migration versions not found in local migrations directory"), how to check which migrations the team database had applied, how to rename the local migration files to match, and how to write a migration that adds an admin role with owner-only role changes and one owner.
- **AI Output Summary:** An explanation of the CLI error; PowerShell commands to list migration history and rename six files; a draft migration (`admin_role`) that allows the admin role value, makes `is_owner()` accept admin, blocks non-owners from changing roles, and keeps one owner; a SQL check of the constraint.
- **Human Refinement & Debugging:**
  - Did not run the suggested `migration repair` or `db pull` commands, because they change shared state. Checked the history with the team first.
  - Found an early SQL run had gone to the test project, not the team project, and stopped; the team project was checked by its reference ID before any push.
  - Corrected the AI's assumption that several owners were allowed: the owner confirmed one owner, and the migration was changed to match.
  - Ran a dry run before every push and checked the output.
- **Verification & GitHub PR Link:**
  - `supabase db push --remote --dry-run` after the rename: "Remote database is up to date."
  - Migration `admin_role`: applied to the team project; constraint checked (owner, admin, staff).
  - PR for the rename: #33. PR for the admin role: #34.
  - Reviewer: <teammate name>

## AI-006

- **Date:** 29 Nov 2026
- **Owner:** Adam Zackery (Team Leader)
- **Target Feature / Module:** Activity log (FR-12, SRS Section 3.2.5): `supabase/migrations/20261129000100_activity_log.sql`
- **AI Tool & Model Used:** Claude (chat assistant)
- **Specification / Prompt Provided:** Asked how to create an owner-only activity log table with a single function for recording events, so the app cannot edit history (NFR-11), using the allowed event types from the SRS.
- **AI Output Summary:** A migration with an `activity_log` table, a check on the allowed event types, row-level security for owner-only reads, revoked direct writes, and a `log_event()` function that records the signed-in user's own action; the matching grants.
- **Human Refinement & Debugging:**
  - Checked the migration for the six expected statements (table, policy, two revokes, function, grant) before opening the PR.
  - Caught a commit that reported an empty file; confirmed the file had 31 lines before pushing.
  - Ran the dry run against the team project; it listed only this migration.
  - Did not apply it until the PR was reviewed and approved.
- **Verification & GitHub PR Link:**
  - Dry run: lists only `20261129000100_activity_log.sql`.
  - Migration applied: <pending until merged>
  - PR: <https://github.com/ventora-team/tma3084-ventora/pull/36>
  - Reviewer: <teammate name>

## AI-007

- **Date:** 30 Nov 2026
- **Owner:** Adam Zackery (Team Leader)
- **Target Feature / Module:** Owner-only staff server functions (FR-11, SRS Section 3.2.5): `supabase/functions/admin-set-active/`, `supabase/functions/admin-create-staff/`, `supabase/functions/_shared/owner.ts`
- **AI Tool & Model Used:** Claude (chat assistant)
- **Specification / Prompt Provided:** Asked how to write two owner-only Supabase Edge Functions that deactivate or reactivate a staff account and create a staff account with the owner's password, using the caller's own token for the owner check, the service key for the writes, and the activity log for every change.
- **AI Output Summary:** Draft functions following the existing gemini-test pattern (CORS, POST-only, database check before any work); a shared helper for the owner check and the caller id; unit tests for the refusal paths, the owner-deactivation block and the username and password rules; a rollback when the log write fails.
- **Human Refinement & Debugging:**
  - Caught a logging error in the first draft: the `log_event` call used the service key, where `auth.uid()` is null, so the log would have failed. Changed the functions to write to `activity_log` directly with the service key, and kept the table append-only for everyone else.
  - Removed two empty placeholder functions that had been committed by mistake, before the PR was opened.
  - Ran `deno test` for both functions (5 and 6 passed) after installing Deno.
  - Kept the owner's own account from being deactivated, as the team agreed.
- **Verification & GitHub PR Link:**
  - `deno test --allow-env`: 11 passed (5 set-active, 6 create-staff).
  - Live project: not yet tested; manual checks listed in the PR (create, deactivate, owner refusal, deactivated sign-in refused).
  - Not deployed yet. Deploy after approval.
  - PR: <[https://github.com/ventora-team/tma3084-ventora/pull/37]>
  - Reviewer: <teammate name>

## AI-008

- **Date:** 1 Dec 2026
- **Owner:** Nasriq (Backend and AI)
- **Target Feature / Module:** Persistent complaints storage, network Retry on handover, and owner complaints list details (FR-AI-02, Issue #12): `supabase/migrations/20261201000000_complaints.sql`, `lib/features/complaints/`, `lib/features/ai/presentation/reply_page.dart`, `lib/main.dart`, `lib/app/router.dart`
- **AI Tool & Model Used:** Antigravity, Gemini
- **Specification / Prompt Provided:** Continue Nasriq's assigned part with FR-AI-02 persistence: replace the in-memory Demo 1 complaint list with a Supabase `complaints` table and RLS (staff can insert new complaints only; only owner/admin can read, update, or release), show who flagged each complaint (AI or staff name), flagged time, status (`New` / `Handled`), handled time, filters, and keep the customer message on screen with a `Retry` button when saving fails instead of falling back to an AI draft.
- **AI Output Summary:** SQL migration `20261201000000_complaints.sql` with `complaints` table and RLS policies; `ComplaintStore` interface with `MemoryComplaintStore` and `SupabaseComplaintStore`; updated `ComplaintBox` async operations (`load`, `add`, `markHandled`, `release`); updated `ReplyPage` complaint error + `Retry` state; updated `ComplaintsPage` with `All`/`New`/`Handled` filters, timestamps, staff/AI flagger label, `handled_at`, and load/update error handling; unit and widget tests in `test/widget_test.dart`.
- **Human Refinement & Debugging:**
  - Removed `.select()` after `.insert()` in `SupabaseComplaintStore.add` so staff `INSERT`-only RLS does not fail trying to read back the inserted row.
  - Added named foreign-key constraints (`complaints_flagged_by_fkey`, `complaints_handled_by_fkey`) so PostgREST joins to `profiles` resolve unambiguously.
  - Updated existing widget test assertions to match the new `Flagged by AI` label and async `markHandled` completion.
- **Verification & GitHub PR Link:**
  - `dart format --output=none --set-exit-if-changed .`, `flutter analyze`, and `flutter test` passed on branch `feature/FR-AI-02-complaints`.
  - PR: https://github.com/ventora-team/tma3084-ventora/pull/40 (reviewer: `TheCruelz`)

## AI-009

- **Date:** 1 Dec 2026
- **Owner:** Nasriq (Backend and AI)
- **Target Feature / Module:** FR-AI-01 full flow: menu/availability context, financial number redaction, 10 s timeout, and `ai_approval` logging (`supabase/functions/gemini-test/`, `lib/features/ai/`, `lib/app/router.dart`, `lib/main.dart`)
- **AI Tool & Model Used:** Antigravity, Gemini
- **Specification / Prompt Provided:** Finish FR-AI-01 (Issue #11) acceptance criteria: include current available/sold-out menu items in the Gemini prompt without prices, strip financial numbers (currency amounts, deposits, payments, balances) before sending to AI, enforce a 10-second timeout budget (NFR-01), and record `ai_approval` events via `log_event()` when staff tap "Approve and copy".
- **AI Output Summary:** Added `stripFinancialNumbers` and `formatMenuContext` plus Supabase `products` fetch (and sanitized `body.menu` fallback) and 7.5 s Gemini timeout in `gemini-test/index.ts`; added client-side `stripFinancialNumbers`, `MenuRepository` availability payload (no prices), 10 s timeout, and `logAiApproval()` in `ai_service.dart`; wired `onApproved` / `onAiApproved` in `ReplyPage`, `HomePage`, and `main.dart`; added Deno and Flutter tests.
- **Human Refinement & Debugging:**
  - Read `products` from Supabase first and fall back to `MenuRepository` names/availability only if `products` is empty, so local menu availability toggles work while `MenuScreen` is still in-memory.
  - Made `logAiApproval()` best-effort so clipboard copy always succeeds even on a slow or offline network.
- **Verification & GitHub PR Link:**
  - `deno test --allow-env supabase/functions/gemini-test`, `dart format --output=none --set-exit-if-changed .`, `flutter analyze`, and `flutter test` passed on branch `feature/FR-AI-01-full-flow`.
  - PR: https://github.com/ventora-team/tma3084-ventora/pull/41 (reviewer: `TheCruelz`)

---

## AI-010

- **Date:** 8 Dec 2026
- **Owner:** Nasriq (Backend and AI)
- **Target Feature / Module:** M3/M4 test suite expansion, test/defect logs, and user manual draft (`test/features/ai/ai_service_test.dart`, `test/features/complaints/complaint_box_test.dart`, `test/widget_test.dart`, `docs/LOGTEST.md`, `docs/LOGD.md`, `docs/USER_MANUAL.md`)
- **AI Tool & Model Used:** Antigravity, Gemini
- **Specification / Prompt Provided:** Fast-track Nasriq's M3 and M4 deliverables on a clean branch off `develop`: expand Flutter tests past the 50-test / 60%-coverage course threshold, populate `docs/LOGTEST.md` and `docs/LOGD.md` with verified tests and resolved defects, and draft `docs/USER_MANUAL.md` for `v1.0.0`.
- **AI Output Summary:** Added 15 new unit and widget tests (`ai_service_test.dart`, `complaint_box_test.dart`, and 3 `widget_test.dart` cases covering blank input, daily limit fallback, `Handled` filter, owner release snackbar, and sign-out callback); populated `docs/LOGTEST.md` (`TC-NAS-01`..`04`) and `docs/LOGD.md` (`DEF-001`..`006`); drafted `docs/USER_MANUAL.md`.
- **Human Refinement & Debugging:**
  - Kept the existing skipped `release to reply` test untouched after verifying `router.dart` only renders `Reply` on staff tabs and `Complaints` on owner/admin tabs, testing the live owner snackbar (`Reply is a staff tab.`) instead.
  - Only marked executed local/live tests as `Pass` in `docs/LOGTEST.md`; left the 20-question `test-ai-quality.ps1` and live authenticated RLS tests as `Not Run`.
- **Verification & GitHub PR Link:**
  - `deno test --allow-env` across `gemini-test`, `admin-create-staff`, and `admin-set-active`: 26 passed (14 + 6 + 6).
  - `dart format --output=none --set-exit-if-changed .`, `flutter analyze`, and `flutter test --coverage`: 0 format/analyze issues, 53 passed, 1 skipped, 72.85% line coverage (`864/1186` lines).
  - PR: https://github.com/ventora-team/tma3084-ventora/pull/44 (merged `83826a1`, reviewed by `TheCruelz`)

---

## AI-011

- **Date:** 9 Dec 2026
- **Owner:** Adam Zackery (Team Leader)
- **Target Feature / Module:** Staff & Roles screen restyle, owner-only account removal, Activity Log screen, and admin tab layout (FR-11, FR-12, SRS Section 3.2.5): `lib/features/admin/presentation/staff_roles_page.dart`, `lib/features/admin/presentation/admin_page.dart`, `lib/features/admin/presentation/activity_log_page.dart`, `supabase/functions/admin-delete-staff/index.ts`, `.gitignore`
- **AI Tool & Model Used:** Claude (chat assistant)
- **Specification / Prompt Provided:** Asked for a Flutter staff list that shows each name with role and activate/deactivate controls, matching a team mockup; an owner-only remove that deletes the login account through an Edge Function; a read-only Activity Log screen; a phone layout for the Admin tab with the portal header and section tabs; and step-by-step Git commands to commit, push and open a pull request against `develop`.
- **AI Output Summary:** Full rewrites of the staff page and Admin page; a new Activity Log page that reads the latest 100 `activity_log` rows; a new `admin-delete-staff` Edge Function (owner only, blocks removing the owner or yourself, deletes the auth user first, then writes the log); a `.gitignore` line for `supabase/.temp/`; a PR description and checklist wording.
- **Human Refinement & Debugging:**
  - Build failed twice from pasted partial edits (a leftover block after the new method, then an unmatched bracket). Replaced the whole file each time instead of patching it.
  - The staff names did not show on the phone. Diagnosed as the name being squeezed by the row's buttons; moved the controls to a second line.
  - The restyle broke three widget tests: the registration fields were moved above reset password, so the tests' position-based finders hit the wrong fields, and the heading text changed casing. Restored the original section order and heading text rather than editing the tests.
  - Fixed a CI lint failure (`unnecessary_underscores`) in the Activity Log page.
  - Checked the `pubspec.lock` diff before committing: only transitive package versions changed (`listen`, `meta`, `test_api`), so it was left out.
  - Corrected an AI suggestion to use `echo` for `.gitignore`, which can write UTF-16 in Windows PowerShell; used `Add-Content -Encoding utf8` instead.
  - Checked the staged file list before committing: no Windows generated files and no `supabase/.temp/`.
  - Checked the branch history and recent PRs before choosing the base branch; the branch was cut from `develop`, so the PR targets `develop`, not `main`.
- **Verification & GitHub PR Link:**
  - `supabase functions deploy admin-delete-staff` to the team project: deployed.
  - Android emulator (`emulator-5556`): staff names and controls display correctly after the layout fix.
  - Owner remove of `testuser2`: successful.
  - Activity Log screen shows the removal entry: done.
  - `dart format --output=none --set-exit-if-changed lib test`: 0 changed (29 files).
  - `flutter analyze`: no issues.
  - `flutter test`: 38 passed, 1 skipped (release-to-reply, pending team decision).
  - `flutter test test/features/admin/staff_roles_page_test.dart`: all passed.
  - PR: https://github.com/ventora-team/tma3084-ventora/pull/47
  - Reviewer: Boci0 (requested)

---

## AI-012

- **Date:** 9 Dec 2026
- **Owner:** Nasriq (Backend and AI)
- **Target Feature / Module:** Release APK `INTERNET` permission, `SUS-T01` accessibility fixes (`WCAG 2.2 AA`, `200%` text scaling, tooltip labels), and M3 docs sync (`android/app/src/main/AndroidManifest.xml`, `lib/core/theme/theme.dart`, `lib/features/auth/presentation/login_screen.dart`, `lib/features/orders/presentation/order_list_screen.dart`, `lib/features/menu/presentation/menu_screen.dart`, `lib/features/ai/presentation/reply_page.dart`, `test/features/accessibility_test.dart`, `docs/`)
- **AI Tool & Model Used:** Antigravity, Gemini
- **Specification / Prompt Provided:** Fix release APK network login failure (`INTERNET` permission), fix all `SUS-T01` contrast/label/`200%` text-scale overflow failures with regression tests, and update `LOGTEST.md`, `LOGD.md`, `LOGAI.md`, and `BACKEND_SUPABASE.md` to match merged `develop`.
- **AI Output Summary:** Added `android.permission.INTERNET` to main `AndroidManifest.xml` (PR #45); added accessible `kOnPink` and `#6B5F5B` hint colors, password visibility tooltip, and `200%`-scale scroll/wrapping layouts plus `accessibility_test.dart` (PR #46); synced M3 test, defect, and backend docs.
- **Human Refinement & Debugging:**
  - Verified live release APK login, `0.038 MB` 10-min session data, `251 ms` cold start, and offline `Retry` on `vivo V2507A` (Android 16) before logging results.
  - Checked contrast ratios (`5.46:1` button, `5.38:1` hint) and `360x780` `200%`-scale layout on all 5 primary screens.
- **Verification & GitHub PR Link:**
  - `dart format --output=none --set-exit-if-changed .`, `flutter analyze --no-pub`, `flutter test --no-pub --coverage` (`56` passed, `1` skipped, `75.19%` line coverage `909/1209`), and `deno test` (`26` passed) green on `develop` (`c78be7f`).
  - PRs: https://github.com/ventora-team/tma3084-ventora/pull/45 (`1cb7a57`), https://github.com/ventora-team/tma3084-ventora/pull/46 (`c78be7f`), reviewed by `TheCruelz`; docs sync in PR #48.

---

## AI-013

- **Date:** 10 Dec 2026
- **Owner:** Adam Zackery (Team Leader)
- **Target Feature / Module:** Wide-screen navigation (900px and wider): `lib/app/router.dart`, `lib/features/admin/presentation/admin_page.dart`
- **AI Tool & Model Used:** Claude (chat assistant)
- **Specification / Prompt Provided:** Asked for a left sidebar on Windows that matches the team's mockup, with the owner's 5 items and Admin's 4 sections underneath, staff's 6 flat items, and the phone layout unchanged.
- **AI Output Summary:** Replaced `router.dart` and `admin_page.dart` in full. The sidebar is built from the same role list as the bottom bar. Admin's section state moved from `AdminPage` to `HomePage`, and the old duplicate sidebar in `AdminPage` was removed.
- **Human Refinement & Debugging:**
  - Commit for the sidebar landed on the FR-12 branch by mistake. Moved it to a new branch cut from `develop` using a separate worktree, and reset FR-12 to its pushed state.
  - [Add any build or layout errors you hit and how you fixed them, or delete this bullet.]
- **Verification & GitHub PR Link:**
  - [`dart format lib test`: result]
  - [`flutter analyze`:No issues found! ]
  - [`flutter run -d windows`: owner shows 5 items, Admin expands to 4; staff shows 6 flat items. Confirm each one you actually tested.]
  - [Window resized below 900px: bottom bar and Admin chips return. Only tick if tested.]
  - PR: https://github.com/ventora-team/tma3084-ventora/pull/50
  - Reviewer: Boci0 (requested)

## AI-014

- **Date:** 11 Dec 2026
- **Owner:** Adam Zackery (Team Leader)
- **Target Feature / Module:** Staff role change (FR-11): `supabase/functions/admin-set-role/index.ts`
- **AI Tool & Model Used:** Claude (chat assistant)
- **Specification / Prompt Provided:** Owner-only Edge Function that changes a staff account to admin or back to staff, blocks changes to the owner account and the owner's own role, and writes an activity log entry with both names.
- **AI Output Summary:** One new function. It changes the role with the owner's token so the database rules apply, writes the activity log with the service key, and reverts the role if the log write fails.
- **Human Refinement & Debugging:**
  - Rebuilt the PR branch from the FR-11 commit after the inventory commit was added to it by mistake.
- **Verification & GitHub PR Link:**
  - CI checks passed on PR #51.
  - Deployed to team project: yes
  - Emulator test as owner: works
  - PR: https://github.com/ventora-team/tma3084-ventora/pull/51
  - Reviewer: boci

## AI-015

- **Date:** 12 Dec 2026
- **Owner:** Adam Zackery (Team Leader)
- **Target Feature / Module:** Inventory (FR-07): `lib/features/inventory/` (domain and presentation), `lib/features/admin/presentation/admin_page.dart`, `lib/app/router.dart`, `lib/features/menu/data/menu_repository.dart`, `lib/features/menu/presentation/menu_item_form_screen.dart`, `supabase/migrations/20261212000000_inventory_batches.sql`, `supabase/migrations/20261212010000_inventory_units.sql`
- **AI Tool & Model Used:** Claude 
- **Specification / Prompt Provided:** Build FR-07 from SRS v0.1 and client decision C3: batches per product (received date, replace-by date, quantity), stock as the sum of live, unexpired batches, sold out at zero, soft-delete for Remove batch. Add a units list (kg, pcs) that owner, admin and staff can add to and remove from. Build one Inventory screen used by owner (Admin tab) and staff (bottom bar), with only navigation different.
- **AI Output Summary:** Two migrations: units table with kg and pcs, a unit foreign key on products, and an `inventory_batch` table with a `product_stock` view and RLS for active owner, admin and staff. Dart code: in-memory inventory and unit repositories, the Inventory page with filters, expandable product cards, batch add and remove, and a sold-out section, a Manage units dialog, and a unit dropdown on the menu item form. Data is in memory until the Supabase wiring PR.
- **Human Refinement & Debugging:**
  - First migration draft used `uuid` for `product_id`. The database rejected it (42804) because `products.id` is `bigint`. Changed to `bigint`, and added the `active = true` check after checking the `profiles` columns.
  - Manage units dialog threw "Cannot hit test a render box with no size". Traced the first error in the run log to the Add button inside a `Row`, and replaced that layout with a `Column`.
  - Analyzer warnings (unreachable switch case, prefer initializing formal) fixed by hand.
  - CI format check failed on four files. Fixed with `dart format`, amended into the feature commit.
  - Feature branch was first created from the FR-11 branch by mistake. Rebuilt it from `develop` with cherry-pick, and reset the FR-11 PR to its own commit.
  - Owner checks on emulator: passed (Admin → Inventory, batches, units).
- **Verification & GitHub PR Link:**
  - `dart format --output=none --set-exit-if-changed lib`: 
  - `flutter analyze`: 
  - Owner checks on emulator: passed (Admin → Inventory, batches, units).
  - CI on PR: passed.
  - PR: https://github.com/ventora-team/tma3084-ventora/pull/52 (merged into `develop`)
  - Reviewer: boci

---

## AI-016

- **Date:** 14 Dec 2026
- **Owner:** Md Habibullah Habib (FR-08)
- **Target Feature / Module:** Public QR menu review follow-up
- **AI Tool Used:** ChatGPT (OpenAI)
- **Specification / Prompt Provided:** Apply the QR-menu review feedback, retain Netlify, document the read-only public menu and poster fallback, and do not merge the PR.
- **AI Output Summary:** Formatted HTML, JavaScript and CSS; simplified the public Supabase configuration; replaced draft setup notes with local-run and Netlify instructions; documented the poster-image provenance and limitations.
- **Human Refinement & Debugging:** Pending author review. Prices, image permissions and deployment remain separate release checks.
- **Verification & GitHub PR Link:** Prettier and Node checks passed. Local tests covered populated, empty and failed responses, search, category filtering, and bundled poster images. Read-only query to the team's public_menu: HTTP 200, 1 rows. [PR #55](https://github.com/ventora-team/tma3084-ventora/pull/55)

---

## AI-017

- **Date:** 14 Dec 2026
- **Owner:** Zulirfan
- **Target Feature / Module:** Loyalty Points (FR-09): `lib/features/loyalty/`, `lib/features/admin/presentation/admin_page.dart`, `lib/app/router.dart`; Voucher Management (FR-10): `lib/features/vouchers/`, Supabase database functions and RLS policies.
- **AI Tool & Model Used:** ChatGPT, OpenAI GPT-6
- **Specification / Prompt Provided:** Implement FR-09 Loyalty Points and FR-10 Voucher Management based on the project requirements. Assist with Flutter and Supabase integration, database permissions, testing, and PR #57 review feedback.
- **AI Output Summary:** Dart code for the Loyalty Points page, customer consent recording, and Owner Points Configuration page. Voucher management interface with Owner and Staff access restrictions. Supabase database functions and policies for voucher management and saving.
- **Human Refinement & Debugging:**
  - Added customer phone number search, loyalty point balance, and transaction history.
  - Added customer consent recording.
  - Created an Owner-only Points Configuration page to manage product loyalty points.
  - Updated voucher permissions so Staff can view vouchers while only Owners can add, edit, pause, and resume vouchers.
  - Created and tested the `save_voucher` database function to save voucher details and related products.
  - Updated voucher widget tests to verify Staff access restrictions.
  - Fixed code issues and verified the changes using Flutter analysis and widget tests.
- **Verification & GitHub PR Link:**
  - `flutter analyze`: No issues found.
  - `flutter test test/features/vouchers/voucher_page_test.dart`: 9 tests passed.
  - Owner voucher add/edit operations: tested successfully.
  - Points Configuration: tested successfully with an Owner account.
  - Loyalty point awarding and integration with the Orders workflow remain pending.
  - PR: https://github.com/ventora-team/tma3084-ventora/pull/57
---

## AI-018

- **Date:** 22 Dec 2026
- **Owner:** Adam Zackery bin Mohammad (Team Leader)
- **Target Feature / Module:** Order money calculation (FR-05, BR-02): `lib/features/orders/domain/money.dart`, `test/money_test.dart`. Pure Dart, no UI or database change.
- **AI Tool & Model Used:** Claude Code, model Claude Haiku 5.5
- **Specification / Prompt Provided:** Build the order totals layer from SRS FR-05 and BR-02 and the owner's decisions of 21 Dec 2026: integer sen, half-up rounding, SST at 6% on the net after voucher, deposit of 30% on the grand total, and the order of operations voucher, then SST, then deposit.
- **AI Output Summary:** A `roundHalfUp` helper on integers, an `OrderTotals` class with input checks, a `formatRinggit` display helper, and 13 unit tests, including the SRS example (RM 10.05 gives a 302-sen deposit).
- **Human Refinement & Debugging:**
  - Ran `dart format` locally; CI's format check had failed on the first commit, so the formatting was fixed in a second commit (60014a4).
  - Ran `flutter analyze` and `flutter test test/money_test.dart` on Windows: no issues, all tests passed.
  - The reviewer must read every AI-written line before approving.
- **Verification & GitHub PR Link:**
  - `flutter analyze`: no issues found.
  - `flutter test test/money_test.dart`: all tests passed.
  - CI "Analyze, test, coverage": to be confirmed on PR #64.
  - PR: https://github.com/ventora-team/tma3084-ventora/pull/64 (reviewer: <teammate name>)

---

## AI-019

- **Date:** 22 Dec 2026
- **Owner:** Nasriq (Backend and AI)
- **Target Feature / Module:** FR-AI-01 updates from SRS v0.2 and SDS v0.3 (`lib/features/ai/data/ai_service.dart`, `lib/features/ai/presentation/reply_page.dart`, `lib/app/router.dart`, `lib/main.dart`, `supabase/functions/ai-reply-draft/`)
- **AI Tool & Model Used:** Antigravity (Gemini)
- **Specification / Prompt Provided:** Update FR-AI-01 to match `MCH_SRS_v0.2_draft.docx` and `MCH_SDS_v0.3_draft.docx` (22 Dec 2026): redact names and Malaysian phone numbers alongside financial numbers on both client and server, add English/Malay reply language selection, and return distinct error reasons (`daily_limit`, `timeout`, `unauthorized`, `unavailable`).
- **AI Output Summary:** Added `ReplyLanguage` (`english`/`malay`), `DraftReplyWithLanguage` (keeping `DraftReply` backward compatible), `stripPhoneNumbers`, `stripNames`, and `stripSensitiveData` in Dart and Deno; added English/Malay `ChoiceChip` selector on `ReplyPage` wrapped for 200% text scaling; wired optional `draftWithLanguage` through `HomePage` and `MawarApp`; updated `ai-reply-draft` prompt instruction and explicit `reason` error responses; added unit tests in `ai_service_test.dart` and `index_test.ts`.
- **Human Refinement & Debugging:**
  - First test run caught a regex miss for Sarawak 2-digit area-code landlines (`082-123456`); widened the landline pattern in both Dart and Deno and re-verified.
  - Caught case sensitivity on self-introduced name phrases (`My name is`, `Nama saya`) so capitalized intros match while lowercase sentence words like `I am looking for` are preserved.
  - Kept `ai-reply-draft` undeployed pending team agreement (PR #65 baseline).
- **Verification & GitHub PR Link:**
  - `dart format --output=none --set-exit-if-changed`: 5 files checked, 0 changed.
  - `flutter analyze`: no issues found.
  - `flutter test test/features/ai/ai_service_test.dart`: 10/10 passed.
  - `flutter test test/widget_test.dart test/features/accessibility_test.dart`: 20 passed, 1 skipped.
  - `deno test --allow-env supabase/functions/ai-reply-draft`: 16/16 passed.
  - PR: https://github.com/ventora-team/tma3084-ventora/pull/66
  - Reviewer: Zulirfan (`TheCruelz`).

---

## AI-020

- **Date:** 22 Dec 2026
- **Owner:** Nasriq (Backend and AI)
- **Target Feature / Module:** FR-20 Reply templates and categories (`supabase/migrations/20261222230000_reply_templates.sql`, `lib/features/templates/`, `lib/features/ai/presentation/reply_page.dart`, `lib/features/admin/presentation/admin_page.dart`, `lib/app/router.dart`, `lib/main.dart`, `test/features/templates/reply_templates_test.dart`)
- **AI Tool & Model Used:** Antigravity (Gemini)
- **Specification / Prompt Provided:** Implement FR-20 (Issue #69) from `MCH_SRS_v0.2_draft.docx` Table 3.18: Owner and Admin can create, edit, and delete reply templates and categories while Staff can only read and use them; new templates default to `Unassigned`; deleting a category warns the user and moves its templates to `Unassigned`; seed the 3 existing fallback templates; wire `ReplyPage` to load from Supabase with fallback to the built-in templates when offline or on error.
- **AI Output Summary:** SQL migration with `template_categories`, `reply_templates` (`category_id` nullable with `ON DELETE SET NULL`), RLS (`is_staff()` read, `is_owner()` write), and idempotent seed of the 3 fallback templates; `TemplateStore`, `MemoryTemplateStore`, `TemplateBox`, and `SupabaseTemplateStore`; `ReplyTemplatesPage` (`UI-17`); `AdminPage` `Reply Templates` section; `ReplyPage` fallback and `Browse reply templates` button; `HomePage` auto-load wiring; 6 unit and widget tests.
- **Human Refinement & Debugging:**
  - Chose nullable `category_id` with `ON DELETE SET NULL` to keep `Unassigned` reassignment atomic and prevent deleting the fallback bucket.
  - Kept the migration unpushed to live Supabase until after review and team agreement.
  - Updated the category-delete widget test to locate the `InputChip` delete button (`Icons.close` / `Delete` tooltip) instead of `Icons.cancel`.
- **Verification & GitHub PR Link:**
  - `dart format --output=none --set-exit-if-changed`: clean on all changed and added files.
  - `flutter analyze --no-pub`: no issues found.
  - `flutter test --no-pub test/features/templates/reply_templates_test.dart`: 6/6 passed.
  - `flutter test --no-pub test/widget_test.dart test/features/accessibility_test.dart`: passed (1 skipped as before).
  - PR: https://github.com/ventora-team/tma3084-ventora/pull/70
  - Issue: #69. Reviewer: Zulirfan (`TheCruelz`).

---

## AI-021

- **Date:** 23 Dec 2026
- **Owner:** Adam Zackery bin Mohammad (Team Leader)
- **Target Feature / Module:** Orders and payments (FR-01, FR-05): `supabase/migrations/20261222220000_orders_payments_fr05.sql`
- **AI Tool & Model Used:** Claude Code, Claude Haiku 5.5
- **Specification / Prompt Provided:** Write the FR-01 and FR-05 database migration (order numbers, SST, 30% deposit, payment statuses, append-only order history), then test it on a local Supabase database and record the results.
- **AI Output Summary:** Migration to replace the order creation functions, add order numbers, SST and payment statuses, and an append-only `order_history` table. Walk-in orders with no pickup time now default to the current time (fix pushed as `17e681b`).
- **Human Refinement & Debugging:**
  - Local `supabase db reset` run by the team member. Test staff user, product and size added by hand in Supabase Studio.
  - Found and fixed: a pickup time was required for every order, including walk-ins, which the SRS does not require.
  - Found: the `delete` test ran as the database owner and removed history rows. Re-tested as the app role, which was refused.
  - Open for owner: whether a walk-in default pickup of today is acceptable (SRS FR-01, TO CONFIRM).
  - Open: `total_sen` in the function result holds the pre-SST amount; not yet checked against the Dart code.
- **Verification & GitHub PR Link:** Local checks passed: cash order (SST 60, grand total 1060, deposit 318, balance 742 sen), DuitNow payment `pending_verification`, walk-in with no name and no pickup time accepted, future pickup without a phone rejected, history rows written, app role cannot delete history. Reviewer: pending. PR: [#67](https://github.com/ventora-team/tma3084-ventora/pull/67) (draft)

## AI-022

- **Date:** 23 Dec 2026
- **Owner:** Nasriq (Backend and AI)
- **Target Feature / Module:** FR-17 Enquiries and communication history (`supabase/migrations/20261223120000_enquiries_fr17.sql`, `lib/features/enquiries/`, `lib/features/admin/presentation/admin_page.dart`, `lib/app/router.dart`, `lib/main.dart`, `test/features/enquiries/enquiry_test.dart`)
- **AI Tool & Model Used:** Antigravity (Gemini)
- **Specification / Prompt Provided:** Implement FR-17 (Issue #68) from SRS v0.2 Table 3.17: `ENQ-YYYY-MM-XXXX` reference format, `open`/`resolved` statuses, nullable `order_id` FK to `public.orders(id)`, Owner/Admin assign and reopen (Staff refused), auto-reassign open enquiries when staff deactivate, communication history with filters (staff, date, channel: AI/template/WhatsApp) and customer phone numbers, Owner-only soft-delete to 30-day Trash, and 12-month/3-month retention policy note.
- **AI Output Summary:** SQL migration with atomic `next_enquiry_reference()`, `is_strict_owner()`, `enquiries` and `communication_log` tables, RLS policies, `guard_enquiry_update` trigger (blocks staff reopen/assign), `profiles_reassign_enquiries` deactivation trigger, and `purge_expired_communication_trash()`; `EnquiryStore`, `MemoryEnquiryStore`, `EnquiryBox`, and `SupabaseEnquiryStore`; `EnquiriesPage` (`UI-14`) wired under `AdminPage` (`Enquiries`) and `MawarApp`; 6 unit and widget tests.
- **Human Refinement & Debugging:**
  - Switched `test/features/enquiries/enquiry_test.dart` import from `package:flutter/material.dart` to `package:material_ui/material_ui.dart` to match the repo's Material package and fix `No Material widget found` in tests.
  - Kept the migration unpushed to live Supabase until after review and team agreement.
- **Verification & GitHub PR Link:**
  - `dart format --output=none --set-exit-if-changed`: clean on all changed and added files.
  - `flutter analyze --no-pub`: no issues found.
  - `flutter test --no-pub test/features/enquiries/enquiry_test.dart`: 6/6 passed.
  - Issue: #68. PR: https://github.com/ventora-team/tma3084-ventora/pull/73 (merged `1755721`; migration `20261223120000` applied live 23 Dec). Reviewer: Zulirfan (`TheCruelz`).

---

## AI-023

- **Date:** 23 Dec 2026
- **Owner:** Adam Zackery bin Mohammad (Team Leader)
- **Target Feature / Module:** Accounts and roles (FR-11), app side: `lib/features/auth/presentation/change_password_screen.dart`, `lib/main.dart`, `lib/app/session.dart`, `lib/features/admin/presentation/staff_roles_page.dart`
- **AI Tool & Model Used:** Claude Code, Claude Haiku 5.5
- **Specification / Prompt Provided:** Add the change-password screen shown after sign-in when `must_change_password` is set, and limit the staff password reset form to the owner. Read the existing reset form first, so nothing is duplicated.
- **AI Output Summary:** New change-password screen (minimum 8 characters, match check, calls `clear_must_change_password` after the update). Sign-in reads the flag from `profiles`. The reset form on the staff page is shown to the owner only.
- **Human Refinement & Debugging:**
  - The reset form already existed on the staff page. The plan was changed to only hide it from admins, instead of adding a new one.
  - Open: at sign-in the home page can show for a moment before the flag is read. Needs a loading gate.
  - Open: `loadRoleForSession` now selects `must_change_password`. Until migration `20261223110000` is live, this column does not exist and sign-in will fail. Do not merge this branch before the migration is applied.
- **Verification & GitHub PR Link:** Not yet run. Needs `dart format`, `flutter analyze --no-pub` and `flutter test --no-pub test/features/auth/change_password_test.dart` on the Windows machine. Reviewer: pending. PR: pending.

---
  
## AI-024

- **Date:** 23 Dec 2026
- **Owner:** Adam Zackery bin Mohammad (Team Leader)
- **Target Feature / Module:** Activity log (FR-12): `supabase/migrations/20261223140000_activity_log_owner_only.sql`, `lib/features/admin/presentation/admin_page.dart`, `lib/app/router.dart`, `test/features/admin/admin_sections_test.dart`
- **AI Tool & Model Used:** Claude Code, Claude Haiku 5.5
- **Specification / Prompt Provided:** Review the activity log against FR-12 (Owner only, one-month retention) and fix the gaps found: Admin could read the log, staff could read rows about themselves, and nothing deleted old rows.
- **AI Output Summary:** Migration replaces the two read policies with one `is_strict_owner()` policy and adds `purge_expired_activity_log()` (one month). Admin tab and sidebar hide Activity Log for non-owners through `canOpenAdminSection`. Four unit tests for the rule.
- **Human Refinement & Debugging:**
  - Found by reading the live policies: `is_owner()` includes Admin, so the "owner reads activity" policy let Admin read the log.
  - Local database check (`supabase/tests/fr12_rls_check.sql`): admin reads 0 rows, owner reads 1 row.
  - Open: the purge is not scheduled yet. Needs pg_cron set up and checked on the project.
- **Verification & GitHub PR Link:**
  - `dart format`: clean.
  - `flutter analyze --no-pub`: no issues found.
  - `flutter test --no-pub test/features/admin/admin_sections_test.dart`: 4 passed.
  - `supabase db reset`: all migrations applied, no errors.
  - PR #80 (approved, CI passed).

## AI-025

- **Date:** 23 Dec 2026
- **Owner:** Nasriq (Backend and AI)
- **Target Feature / Module:** FR-AI-02 Complaints v0.2 update (`supabase/migrations/20261223130000_complaints_released_fr_ai_02.sql`, `lib/features/complaints/`, `test/features/complaints/complaint_box_test.dart`)
- **AI Tool & Model Used:** Antigravity (Gemini)
- **Specification / Prompt Provided:** Update FR-AI-02 per SRS v0.2 / SDS Table 3.1/4.1 and AZ-Stacker confirmation: stop deleting complaints on release (add `released` status and keep row), add nullable `order_id` FK to `public.orders(id)`, allow staff to read their own flagged complaints, log `complaint_release` via `log_event` RPC on release, and add `Released` filter chip and badge in `ComplaintsPage`.
- **AI Output Summary:** Migration updating `complaints_status_check` to `('new', 'handled', 'released')`, adding nullable `order_id`, and adding `"staff reads own flagged complaints"` RLS policy; `ComplaintStatus.released` and `ComplaintStore.release()` replacing `remove()`; `onReleaseLogged` callback on `ComplaintBox`; `SupabaseComplaintStore.release()` calling `UPDATE` + `log_event` (`p_type: 'complaint_release'`); `ComplaintsPage` `Released` filter chip and badge (hides Release button when already released); updated unit tests.
- **Human Refinement & Debugging:**
  - Verified `log_event` RPC parameter names (`p_type`, `p_summary`) against `logAiApproval()` in `lib/features/ai/data/ai_service.dart`.
  - Added `complaint_release` to `activity_log_event_type_check` and enforced `.select('id')` + non-swallowed `log_event` errors in `09ae25a` (release restricted to Owner/Admin).
- **Verification & GitHub PR Link:**
  - `dart format`: clean (`4` files checked).
  - `flutter analyze --no-pub`: no issues found.
  - `flutter test --no-pub test/features/complaints/complaint_box_test.dart test/widget_test.dart test/features/accessibility_test.dart`: 21 passed, 1 skipped.
  - Issue: #12. PR: https://github.com/ventora-team/tma3084-ventora/pull/77 (merged `b0b8993`; migration `20261223130000` applied live 23 Dec). Reviewer: Zulirfan (`TheCruelz`).


## AI-026

- **Feature:** FR-21 in-app notifications (SRS v1.0 section 3.2, SDS 5.7). Owner: Adam.
- **AI Output Summary:** Migration `20261224100000_notifications_fr21.sql`: `notifications` table (RLS: active staff read; open alerts have `resolved_at` null); `refresh_alerts()` (security definer, not callable by clients) run every 15 minutes by pg_cron, which opens, updates or resolves low stock (only for products with `low_stock_level` set), expiring batches (replace-by after today and within 3 days) and Ready orders not collected for 24 hours; trigger `enquiries_notify_reassigned` writes one alert when a deactivated staff member's enquiry becomes unassigned. Dart: `AlertKind` and `StaffAlert` in `lib/features/notifications/domain/alert.dart`; `SupabaseAlertStore` reads the table in `lib/features/notifications/data/supabase_alert_store.dart`; `AlertsPage` in `lib/features/notifications/presentation/alerts_page.dart` polls every 5 minutes and on resume; bell in the mobile app bar and sidebar entry in `lib/app/router.dart`; tests in `test/features/notifications/alerts_test.dart`.
- **Human Refinement & Debugging:**
  - Expired batches are not alerted: SRS v1.0 lists only expiring batches. Assumed, since the owner did not answer the question.
  - Points reservation alert (pending 7 days) is not included. FR-09 reservation rows do not exist yet.
  - Enquiry alert says "now unassigned": the FR-17 trigger unassigns rather than reassigning to another staff member.
  - Zero stock is not alerted (SRS: Out of Stock).
  - A product with no `low_stock_level` gets no low-stock alert. The old fallback of 3 was removed because SRS 3.2 FR-06 sets the threshold per product.
  - The `points_reservation_pending` kind exists so FR-09 can write it. No rule writes it yet.
  - Not applied to live Supabase. Needs review and approval first.
- **Verification & GitHub PR Link:**
  - Not yet run locally: `supabase db reset`, `dart format`, `flutter analyze`, `flutter test`.

---

## AI-027

- **Date:** 26 Dec 2026
- **Owner:** Nasriq (Backend and AI)
- **Target Feature / Module:** Navigation parity, complaint release flow, communication history logging, WhatsApp handoff, review fixes, and 200%-scale fixes (`lib/app/router.dart`, `lib/main.dart`, `lib/features/admin/presentation/admin_page.dart`, `lib/features/ai/presentation/reply_page.dart`, `lib/features/enquiries/domain/enquiry.dart`, `lib/features/enquiries/domain/whatsapp_link.dart`, `lib/features/enquiries/presentation/enquiries_page.dart`, `lib/features/templates/presentation/reply_templates_page.dart`, `pubspec.yaml`, `android/app/src/main/AndroidManifest.xml`, `test/`, `docs/`)
- **AI Tool & Model Used:** Antigravity (Gemini)
- **Specification / Prompt Provided:** Check and close Nasriq's remaining gaps against SRS v1.0 / SDS v1.0 / User Manual: give Staff access to `Enquiries` (`UI-14`), let Owner/Admin open `Reply` (`UI-16`) and fix `Release to reply flow` (`FR-AI-02`), wire `communication_log` on AI/template/WhatsApp actions (`FR-17`), add `Open in WhatsApp` `wa.me` links (`FR-17`, `FR-20`), verify `200%` text scaling on `ReplyTemplatesPage` and `EnquiriesPage`, finish post-review fixes, and sync repo logs/docs.
- **AI Output Summary:** Added `Open enquiries` (Reply screen, mobile app bar, and wide sidebar for Staff) and `Reply` in `AdminPage` for Owner/Admin; updated `_releaseToReply()` to call `complaints.release(c)` and open `Admin > Reply`; wired `ReplyPage` and `EnquiriesPage` to `addCommLog()` and `buildWhatsAppUri()` (`url_launcher`); converted `EnquiriesPage` to a single `ListView` with Refresh button/loading indicator and wrapped `ReplyTemplatesPage` card actions; added `EnquiryBox.clearLocal()` on sign-out, shared `_enquiries` in `HomePage`, empty-reply guard, AI-only `onApproved` call, and `_busy` button guards on `ReplyPage`; un-skipped and expanded widget/enquiry/accessibility tests (`9` enquiry tests); synced `LOGAI.md`, `LOGTEST.md`, `BACKEND_SUPABASE.md`, `USER_MANUAL.md`, and `README.md`.
- **Human Refinement & Debugging:**
  - The new `200%` scale test in `accessibility_test.dart` caught a `37 px` horizontal `RenderFlex` overflow in `ReplyTemplatesPage` (`Edit` + `Delete` `Row`); switched to `Wrap`.
  - Replaced direct `Supabase.instance.client` access inside `AdminPage` with a safe fallback so widget tests without `Supabase.initialize` do not throw when opening Enquiries.
  - Added `isExpanded: true` to all four dropdowns across `EnquiriesPage` and `ReplyTemplatesPage`.
  - Restored `bool _released = false;` in `lib/app/router.dart` after the shared `_enquiries` edit accidentally replaced it, and formatted `test/features/enquiries/enquiry_test.dart`.
- **Verification & GitHub PR Link:**
  - `dart format --output=none --set-exit-if-changed .`: clean (`88` files, `0` changed).
  - `flutter analyze --no-pub`: no issues found.
  - `flutter test --no-pub --coverage`: `209` passed, `0` skipped, `61.05%` line coverage (`2814/4609`).
  - `deno test --allow-env` (`ai-reply-draft`, `admin-create-staff`, `admin-set-active`, `admin-reset-password`): `32` passed.
  - Live Android device test (base commit `bbe5a3a`, `10AFBH2K7M006Q4`, `vivo V2507A`, `demo` + `owner`): verified live `ai-reply-draft` reply, `Approve and copy` logging to `communication_log` (`AI`) + `activity_log` (`ai_approval`), Staff `Enquiries` + `History`, Owner `Reply Templates`, and Owner `Complaints` `Release to reply flow` opening `Admin > Reply` + logging `complaint_release`.
  - PR: https://github.com/ventora-team/tma3084-ventora/pull/92 (reviewer `TheCruelz`).

---

## AI-028

- **Date:** 26 Dec 2026
- **Owner:** Nasriq (Backend and AI)
- **Target Feature / Module:** SRS/SDS v1.1 alignment for `FR-17`, `FR-AI-01`, and `FR-AI-02` (`lib/app/router.dart`, `lib/features/ai/data/ai_service.dart`, `lib/features/ai/presentation/reply_page.dart`, `supabase/functions/ai-reply-draft/`, `supabase/migrations/20261226150000_comm_log_trash_purge_schedule.sql`, `test/`, `docs/`)
- **AI Tool & Model Used:** Antigravity (Gemini)
- **Specification / Prompt Provided:** Align Nasriq's code, SQL, tests, and docs with Adam's `v1.1` SRS/SDS drafts (`26 Dec 2026`): merge `UI-14` (`Enquiries`) into `UI-16` (`Reply` screen), add server-side complaint rejection in `ai-reply-draft` before quota/Gemini calls (with `released: true` bypass), add landline and compact `+60` redaction tests, schedule `pg_cron` daily purge for 30-day communication log Trash, and align `BACKEND_SUPABASE.md` and `USER_MANUAL.md`.
- **AI Output Summary:** Removed the separate Staff `Enquiries` icon/sidebar entries in `lib/app/router.dart` (accessed via `Open enquiries` inside `Reply`); added `looksLikeComplaint()` guard returning HTTP `422` (`reason: "complaint"`) before `use_ai_quota` and Gemini calls in `supabase/functions/ai-reply-draft/index.ts` unless `released === true`, plus client `released` passthrough and `'complaint'` error message; added `082-123456`, `+60123456789`, complaint rejection, and `released: true` tests; created `supabase/migrations/20261226150000_comm_log_trash_purge_schedule.sql` (`19:15 UTC` / `03:15 MYT`); updated `test/widget_test.dart`, `test/features/ai/ai_service_test.dart`, `docs/USER_MANUAL.md`, `docs/BACKEND_SUPABASE.md`, `docs/LOGAI.md`, and `docs/LOGTEST.md`.
- **Human Refinement & Debugging:**
  - Verified `git stash` transfer cleanly onto `fix/nasriq-v11-sync` off merged `develop` (`8d7dc8b`, PR #92) so `TheCruelz`'s PR #92 approval remained intact.
  - Formatted `lib/features/ai/data/ai_service.dart` after `dart format --output=none --set-exit-if-changed` flagged wrapping.
- **Verification & GitHub PR Link:**
  - `dart format --output=none --set-exit-if-changed .`: clean (`93` files, `0` changed).
  - `flutter analyze --no-pub`: no issues found.
  - `flutter test --no-pub --coverage`: `219` passed, `0` skipped, `60.87%` line coverage (`2897/4759`).
  - `deno test --allow-env` (`ai-reply-draft`, `admin-create-staff`, `admin-set-active`, `admin-reset-password`): `33` passed, `0` failed.
  - PR: https://github.com/ventora-team/tma3084-ventora/pull/93 (reviewer `TheCruelz`).


## AI-029

- **Date:** 26 Dec 2026
- **Owner:** AZ-Stacker (ran the AI and made the fixes); FR-16 owner Faqrullah
- **Target Feature / Module:** FR-16 customer records: `supabase/migrations/20261226110000_customer_records_fr16.sql` (fixes to PR #91 review)
- **AI Tool & Model Used:** Claude Code, model Claude Haiku 5.5
- **Specification / Prompt Provided:** Review comments on PR #91 by AZ-Stacker (blocker: personal data event types not allowed by `activity_log_event_type_check`; phone matching without `canonical_phone()`; incomplete anonymisation of enquiries and communication log), and a request to prepare the fixes on the #91 branch.
- **AI Output Summary:** Four changes to the unapplied migration: (1) constraint on `activity_log.event_type` extended with `personal_data`, and both request events logged under it; (2) `customer_data_request()` normalises the phone with `canonical_phone()` before lookup; (3) `anonymise_customer()` also clears name and phone in `enquiries` and `communication_log`; (4) the enquiries guard trigger is switched off only for those two updates, because the daily retention job runs with no user and the guard would otherwise refuse them.
- **Human Refinement & Debugging:**
  - [To be completed by the reviewer: what was checked by hand, and any change the reviewer rejected.]
- **Verification & GitHub PR Link:**
  - Not yet run: the migration has not been applied to a local Supabase or to a test database. The team must run it locally before the live step.
  - Code and migration diff reviewed against the #91 head `5255dcd`.
  - PR: https://github.com/ventora-team/tma3084-ventora/pull/91

---

## AI-030

- **Date:** 27 Dec 2026
- **Owner:** AZ-Stacker (Adam), ran the AI and made the changes
- **Target Feature / Module:** Money in integer sen (SRS BR-02): `lib/features/orders/domain/order.dart`, `order_rules.dart`, `pending_payment.dart`, order list and details screens, menu price display and form, and matching tests
- **AI Tool & Model Used:** Claude Code, model Claude Haiku 5.5
- **Specification / Prompt Provided:** Adam's ranked work list, item 4: money to integer sen. SRS v1.0 BR-02 and FR-05: deposit is 30%, rounded half-up to whole sen.
- **AI Output Summary:** `Order.total` (double) changed to `totalSen` (int). Deposit and balance are computed in sen with the same half-up rule as the server. The parse, deposit and balance helpers in `order_rules` return sen. Display uses `formatRinggit` and `formatPriceSen`. Tests updated to sen values. Vouchers stay in RM and are converted to sen when applied.
- **Human Refinement & Debugging:**
  - [To be completed by the reviewer: what was checked by hand, and any change rejected.]
- **Verification & GitHub PR Link:**
  - `flutter test`: 223 passing on this branch. `flutter analyze`: No issues found! (ran in 5.6s).
  - PR: https://github.com/ventora-team/tma3084-ventora/pull/95

---

## AI-031

- **Date:** 27 Dec 2026
- **Owner:** AZ-Stacker (Adam), ran the AI and made the changes
- **Target Feature / Module:** FR-09 points per pack per size (SRS v1.1): `supabase/migrations/20261226160000_points_per_pack_fr09.sql`, `supabase/tests/fr09_points_per_pack_check.sql`
- **AI Tool & Model Used:** Claude Code, model Claude Haiku 5.5
- **Specification / Prompt Provided:** SRS v1.1 FR-09 (points per pack per size), the owner's answer that points are per size, and Adam's ranked work list, item 2.
- **AI Output Summary:** Adds `points_per_pack` to `product_sizes`, backfilled from `products.points_value`. Adds a default trigger and a sync trigger, both transitional until the per-size form exists. `earn_order_points` now sums quantity times points per pack for each size. The check script has four cases and runs inside a transaction that is rolled back.
- **Human Refinement & Debugging:**
  - None
- **Verification & GitHub PR Link:**
  - Check script: [pending: result of `fr09_points_per_pack_check.sql` from the PC run].
  - PR: https://github.com/ventora-team/tma3084-ventora/pull/97

---

## AI-032

- **Date:** 27 Dec 2026
- **Owner:** AZ-Stacker (Adam), ran the AI and made the changes
- **Target Feature / Module:** FR-11 accounts and roles: `supabase/functions/admin-set-role/index.ts` and `index_test.ts`
- **AI Tool & Model Used:** Claude Code, model Claude Haiku 5.5
- **Specification / Prompt Provided:** Adam's ranked work list, item 5: deploy the `admin-set-role` and `admin-reset-password` edge functions (SRS FR-11).
- **AI Output Summary:** Moves the caller check onto `_shared/owner.ts`, matching the other admin functions. Only an active owner can change roles. Validates `user_id` and role, refuses changing your own role or the owner's role, and returns 403 "Owner login required" when there is no sign-in. Adds a check that the role update changed a row before the activity log entry is written, so a blocked update is not reported as done. Adds four tests (CORS, method, sign-in, role validation).
- **Human Refinement & Debugging:**
  - [To be completed by the reviewer: what was checked by hand, and any change rejected.]
  - Deno needs `--allow-env` and `--allow-net` to run the tests; without them the tests fail on permissions, not on logic.
- **Verification & GitHub PR Link:**
  - `deno test --allow-env --allow-net supabase/functions`: 37 passing on this branch.
  - Not yet deployed. Deployment needs Mawar's sign-off.
  - PR: https://github.com/ventora-team/tma3084-ventora/pull/98

---

## AI-033

- **Date:** 27 Dec 2026
- **Owner:** AZ-Stacker (Adam), ran the AI and made the changes
- **Target Feature / Module:** FR-04 order status names and cleanup: `lib/features/orders/domain/order.dart`, `lib/features/orders/presentation/order_details_screen.dart`, and removal of the unused sample order repository `lib/features/orders/data/order_repository.dart`
- **AI Tool & Model Used:** Claude Code, model Claude Haiku 5.5
- **Specification / Prompt Provided:** Adam's ranked work list, item 6: align order status names with the agreed register and remove unused sample orders (SRS v1.0 FR-04).
- **AI Output Summary:** Order status names aligned to the agreed register in `order.dart` and `order_details_screen.dart`. The sample order repository is removed (49 lines); nothing on develop references it.
- **Human Refinement & Debugging:**
  - [To be completed by the reviewer: what was checked by hand, and any change rejected.]
- **Verification & GitHub PR Link:**
  - `flutter analyze` and `flutter test`: [pending: results from the PC run].
  - PR: https://github.com/ventora-team/tma3084-ventora/pull/99

---

## AI-034

- **Date:** 27 Dec 2026
- **Owner:** Md Habibullah Habib (102349)
- **Target Feature / Module:** FR-08 customer QR menu, SDS 6.4, UI-20 (`qr-menu/script.js`, `qr-menu/style.css`, `qr-menu/README.md`)
- **AI Tool & Model Used:** ChatGPT (OpenAI; model not confirmed)
- **Specification / Prompt Provided:** The FR-08 and v1.1 requirements from the team: read-only public menu, category grouping, availability, integer-sen pricing, pack weights and count units, 60-second polling, last-updated time, offline handling, existing Netlify QR, and supplied shop logo.
- **AI Output Summary:** Suggested JavaScript and CSS updates for the public menu, plus README instructions. Implemented grouped product display, size and availability labels, integer-sen formatting, polling, and retention of the last good response in memory. The older public view is handled without inventing unavailable fields.
- **Human Refinement & Debugging:** Habibullah created a new feature branch from develop, opened the project in VS Code, applied and saved the suggested changes, started the local server, and checked the displayed menu and changing last-updated time. Photos were absent in the current live data.
- **Verification & GitHub PR Link:** JavaScript syntax and Git diff whitespace checked. Eleven simulated-data logic checks passed (not live acceptance tests). Local live menu opened and polling was observed by Habibullah. The live public view lacks the new availability and size metadata; actual sold-out, weight-pack, approved image/logo and phone accessibility tests remain pending. PR: https://github.com/ventora-team/tma3084-ventora/pull/100
