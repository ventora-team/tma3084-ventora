# Test Log (LOGTEST)

Executed test records for Mawar Cake House App (G01 T03, Ventora).

## Summary

| Test ID | Related FR-ID | Module | Type | Tester | Date | Status |
|---|---|---|---|---|---|---|
| TC-NAS-01 | FR-AI-01 | `gemini-test` Edge Function | Unit (Deno) | Nasriq | 2026-12-08 | Pass (14/14) |
| TC-NAS-02 | FR-11 | `admin-create-staff` & `admin-set-active` | Unit (Deno) | Nasriq | 2026-12-08 | Pass (12/12) |
| TC-NAS-03 | FR-AI-01, FR-AI-02 | AI service, ComplaintBox, Reply & Complaints UI | Unit & Widget (Flutter) | Nasriq | 2026-12-08 | Pass (53/53 active, 1 skipped; 72.85% coverage) |
| TC-NAS-04 | FR-AI-01, FR-AI-02 | Live Supabase `complaints` RLS (anon) & `gemini-test` v11 | Integration (Live) | Nasriq | 2026-12-07 | Pass |
| TC-NAS-05 | FR-AI-02 | Live Supabase authenticated RLS (`demo` vs `owner`) | Integration (Live) | Nasriq | Pending | Not Run |
| TC-NAS-06 | FR-AI-01 (AI-07, NFR-01) | 20-question AI draft quality (`notes/test-ai-quality.ps1`) | Integration (Live) | Nasriq | Pending | Not Run |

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
