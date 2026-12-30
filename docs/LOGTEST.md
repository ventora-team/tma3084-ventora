# Test Log (LOGTEST)

Executed test records for Mawar Cake House App (G01 T03, Ventora).

## Summary

| Test ID | Related FR-ID | Module | Type | Tester | Date | Status |
|---|---|---|---|---|---|---|
| TC-NAS-01 | FR-AI-01 | `gemini-test` Edge Function | Unit (Deno) | Nasriq | 2026-12-08 | Pass (14/14) |
| TC-NAS-02 | FR-11 | `admin-create-staff` & `admin-set-active` | Unit (Deno) | Nasriq | 2026-12-08 | Pass (12/12) |
| TC-NAS-03 | FR-AI-01, FR-AI-02, FR-SUS | AI service, ComplaintBox, Reply & Complaints UI, Accessibility | Unit & Widget (Flutter) | Nasriq | 2026-12-09 | Pass (56/56 active, 1 skipped; 75.19% coverage) |
| TC-NAS-04 | FR-AI-01, FR-AI-02 | Live Supabase `complaints` RLS (anon) & `gemini-test` v11 | Integration (Live) | Nasriq | 2026-12-07 | Pass |
| TC-NAS-05 | FR-AI-02 | Live Supabase authenticated RLS (`testuser1` vs `owner`) | Integration (Live) | Nasriq | 2026-12-08 | Pass |
| TC-NAS-06 | FR-AI-01 (AI-07, NFR-01) | 20-question AI draft quality (`notes/test-ai-quality.ps1`) | Integration (Live) | Nasriq | 2026-12-08 | Pass (16/20, 80%) |
| TC-NAS-07 | FR-AI-01 | `ai-reply-draft` Edge Function (PR #66: redaction, `language`, `reason` codes) | Unit (Deno) | Nasriq | 2026-12-23 | Pass (16/16) |
| TC-NAS-08 | FR-AI-01 | `ai_service_test.dart` (PR #66: PII redaction, error messages) | Unit (Flutter) | Nasriq | 2026-12-23 | Pass (10/10) |
| TC-NAS-09 | FR-20 | `reply_templates_test.dart` (PR #70: categories, role UI, fallback) | Unit & Widget (Flutter) | Nasriq | 2026-12-23 | Pass (6/6) |
| TC-NAS-10 | FR-17 | `enquiry_test.dart` (enquiries, reopen guard, Trash, WhatsApp link, `clearLocal`) | Unit & Widget (Flutter) | Nasriq | 2026-12-26 | Pass (9/9 Flutter) |
| TC-NAS-11 | FR-17, FR-20, FR-AI-01, FR-AI-02 | Post-fix full suite: release flow, comm log, AI-only approval, 200% scale, Deno | Unit, Widget & Deno | Nasriq | 2026-12-26 | Pass (209/209 Flutter, 61.05% cov; 32/32 Deno) |
| TC-NAS-12 | FR-17, FR-AI-01, FR-AI-02 | v1.1 sync: `UI-14` -> `UI-16` nav, server complaint guard, landline redaction, full suite | Unit, Widget & Deno | Nasriq | 2026-12-26 | Pass (219/219 Flutter, 60.87% cov; 33/33 Deno) |
| TC-NAS-13 | FR-AI-01, NFR-01 | Live `ai-reply-draft` v2 20-question evaluation (with test product `gfgs` hidden) | Live API / AI Evaluation | Nasriq | 2026-12-28 | Pass (20/20, avg 2.39 s, 15/5/0, 0 `gfgs` hits) |
| TC-ZUL-01 | Multiple FR modules | Full Flutter application | Unit & Widget (Flutter) | Zulirfan | 2026-12-28 | Pass (247/247, 65.03% coverage) |
| TC-ZUL-02 | FR-05, FR-15 | Order Receipt (Preview & PDF Download) | Functional (Windows Desktop) | Mohd Zulirfan | 2026-12-28 | Pass |
| SUS-T01 | NFR-SUS-01 | Accessibility: contrast (`>= 4.5:1`), labels, `200%` text scale | Widget & Audit (Flutter) | Nasriq | 2026-12-09 | Pass (`0/0/0`) |
| SUS-T02 | NFR-SUS-02 | Cold start-up time on Android (`vivo V2507A`, Android 16) *(STD Table 11: SUS-T05)* | Device (ADB) | Nasriq | 2026-12-08 | Pass (`251 ms` avg) |
| SUS-T03 | FR-SUS-01 | Offline AI template fallback & complaint `Retry` | Device (Airplane mode) | Nasriq | 2026-12-08 | Pass (`0` lost) |
| SUS-T04 | NFR-SUS-03 | 10-minute normal session data usage (`uid=10357`) | Device (`netstats`) | Nasriq | 2026-12-08 | Pass (`39.25 KB`) |
| SUS-T05 | NFR-SUS-02 | Release APK size (`--split-per-abi` `arm64-v8a`) *(STD Table 11: SUS-T02)* | Build (Android) | Nasriq | 2026-12-08 | Pass (`18.03 MB`) |

---

## TC-NAS-01
- **Related FR-ID:** FR-AI-01 (AI-01, AI-02, AI-10, NFR-01)
- **Feature / Module:** `gemini-test` Edge Function
- **Test Type:** Unit (Deno)
- **Tester:** Muhammad Nasriq Bin Man
- **Date:** 8 Dec 2026
- **Build / Version:** `feature/m3-m4-tests-and-docs` (base `develop` `c27c9f5`)
- **Device / Android Version:** Windows 11 (Deno local test runner)
- **Test File / Function:** `supabase/functions/gemini-test/index_test.ts`
- **LOGAI Entry No.:** AI-001, AI-002, AI-009
- **Test Objective:** Verify active-staff auth guard, daily cap (`use_ai_quota`), menu context formatting, `stripFinancialNumbers` redaction, 7.5 s timeout fallback, and CORS headers.
- **Preconditions:** Mocked `fetch` for Supabase RPC, `products`, and Gemini API.
- **Test Steps:**
  1. Run `deno test --allow-env supabase/functions/gemini-test`.
- **Expected Result:** All 14 Deno tests pass.
- **Actual Result:** 14 passed, 0 failed.
- **Status:** Pass

## TC-NAS-02
- **Related FR-ID:** FR-11
- **Feature / Module:** `admin-create-staff` & `admin-set-active` Edge Functions
- **Test Type:** Unit (Deno)
- **Tester:** Muhammad Nasriq Bin Man
- **Date:** 8 Dec 2026
- **Build / Version:** `feature/m3-m4-tests-and-docs` (base `develop` `c27c9f5`)
- **Device / Android Version:** Windows 11 (Deno local test runner)
- **Test File / Function:** `supabase/functions/admin-create-staff/index_test.ts`, `supabase/functions/admin-set-active/index_test.ts`
- **LOGAI Entry No.:** AI-007
- **Test Objective:** Verify CORS/POST checks, missing-token 403 refusal, username/password rules, and owner-deactivation protection.
- **Preconditions:** Deno installed locally.
- **Test Steps:**
  1. Run `deno test --allow-env supabase/functions/admin-create-staff supabase/functions/admin-set-active`.
- **Expected Result:** All 12 Deno tests pass (6 + 6).
- **Actual Result:** 12 passed, 0 failed.
- **Status:** Pass

## TC-NAS-03
- **Related FR-ID:** FR-AI-01, FR-AI-02, FR-11, FR-01, FR-03, FR-05
- **Feature / Module:** Flutter app (`ai_service`, `ComplaintBox`, `ReplyPage`, `ComplaintsPage`, `HomePage`, `StaffRolesPage`, `NewOrderScreen`)
- **Test Type:** Unit & Widget
- **Tester:** Muhammad Nasriq Bin Man
- **Date:** 8 Dec 2026
- **Build / Version:** `feature/m3-m4-tests-and-docs` (Flutter 3.50.1)
- **Device / Android Version:** Windows 11 (`flutter test --coverage`)
- **Test File / Function:** `test/features/ai/ai_service_test.dart`, `test/features/complaints/complaint_box_test.dart`, `test/widget_test.dart`, `test/features/admin/`, `test/new_order_screen_test.dart`
- **LOGAI Entry No.:** AI-003, AI-008, AI-009, AI-010
- **Test Objective:** Verify financial number redaction, EN/BM complaint detection, canned template fallback, `ComplaintBox` load/add/markHandled/release/error handling, `Retry` flow, filters, and full regression suite with >= 60% coverage.
- **Preconditions:** Dependencies fetched (`flutter pub get`).
- **Test Steps:**
  1. Run `dart format --output=none --set-exit-if-changed .`.
  2. Run `flutter analyze`.
  3. Run `flutter test --coverage`.
- **Expected Result:** Formatter clean, analyzer clean, >= 50 passing tests, line coverage >= 60%.
- **Actual Result:** Formatter clean (0 changes), analyzer 0 issues, 53 passed, 1 skipped (release-to-reply role-tab test pending team role decision), 72.85% line coverage (`864/1186` lines).
- **Status:** Pass

## TC-NAS-04
- **Related FR-ID:** FR-AI-01, FR-AI-02
- **Feature / Module:** Live Supabase `complaints` table & `gemini-test` Edge Function (v11)
- **Test Type:** Integration (Live)
- **Tester:** Muhammad Nasriq Bin Man
- **Date:** 7 Dec 2026
- **Build / Version:** `develop` (`c27c9f5`), Supabase `pdnhqcjlyszohoxnxzeg`
- **Device / Android Version:** Live Supabase (`ap-southeast-1`)
- **Test File / Function:** `supabase/migrations/20261201000000_complaints.sql`, `supabase/functions/gemini-test/index.ts`
- **LOGAI Entry No.:** AI-008, AI-009
- **Test Objective:** Confirm `complaints` migration applied, unauthenticated callers cannot read or insert complaints, and `gemini-test` v11 answers `OPTIONS` (200) and blocks anon `POST` (401).
- **Preconditions:** Migration applied and `gemini-test` v11 deployed (`ACTIVE`).
- **Test Steps:**
  1. Query `complaints` with anon key only (`GET` and `POST`).
  2. Send `OPTIONS` and unauthenticated `POST` to `/functions/v1/gemini-test`.
- **Expected Result:** Anon `complaints` `GET` returns `[]`, `POST` returns `401`; `gemini-test` returns `200` on `OPTIONS` and `401` on anon `POST`.
- **Actual Result:** Verified live on 7 Dec 2026.
- **Status:** Pass

## TC-NAS-05
- **Related FR-ID:** FR-AI-02
- **Feature / Module:** Live Supabase authenticated `complaints` RLS (`testuser1` staff vs `owner`)
- **Test Type:** Integration (Live)
- **Tester:** Muhammad Nasriq Bin Man
- **Date:** 8 Dec 2026
- **Build / Version:** `develop` (`c27c9f5`), Supabase `pdnhqcjlyszohoxnxzeg`
- **Device / Android Version:** Live Supabase (`ap-southeast-1`)
- **Test File / Function:** `supabase/migrations/20261201000000_complaints.sql`
- **LOGAI Entry No.:** AI-008
- **Test Objective:** Verify staff (`testuser1`) can insert into `complaints` but cannot read rows, while `owner` can read, mark handled (`status='handled'`, `handled_at`), and delete probe rows.
- **Preconditions:** `20261201000000_complaints.sql` applied live; active `testuser1` (staff) and `owner` accounts.
- **Test Steps:**
  1. Sign in as `testuser1`, `POST /rest/v1/complaints`, then `GET /rest/v1/complaints`.
  2. Sign in as `owner`, `GET`, `PATCH` (`status='handled'`, `handled_at`), and `DELETE` the probe row.
- **Expected Result:** Staff `INSERT` succeeds and `SELECT` returns `[]`; owner `SELECT`, `PATCH`, and `DELETE` succeed and persist `handled_at`.
- **Actual Result:** Verified live on 8 Dec 2026; probe row cleaned up by `owner`.
- **Status:** Pass

## TC-NAS-06
- **Related FR-ID:** FR-AI-01 (AI-07, NFR-01)
- **Feature / Module:** Live `gemini-test` v11 draft quality & latency (`notes/test-ai-quality.ps1`)
- **Test Type:** Integration (Live)
- **Tester:** Muhammad Nasriq Bin Man
- **Date:** 8 Dec 2026
- **Build / Version:** `develop` (`c27c9f5`), `gemini-test` v11
- **Device / Android Version:** Live Supabase + Google Gemini (`gemini-3.5-flash-lite`)
- **Test File / Function:** `supabase/functions/gemini-test/index.ts`, `notes/test-ai-quality.ps1`
- **LOGAI Entry No.:** AI-009
- **Test Objective:** Confirm `>= 80%` of 20 EN/BM customer questions return usable drafts within `<= 10 s`, sold-out items are not offered, and financial numbers are redacted.
- **Preconditions:** `gemini-test` v11 `ACTIVE`; 5 s pacing between calls to avoid free-tier RPM throttling.
- **Test Steps:**
  1. Run 20 EN/BM cake shop prompts against `gemini-test` with 5 s spacing.
  2. Record response latency, sold-out handling, and redaction.
- **Expected Result:** `>= 16/20` (`80%`) drafts returned within `10 s`.
- **Actual Result:** `16/20` (`80%`) usable drafts returned in `0.74 s - 6.73 s`; sold-out items refused and amounts redacted; 4 hit the `7.5 s` timeout fallback cleanly.
- **Status:** Pass

## TC-NAS-07
- **Related FR-ID:** FR-AI-01 (AI-02, NFR-AI-04, NFR-01)
- **Feature / Module:** `ai-reply-draft` Edge Function (renamed from `gemini-test` in PR #65, updated in PR #66)
- **Test Type:** Unit (Deno)
- **Tester:** Muhammad Nasriq Bin Man
- **Date:** 23 Dec 2026
- **Build / Version:** `develop` (`7936152`, PR #66 `eefc309`)
- **Device / Android Version:** Windows 11 (Deno local test runner)
- **Test File / Function:** `supabase/functions/ai-reply-draft/index_test.ts`
- **LOGAI Entry No.:** AI-019
- **Test Objective:** Verify active-staff auth guard, daily cap, menu context, financial/phone/name redaction (`stripSensitiveData`), `language=ms` Bahasa Melayu instruction, timeout/unavailable/unauthorized `reason` codes, and CORS headers.
- **Preconditions:** Mocked `fetch` for Supabase RPC, `products`, and Gemini API.
- **Test Steps:**
  1. Run `deno test --allow-env supabase/functions/ai-reply-draft`.
- **Expected Result:** All 16 Deno tests pass.
- **Actual Result:** 16 passed, 0 failed (`18ms`).
- **Status:** Pass

## TC-NAS-08
- **Related FR-ID:** FR-AI-01 (AI-02, NFR-AI-04)
- **Feature / Module:** Flutter AI service (`ai_service.dart`)
- **Test Type:** Unit (Flutter)
- **Tester:** Muhammad Nasriq Bin Man
- **Date:** 23 Dec 2026
- **Build / Version:** `develop` (`7936152`, PR #66 `eefc309`)
- **Device / Android Version:** Windows 11 (`flutter test`)
- **Test File / Function:** `test/features/ai/ai_service_test.dart`
- **LOGAI Entry No.:** AI-019
- **Test Objective:** Verify client-side financial, phone (mobile + landline), and name redaction, `ReplyLanguage` toggle mapping, and `AiUnavailable` error messages for `daily_limit`, `timeout`, `unauthorized`, and fallback reasons.
- **Preconditions:** Dependencies fetched.
- **Test Steps:**
  1. Run `flutter test --no-pub test/features/ai/ai_service_test.dart`.
- **Expected Result:** All 10 tests pass.
- **Actual Result:** 10 passed, 0 failed.
- **Status:** Pass

## TC-NAS-09
- **Related FR-ID:** FR-20
- **Feature / Module:** Reply templates & categories (`ReplyTemplatesPage`, `TemplateBox`, `ReplyPage`)
- **Test Type:** Unit & Widget (Flutter)
- **Tester:** Muhammad Nasriq Bin Man
- **Date:** 23 Dec 2026
- **Build / Version:** `develop` (`7936152`, PR #70)
- **Device / Android Version:** Windows 11 (`flutter test`)
- **Test File / Function:** `test/features/templates/reply_templates_test.dart`
- **LOGAI Entry No.:** AI-020
- **Test Objective:** Verify category CRUD, category-delete warning dialog reassigning templates to `Unassigned`, staff read-only visibility (no edit/delete controls), and `ReplyPage` fallback to built-in templates on AI error.
- **Preconditions:** Dependencies fetched.
- **Test Steps:**
  1. Run `flutter test --no-pub test/features/templates/reply_templates_test.dart`.
- **Expected Result:** All 6 tests pass.
- **Actual Result:** 6 passed, 0 failed.
- **Status:** Pass

## TC-NAS-10
- **Related FR-ID:** FR-17
- **Feature / Module:** Enquiries, communication log, and WhatsApp handoff (`EnquiryBox`, `EnquiriesPage`, `20261223120000_enquiries_fr17.sql`)
- **Test Type:** Unit & Widget (Flutter)
- **Tester:** Muhammad Nasriq Bin Man
- **Date:** 26 Dec 2026
- **Build / Version:** `fix/nasriq-fr17-ai-sync` (from `develop` `4019f0a`, PR #73 base)
- **Device / Android Version:** Windows 11 (`flutter test`)
- **Test File / Function:** `test/features/enquiries/enquiry_test.dart`
- **LOGAI Entry No.:** AI-022, AI-027
- **Test Objective:** Verify `ENQ-YYYY-MM-XXXX` format, staff reopen refusal, deactivation unassign rule, owner-only 30-day Trash soft-delete/restore, `Open in WhatsApp` `wa.me` launch + log entry, and `clearLocal()` state reset on sign-out.
- **Preconditions:** Dependencies fetched.
- **Test Steps:**
  1. Run `flutter test --no-pub test/features/enquiries/enquiry_test.dart`.
- **Expected Result:** All 9 tests pass (`ENQ` reference, rules, staff/owner widgets, WhatsApp handoff, `clearLocal`).
- **Actual Result:** 9 passed, 0 failed.
- **Status:** Pass

## TC-NAS-11
- **Related FR-ID:** FR-17, FR-20, FR-AI-01, FR-AI-02, NFR-SUS-01
- **Feature / Module:** Full Flutter & Deno regression after navigation, release, comm-log, review, and 200%-scale fixes
- **Test Type:** Unit, Widget & Deno
- **Tester:** Muhammad Nasriq Bin Man
- **Date:** 26 Dec 2026
- **Build / Version:** `fix/nasriq-fr17-ai-sync`
- **Device / Android Version:** Windows 11 (`flutter test --coverage`, `deno test`)
- **Test File / Function:** `test/` (full suite), `test/features/accessibility_test.dart`, `supabase/functions/`
- **LOGAI Entry No.:** AI-027
- **Test Objective:** Confirm zero analyzer/format issues, un-skipped complaint release flow, `Enquiries` staff navigation, shared `EnquiryBox` state and Refresh control, `ReplyPage` comm logging (empty-reply guard, AI-only `onApproved`, `_busy` disable), zero overflow on `ReplyTemplatesPage` and `EnquiriesPage` at 200% scale, and >= 60% coverage.
- **Preconditions:** Dependencies fetched.
- **Test Steps:**
  1. Run `dart format --output=none --set-exit-if-changed .` and `flutter analyze --no-pub`.
  2. Run `flutter test --no-pub --coverage`.
  3. Run `deno test --allow-env supabase/functions/ai-reply-draft supabase/functions/admin-create-staff supabase/functions/admin-set-active supabase/functions/admin-reset-password`.
- **Expected Result:** Clean analyze/format, all Flutter tests pass with 0 skipped and >= 60% line coverage, all 32 Deno tests pass.
- **Actual Result:** Format 0 changed, analyze 0 issues, 209 passed / 0 skipped, 61.05% line coverage (`2814/4609`), 32/32 Deno tests passed. Live verified (on base commit `bbe5a3a`) on `vivo V2507A` (`10AFBH2K7M006Q4`) with `demo` and `owner` accounts (AI draft, comm log, Staff Enquiries, Owner `Release to reply flow` + `Released` status + `activity_log`).
- **Status:** Pass

## SUS-T01
- **Related FR-ID:** NFR-SUS-01
- **Feature / Module:** Accessibility (`LoginScreen`, `OrderListScreen`, `MenuScreen`, `ReplyPage`, `ComplaintsPage`)
- **Test Type:** Widget & Audit (Flutter)
- **Tester:** Muhammad Nasriq Bin Man
- **Date:** 9 Dec 2026
- **Build / Version:** `develop` (`c78be7f`, PR #46)
- **Device / Android Version:** Windows 11 (`flutter test --coverage`, `360x780` at `2.0x` text scale)
- **Test File / Function:** `test/features/accessibility_test.dart`, `lib/core/theme/theme.dart`
- **LOGAI Entry No.:** AI-012
- **Test Objective:** Verify WCAG AA contrast (`>= 4.5:1`), semantic/tooltip labels on primary controls, and zero overflow at `200%` text scaling.
- **Preconditions:** PR #46 merged into `develop` (`c78be7f`).
- **Test Steps:**
  1. Run `flutter test --no-pub --coverage`.
- **Expected Result:** `0` contrast fails, `0` unlabelled primary controls, `0` overflows at `200%` scale.
- **Actual Result:** `0 / 0 / 0` (`kOnPink` `5.46:1`, `#6B5F5B` hint `5.38:1`, `Show password` tooltip added, 56 Flutter tests passed, 1 skipped, `75.19%` coverage `909/1209`).
- **Status:** Pass

## SUS-T02
- **Related FR-ID:** NFR-SUS-02
- **Feature / Module:** Android release cold start-up time
- **Test Type:** Device (ADB)
- **Tester:** Muhammad Nasriq Bin Man
- **Date:** 8 Dec 2026
- **Build / Version:** `develop` (`c27c9f5`, release APK)
- **Device / Android Version:** `vivo V2507A` (Android 16)
- **Test File / Function:** `lib/main.dart`, `lib/app/router.dart`
- **LOGAI Entry No.:** AI-010
- **Test Objective:** Confirm cold start-up time is `<= 3 s` (`3000 ms`).
- **Preconditions:** Release APK installed on `vivo V2507A`.
- **Test Steps:**
  1. Run `adb shell am start -W -S` 3 times and average `TotalTime`.
- **Expected Result:** Average cold start `<= 3000 ms`.
- **Actual Result:** `315 ms`, `221 ms`, `217 ms` (`251 ms` avg).
- **Status:** Pass

## SUS-T03
- **Related FR-ID:** FR-SUS-01
- **Feature / Module:** Offline AI template fallback & complaint save `Retry`
- **Test Type:** Device (Airplane mode)
- **Tester:** Muhammad Nasriq Bin Man
- **Date:** 8 Dec 2026
- **Build / Version:** `develop` (`c27c9f5` + `INTERNET` release build)
- **Device / Android Version:** `vivo V2507A` (Android 16)
- **Test File / Function:** `lib/features/ai/presentation/reply_page.dart`, `lib/features/complaints/data/supabase_complaint_store.dart`
- **LOGAI Entry No.:** AI-008, AI-009
- **Test Objective:** Confirm offline AI drafting falls back to 3 local templates without crashing, and offline complaint flagging keeps the customer message with `Retry`.
- **Preconditions:** Device switched to airplane mode.
- **Test Steps:**
  1. Tap `Draft reply` offline; verify canned templates appear.
  2. Flag a complaint offline; verify message stays on screen with `Retry` (evidence: `sus_t03_offline.mp4`).
- **Expected Result:** `0` lost messages; template fallback appears within `<= 10 s`.
- **Actual Result:** Verified offline: `AI is unavailable. Use a template reply.` + 3 templates shown; complaint save failure kept message with `Retry`.
- **Status:** Pass

## SUS-T04
- **Related FR-ID:** NFR-SUS-03
- **Feature / Module:** 10-minute normal-use session data usage
- **Test Type:** Device (`dumpsys netstats`)
- **Tester:** Muhammad Nasriq Bin Man
- **Date:** 8 Dec 2026
- **Build / Version:** `develop` (`c27c9f5` + `INTERNET` release build)
- **Device / Android Version:** `vivo V2507A` (Android 16, `uid=10357`)
- **Test File / Function:** `supabase/functions/gemini-test/index.ts`, `lib/features/ai/data/ai_service.dart`
- **LOGAI Entry No.:** AI-009
- **Test Objective:** Confirm 10 minutes of normal use transfers `<= 2 MB`.
- **Preconditions:** Logged in on `vivo V2507A` (`uid=10357`).
- **Test Steps:**
  1. Record `dumpsys netstats` before and after 10 minutes of Order/Menu browsing and 4 AI drafts.
- **Expected Result:** Total bytes `<= 2 MB`.
- **Actual Result:** `40,190 B` (`39.25 KB` / `0.038 MB`: `25,418 rx + 14,772 tx B`).
- **Status:** Pass

## SUS-T05
- **Related FR-ID:** NFR-SUS-02
- **Feature / Module:** Android release APK size
- **Test Type:** Build (Android)
- **Tester:** Muhammad Nasriq Bin Man
- **Date:** 8 Dec 2026
- **Build / Version:** `develop` (`c27c9f5`)
- **Device / Android Version:** Windows 11 (`flutter build apk --release`)
- **Test File / Function:** `android/app/build.gradle.kts`
- **LOGAI Entry No.:** AI-010
- **Test Objective:** Reduce release APK below `30 MB` from the universal baseline.
- **Preconditions:** Clean release build on `develop`.
- **Test Steps:**
  1. Build universal release APK (`51.63 MB` baseline).
  2. Build with `flutter build apk --release --split-per-abi`.
- **Expected Result:** Per-ABI release APK `<= 30 MB`.
- **Actual Result:** `arm64-v8a` `18.03 MB` (`18,909,180 B`), `armeabi-v7a` `15.89 MB` (down from `51.63 MB` universal). *(Note: STD Table 11 numbers APK size as `SUS-T02` and cold start as `SUS-T05`; keep cross-referenced until final STD sync.)*
- **Status:** Pass

## TC-NAS-12
- **Related FR-ID:** FR-17, FR-AI-01, FR-AI-02
- **Feature / Module:** SRS/SDS v1.1 sync (`UI-14` merged into `UI-16`, server complaint guard, landline/`+60` redaction, Trash purge cron)
- **Test Type:** Unit, Widget & Deno
- **Tester:** Muhammad Nasriq Bin Man
- **Date:** 26 Dec 2026
- **Build / Version:** `fix/nasriq-v11-sync` (base `develop` `8d7dc8b`, PR #92)
- **Device / Android Version:** Windows 11 (Flutter & Deno local test runners)
- **Test File / Function:** `supabase/functions/ai-reply-draft/index_test.ts`, `test/features/ai/ai_service_test.dart`, `test/widget_test.dart`
- **LOGAI Entry No.:** AI-028
- **Test Objective:** Verify Staff access Enquiries from `Reply` (`UI-16`) without separate top-bar/sidebar entries, `ai-reply-draft` rejects complaints (`422`) before quota/Gemini unless `released: true`, landline (`082-123456`) and compact `+60123456789` redact cleanly, and full suite stays clean above 60% coverage.
- **Preconditions:** Clean branch `fix/nasriq-v11-sync` off `develop` (`8d7dc8b`).
- **Test Steps:**
  1. Run `dart format --output=none --set-exit-if-changed .`.
  2. Run `flutter analyze --no-pub`.
  3. Run `flutter test --no-pub --coverage`.
  4. Run `deno test --allow-env` across `ai-reply-draft`, `admin-create-staff`, `admin-set-active`, and `admin-reset-password`.
- **Expected Result:** Formatting clean, zero analyzer issues, all Flutter and Deno tests pass, line coverage `>= 60%`.
- **Actual Result:** Format clean (`93` files, `0` changed); `flutter analyze` `0` issues; Flutter `219/219` passed (`0` skipped), `60.87%` line coverage (`2897/4759`); Deno `33/33` passed (`17` `ai-reply-draft` + `6` `admin-create-staff` + `6` `admin-set-active` + `4` `admin-reset-password`).
- **Status:** Pass

## TC-ZUL-01
- **Related FR-ID:** Multiple FR modules (full regression)
- **Feature / Module:** Full Flutter application (Admin, Inventory, Loyalty, Menu and other feature tests)
- **Test Type:** Unit & Widget (Flutter)
- **Tester:** Mohd Zulirfan Bin Norul
- **Date:** 28 Dec 2026
- **Build / Version:** `test/add-feature-dialog-tests` (`d2361f8`)
- **Device / Android Version:** Windows 11 (`flutter test --coverage`)
- **Test File / Function:** `test/` (full Flutter test suite)
- **Test Objective:** Verify full regression test suite, maintain line coverage above 60%, and confirm zero Flutter analyzer issues.
- **Preconditions:** Latest `develop` merged into test branch (`d2361f8`).
- **Test Steps:**
  1. Run `flutter test --coverage`.
  2. Calculate line coverage from `coverage/lcov.info`.
  3. Run `flutter analyze`.
  4. Verify GitHub Actions checks.
- **Expected Result:** All Flutter tests pass, line coverage `>= 60%`, zero analyzer issues, and CI passes.
- **Actual Result:** Flutter `247/247` passed (`0` failed); `65.03%` line coverage (`3226/4961`); `flutter analyze` `0` issues; GitHub Actions passed.
- **Status:** Pass

## TC-ZUL-02
- **Related FR-ID:** FR-05, FR-15
- **Feature / Module:** Order receipt preview and PDF download
- **Test Type:** Functional (Windows Desktop)
- **Tester:** Mohd Zulirfan Bin Norul
- **Date:** 28 Dec 2026
- **Device / OS:** Windows 10
- **Test Objective:** Verify receipt preview and PDF download, including separate SST rate and SST amount.
- **Test Steps:**
  1. Open a completed order.
  2. Click Preview Receipt.
  3. Verify receipt details and SST calculation.
  4. Click Download PDF.
  5. Open the downloaded PDF and compare its figures with the preview.
- **Expected Result:** Receipt preview and PDF open successfully. SST rate and amount are displayed separately, and the grand total is correct.
- **Actual Result:** Preview and downloaded PDF opened successfully. Subtotal RM330.00, SST rate 6%, SST amount RM19.80, and grand total RM349.80. Figures matched.
- **Status:** Pass

## TC-NAS-13
- **Related FR-ID:** FR-AI-01, NFR-01
- **Feature / Module:** Live `ai-reply-draft` v2 20-question evaluation (with test product `gfgs` hidden)
- **Test Type:** Live API / AI Evaluation
- **Tester:** Muhammad Nasriq Bin Man
- **Date:** 28 Dec 2026
- **Build / Version:** `ai-reply-draft` v2 on `pdnhqcjlyszohoxnxzeg` (`develop` `d6a7304`)
- **Device / Environment:** Windows 11 invoking live Edge Function (`demo` staff token, 5 s pacing)
- **Test File / Function:** `supabase/functions/ai-reply-draft/index.ts` (STD Table 5.1 / PF-04)
- **LOGAI Entry No.:** AI-019, AI-028
- **Test Objective:** Re-run the 20-question English/Malay AI test set after hiding `gfgs` (`id=7`, `available=false`) so live drafts no longer mention test rows and remain within 10 s.
- **Preconditions:** `gfgs` hidden (`public_menu` returning only `Chocolate Cake` `id=3`); `demo` staff session active.
- **Test Steps:**
  1. Send `AI-Q01` through `AI-Q20` paced at 5 s to `ai-reply-draft` v2.
  2. Score each reply (1-3), check redaction (`RM 30` and `70`), latency, and `gfgs` mentions.
- **Expected Result:** `>= 80%` rated 2 or 3, all replies `<= 10 s`, financial amounts redacted, `0` mentions of `gfgs`.
- **Actual Result:** `20/20` drafts returned in `1.23 s` to `5.36 s` (`avg 2.39 s`); `15` rated 3, `5` rated 2, `0` rated 1 (`100%` usable); `RM 30` and `70` redacted to `[amount]`; `0` mentions of `gfgs`. (Note: later on 28 Dec, `id=7` was renamed from `gfgs` to `choc chip cookies`.)
- **Status:** Pass
