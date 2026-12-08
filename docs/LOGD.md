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
