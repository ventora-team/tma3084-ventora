# Defect Log (LOGD)

Recorded defects found and resolved during development and testing (G01 T03, Ventora).

## Summary

| Defect ID | Summary | Related FR-ID | Severity | Status | Assigned to |
|---|---|---|---|---|---|
| DEF-001 | `gemini-flash-latest` hung > 20 s due to default thinking tokens | FR-AI-01 | High | Closed | Nasriq |
| DEF-002 | Flutter web build blocked on `gemini-test` by `OPTIONS` 405 CORS error | FR-AI-01 | Medium | Closed | Nasriq |
| DEF-003 | Signup trigger accepted `owner` role from client metadata; column grants blocked owner updates | FR-11 | High | Closed | Nasriq |
| DEF-004 | `main` CI APK build failed on Flutter 3.50 (AGP 9.1.0 / Gradle 9.3.1 too old) | Build / CI | High | Closed | Nasriq |
| DEF-005 | `flutter analyze` failed on Flutter 3.50 due to `material.dart` deprecation and empty `lcov` glob | Build / CI | Medium | Closed | Nasriq |
| DEF-006 | `complaints` `.insert().select()` failed staff `INSERT`-only RLS and PostgREST join had ambiguous FK | FR-AI-02 | High | Closed | Nasriq |
| DEF-007 | Android release APK failed Supabase login (`INTERNET` permission missing) | FR-11 | High | Closed | Nasriq |
| DEF-008 | `SUS-T01` contrast failures, missing password toggle tooltip, and `200%` text-scale overflows | NFR-SUS-01 | Medium | Closed | Nasriq |
| DEF-009 | Landline phone numbers (e.g. `082-123456`) missed by initial mobile-only redaction regex | FR-AI-01 | Medium | Closed | Nasriq |
| DEF-010 | `ReplyTemplatesPage` `Edit`/`Delete` row overflowed 37 px horizontally at 200% text scale | FR-20 | Minor | Closed | Nasriq |
| DEF-011 | Server-side `ai-reply-draft` lacked complaint keyword check (contradicting SDS 6.2) | FR-AI-01 / FR-AI-02 | Major | Closed | Nasriq |

---

## DEF-001
- **Title / Summary:** `gemini-flash-latest` timed out (> 20 s) in `gemini-test`
- **Reported by:** Nasriq (`@Boci0`)
- **Date reported:** 14 Nov 2026
- **Related FR-ID:** FR-AI-01 (NFR-01)
- **Related Test ID:** TC-NAS-01
- **GitHub Issue:** #11 (PR #18, PR #19)
- **Steps to Reproduce:**
  1. Sign in as active staff and invoke `gemini-test` with a customer question.
  2. Wait for upstream response from `gemini-flash-latest`.
