# Mawar Cake House App

TMA3084 Software Engineering Laboratory, UNIMAS, Semester 1, 2026/2027.
Group G01 T03, team **Ventora**.
Client: Mawar Cake House, Aiman Mall, Kota Samarahan.

An app for Mawar Cake House staff and owner (Android, Windows, and web). It records cake orders, deposits and order status, keeps the menu and availability up to date, tracks loyalty points by phone number, drafts replies to customer questions that staff check before sending, and flags complaints to the owner.

## Team

| Name | TSPi role | Owns | GitHub |
|---|---|---|---|
| Adam Zackery bin Mohammad | Team Leader | FR-11, FR-12, FR-AI-03 | [@AZ-Stacker](https://github.com/AZ-Stacker) |
| Mohammad Faqrullah bin Rabaee | Planning Manager and Client Liaison | FR-01, FR-03, FR-04, FR-07 | [@mohammadfaqrullah](https://github.com/mohammadfaqrullah) |
| Md Habibullah Habib | Development Manager | FR-02, FR-06, FR-08 | [@hu2602277-code](https://github.com/hu2602277-code) |
| Mohammad Zulirfan Bin Norul | Quality/Process Manager | FR-05, FR-09, FR-10 | [@TheCruelz](https://github.com/TheCruelz) |
| Muhammad Nasriq Bin Man | Support Manager (backend and AI) | FR-17, FR-20, FR-AI-01, FR-AI-02 | [@Boci0](https://github.com/Boci0) |

## Tech

- Flutter (Android and Windows)
- Supabase: Postgres database, Auth for owner/admin/staff username login, and Edge Functions (`ai-reply-draft`, `admin-create-staff`, `admin-set-active`, `admin-delete-staff`, `admin-set-role`, `admin-reset-password`)
- Google Gemini API (`gemini-3.5-flash-lite`), called only from the Supabase Edge Function, never from the app

## Run it

```bash
flutter pub get
flutter run            # Android phone or emulator
flutter run -d chrome  # quick check in Chrome on a laptop
```

Sign in with a staff, admin, or owner username from Supabase (see [Backend: Supabase](docs/BACKEND_SUPABASE.md)). Current screens cover role-based sign-in (FR-11), Orders, Payments, Menu, Stock, Points, Vouchers, Reply & Templates (FR-AI-01, FR-20), Enquiries (FR-17), Complaints (FR-AI-02), Notifications (FR-21), and Admin (FR-11, FR-12).

## Test it

```bash
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test --coverage
deno test --allow-env supabase/functions/ai-reply-draft
deno test --allow-env supabase/functions/admin-create-staff
deno test --allow-env supabase/functions/admin-set-active
```

## How we work

- `main` and `develop` are protected. Work on a branch from `develop` and open a pull request.
- Each pull request needs 1 approval and a passing "Analyze, test, coverage" check. The author does not merge their own pull request.
- Branch names and commit messages: see [Git Flow and team rules](docs/GIT_FLOW.md).
- Tasks live in the repo [Issues](https://github.com/ventora-team/tma3084-ventora/issues) and [Ventora Sprint Board](https://github.com/orgs/ventora-team/projects/1).

## Docs

- [e-Archive Index](docs/E_ARCHIVE.md)
- [User Manual](docs/USER_MANUAL.md)
- [Git Flow and team rules](docs/GIT_FLOW.md)
- [Backend: Supabase](docs/BACKEND_SUPABASE.md)
- [AI Usage Log (LOGAI)](docs/LOGAI.md)
- [Defect Log (LOGD)](docs/LOGD.md)
- [Test Log (LOGTEST)](docs/LOGTEST.md)

## Milestones

| Milestone | Due |
|---|---|
| M1 Proposal and pitch | 17 Oct 2026 (done) |
| M2 Requirement Specification (SRS) | Week 9, 16 to 22 Nov 2026 (done) |
| M3 Design and implementation | Week 13, 14 to 20 Dec 2026 |
| M4 Testing, release v1.0.0 and presentation | Week 15, 28 Dec 2026 to 2 Jan 2027 |

Final submission: Saturday, 2 January 2027, 10:00 PM.