- **Expected Result:** Draft reply returned within 10 s.
- **Actual Result:** Upstream Gemini call exceeded 20 s (504/503) while network RTT to Google was ~20 ms.
- **Defect Environment:** Supabase Edge Function `gemini-test` v1-v6
- **Severity:** High
- **Priority:** High
- **Status:** Closed
- **Assigned to:** Nasriq
- **Date fixed:** 17 Nov 2026
- **Fix / Resolution Notes:** Pinned `gemini-3.5-flash-lite` (answers in ~1.5 s without thinking settings) and set a 7.5 s Edge Function fetch timeout (`10 s` client timeout).
- **Retest Result:** Pass (live test 17 Nov 2026, PR #19 merged `c504ebe`)

## DEF-002
- **Title / Summary:** Chrome web app blocked from calling `gemini-test` (`OPTIONS` 405)
- **Reported by:** Nasriq (`@Boci0`)
- **Date reported:** 19 Nov 2026
- **Related FR-ID:** FR-AI-01
- **Related Test ID:** TC-NAS-01, TC-NAS-04
- **GitHub Issue:** #11 (PR #21)
- **Steps to Reproduce:**
  1. Serve `flutter build web` locally in Chrome.
  2. Tap `Draft reply`.
- **Expected Result:** Browser preflight `OPTIONS` succeeds and `POST` returns a draft.
- **Actual Result:** `gemini-test` rejected `OPTIONS` with `405 Use POST` and lacked CORS headers.
- **Defect Environment:** Chrome web build against `gemini-test` v7
- **Severity:** Medium
- **Priority:** High
- **Status:** Closed
- **Assigned to:** Nasriq
- **Date fixed:** 19 Nov 2026
- **Fix / Resolution Notes:** Added `OPTIONS` handler (`200`) and `Access-Control-Allow-Origin: *` headers on all JSON responses in `gemini-test/index.ts`.
- **Retest Result:** Pass (Deno test + live `OPTIONS` check `200`, v8 and v11)

## DEF-003
- **Title / Summary:** Initial `profiles` trigger allowed signup metadata to set `owner` role
- **Reported by:** Nasriq (`@Boci0`)
- **Date reported:** 14 Nov 2026
- **Related FR-ID:** FR-11
- **Related Test ID:** PGlite migration check
- **GitHub Issue:** PR #18
- **Steps to Reproduce:**
  1. Create an auth user with `raw_user_meta_data` containing `role: "owner"`.
- **Expected Result:** New accounts always start as inactive `staff`.
- **Actual Result:** Initial trigger read `role` from signup metadata.
- **Defect Environment:** Supabase Postgres migration (`20261114042351_core_tables.sql`)
- **Severity:** High
- **Priority:** High
- **Status:** Closed
- **Assigned to:** Nasriq
- **Date fixed:** 14 Nov 2026
- **Fix / Resolution Notes:** Updated trigger to force `role = 'staff'`, `active = false` on signup, and added a trigger guard blocking non-owner role/active changes.
- **Retest Result:** Pass (PGlite + PR #18 merged `f71da47`)

## DEF-004
- **Title / Summary:** `main` CI `Build APK` failed due to older AGP and Gradle versions
- **Reported by:** Nasriq (`@Boci0`)
- **Date reported:** 20 Nov 2026
- **Related FR-ID:** Build / CI
- **GitHub Issue:** PR #24
- **Steps to Reproduce:**
  1. Push merge to `main` triggering `Build APK` in `.github/workflows/ci.yml`.
- **Expected Result:** `flutter build apk --release` builds `app-release.apk`.
- **Actual Result:** Flutter 3.50.1 on CI rejected AGP 9.1.0 / Gradle 9.3.1.
- **Defect Environment:** GitHub Actions `ubuntu-latest`, Flutter 3.50.1
- **Severity:** High
- **Priority:** High
- **Status:** Closed
- **Assigned to:** Nasriq
- **Date fixed:** 23 Nov 2026
- **Fix / Resolution Notes:** Upgraded AGP to 9.1.1 and Gradle to 9.5.0 via `hotfix/android-build-versions` (PR #24).
- **Retest Result:** Pass (PR #24 merged into `main` `5a3d100`, release APK built cleanly)

## DEF-005
- **Title / Summary:** Flutter 3.50 CI failed on `material.dart` deprecation and `lcov` empty pattern
- **Reported by:** Nasriq (`@Boci0`)
- **Date reported:** 20 Nov 2026
- **Related FR-ID:** Build / CI
- **GitHub Issue:** PR #21
- **Steps to Reproduce:**
  1. Run `flutter analyze` and `lcov --remove` in GitHub Actions on Flutter 3.50.
- **Expected Result:** Analyzer and coverage checks pass.
- **Actual Result:** `package:flutter/material.dart` flagged deprecated for `material_ui`; `lcov` failed when `*.g.dart` matched zero files.
- **Defect Environment:** GitHub Actions `ubuntu-latest`, Flutter 3.50
- **Severity:** Medium
- **Priority:** High
- **Status:** Closed
- **Assigned to:** Nasriq
- **Date fixed:** 20 Nov 2026
- **Fix / Resolution Notes:** Switched imports to `package:material_ui/material_ui.dart` and added `--ignore-errors unused` to `lcov --remove` in `ci.yml`.
- **Retest Result:** Pass (`Analyze, test, coverage` green on PR #21 and subsequent PRs)

## DEF-006
- **Title / Summary:** Staff complaint insert with `.select()` failed RLS and `profiles` join was ambiguous
- **Reported by:** Nasriq (`@Boci0`)
- **Date reported:** 1 Dec 2026
- **Related FR-ID:** FR-AI-02
- **Related Test ID:** TC-NAS-03, TC-NAS-04
- **GitHub Issue:** #12 (PR #40)
- **Steps to Reproduce:**
  1. Insert into `public.complaints` as staff using `.insert(...).select()`.
  2. Query `complaints` joined with `profiles` when both `flagged_by_id` and `handled_by` reference `profiles`.
- **Expected Result:** Staff insert succeeds without `SELECT` privilege; owner fetch resolves flagger profile.
- **Actual Result:** Chained `.select()` requires `SELECT` RLS; unnamed FKs break PostgREST embed.
- **Defect Environment:** `SupabaseComplaintStore` & `20261201000000_complaints.sql`
- **Severity:** High
- **Priority:** High
- **Status:** Closed
- **Assigned to:** Nasriq
- **Date fixed:** 1 Dec 2026
- **Fix / Resolution Notes:** Removed `.select()` after `.insert()` in `SupabaseComplaintStore.add`, and named FKs `complaints_flagged_by_fkey` and `complaints_handled_by_fkey` in migration SQL.
- **Retest Result:** Pass (PR #40 merged `712a6b3`, migration applied live 7 Dec 2026)

## DEF-007
- **Title / Summary:** Android release APK failed Supabase login (`Wrong username or password.`)
- **Reported by:** Nasriq (`@Boci0`)
- **Date reported:** 8 Dec 2026
- **Related FR-ID:** FR-11
- **Related Test ID:** SUS-T02, SUS-T04
- **GitHub Issue:** PR #45
- **Steps to Reproduce:**
  1. Build `flutter build apk --release` and install on `vivo V2507A`.
  2. Attempt to sign in with valid credentials.
- **Expected Result:** Release APK connects to Supabase Auth and signs in.
- **Actual Result:** Auth call fails because `src/main/AndroidManifest.xml` lacked `android.permission.INTERNET` (only `src/debug/AndroidManifest.xml` had it).
- **Defect Environment:** Release APK on `vivo V2507A` (Android 16)
- **Severity:** High
- **Priority:** High
- **Status:** Closed
- **Assigned to:** Nasriq
- **Date fixed:** 8 Dec 2026
- **Fix / Resolution Notes:** Added `<uses-permission android:name="android.permission.INTERNET" />` to `android/app/src/main/AndroidManifest.xml`.
- **Retest Result:** Pass (PR #45 merged `1cb7a57`; live login and `uid=10357` traffic verified on `vivo V2507A`)

## DEF-008
- **Title / Summary:** `SUS-T01` contrast failures, missing password toggle tooltip, and `200%` text-scale overflows
- **Reported by:** Nasriq (`@Boci0`)
- **Date reported:** 8 Dec 2026
- **Related FR-ID:** NFR-SUS-01
- **Related Test ID:** SUS-T01
- **GitHub Issue:** PR #46
- **Steps to Reproduce:**
  1. Audit `mawarTheme()` and `LoginScreen` colors for WCAG 2.2 AA (`>= 4.5:1`).
  2. Pump `LoginScreen`, `OrderListScreen`, `MenuScreen`, and `ReplyPage` at `360x780` with `TextScaler.linear(2.0)`.
- **Expected Result:** `0` contrast fails, `0` unlabelled controls, `0` RenderFlex overflows.
- **Actual Result:** `2` contrast fails (`#FFFFFF` on `#D27A8E` = `3.04:1`, `#7A6E6A` hint on `#F3EFEA` = `4.30:1`), `1` missing tooltip on password toggle, and `4` `200%`-scale overflows (`LoginScreen`, `OrderListScreen`, `MenuScreen`, `ReplyPage`).
- **Defect Environment:** Flutter app on `develop` (`c27c9f5`)
- **Severity:** Medium
- **Priority:** High
- **Status:** Closed
- **Assigned to:** Nasriq
- **Date fixed:** 8 Dec 2026
- **Fix / Resolution Notes:** Added `kOnPink` (`5.46:1`) and `#6B5F5B` (`5.38:1`), `Show password`/`Hide password` tooltip, and responsive wrapping/scrolling across primary flows with `test/features/accessibility_test.dart`.
- **Retest Result:** Pass (PR #46 merged `c78be7f`; `0/0/0` in `accessibility_test.dart`)

## DEF-009
- **Title / Summary:** Malaysian landline numbers (e.g. `082-123456`) missed by initial phone redaction regex
- **Reported by:** Nasriq (`@Boci0`)
- **Date reported:** 22 Dec 2026
- **Related FR-ID:** FR-AI-01 (NFR-AI-04)
- **Related Test ID:** TC-NAS-07, TC-NAS-08
- **GitHub Issue:** #11 (PR #66)
- **Steps to Reproduce:**
  1. Pass a customer message containing a Malaysian landline such as `082-123456` into `stripPhoneNumbers()`.
- **Expected Result:** Phone number is replaced with `[phone]` before reaching Gemini.
- **Actual Result:** Mobile-only regex skipped regional landline prefixes (`03` to `09`).
- **Defect Environment:** `lib/features/ai/data/ai_service.dart` and `supabase/functions/ai-reply-draft/index.ts`
- **Severity:** Medium
- **Priority:** High
- **Status:** Closed
- **Assigned to:** Nasriq
- **Date fixed:** 22 Dec 2026
- **Fix / Resolution Notes:** Expanded `_phonePattern` (Dart) and `stripPhoneNumbers` (TypeScript) to match both mobile (`1\d`) and landline (`[3-9]\d?`) numbers with optional `+60` prefix.
- **Retest Result:** Pass (PR #66 merged `eefc309`; TC-NAS-07 16/16 and TC-NAS-08 10/10)

## DEF-010
- **Title / Summary:** `ReplyTemplatesPage` `Edit`/`Delete` row overflowed 37 px horizontally at 200% text scale
- **Reported by:** Nasriq (`@Boci0`)
- **Date reported:** 26 Dec 2026
- **Related FR-ID:** FR-20 (NFR-SUS-01)
- **Related Test ID:** TC-NAS-11
- **GitHub Issue:** #69 (PR #92)
- **Steps to Reproduce:**
  1. Pump `ReplyTemplatesPage` at `360x780` with `TextScaler.linear(2.0)`.
- **Expected Result:** `0` RenderFlex overflows.
- **Actual Result:** The `Edit`/`Delete` action row overflowed horizontally by 37 px.
- **Defect Environment:** Flutter app `ReplyTemplatesPage`
- **Severity:** Minor
- **Priority:** Medium
- **Status:** Closed
- **Assigned to:** Nasriq
- **Date fixed:** 26 Dec 2026
- **Fix / Resolution Notes:** Replaced `Row` with `Wrap` for the action buttons and set `isExpanded: true` on 4 dropdowns in PR #92.
- **Retest Result:** Pass (PR #92 merged `8d7dc8b`; 209/209 Flutter tests, 0 overflows at 200% scale)

## DEF-011
- **Title / Summary:** Server-side `ai-reply-draft` lacked complaint keyword check (contradicting SDS 6.2)
- **Reported by:** Nasriq (`@Boci0`)
- **Date reported:** 26 Dec 2026
- **Related FR-ID:** FR-AI-01, FR-AI-02
- **Related Test ID:** TC-NAS-12, TC-NAS-13
- **GitHub Issue:** #11, #12 (PR #93)
- **Steps to Reproduce:**
  1. Call `ai-reply-draft` directly with a complaint message (e.g. refund/spoilt cake) and without `released: true`.
- **Expected Result:** Server refuses with HTTP `422` before consuming quota or calling Gemini.
- **Actual Result:** Only the client UI checked complaint keywords; direct calls could still reach Gemini.
- **Defect Environment:** Supabase Edge Function `ai-reply-draft`
- **Severity:** Major
- **Priority:** High
- **Status:** Closed
- **Assigned to:** Nasriq
- **Date fixed:** 26 Dec 2026
- **Fix / Resolution Notes:** Added server-side complaint keyword guard returning HTTP `422` before quota check and Gemini call unless `released === true` (PR #93).
- **Retest Result:** Pass (PR #93 merged `e420509`; `ai-reply-draft` v2 live 20/20 on 28 Dec, `deno test` 17/17)
