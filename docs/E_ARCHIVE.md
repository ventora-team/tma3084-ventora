# TMA3084 e-Archive: Mawar Cake House App (Team Ventora)

UNIMAS TMA3084 Software Engineering Laboratory, Semester 1, 2026/2027.
Group G01, Team T03 (**Ventora**). Client: Mawar Cake House, Aiman Mall, Kota Samarahan.
Lecturer: Ts. Nurfauza Jali (`@jnurfauza`).

Per the course ESD assessment brief (Table 5, `e-Archive (GitHub repository and release)` due **before 10 January 2027**), this page indexes the repository, release artifacts, process evidence, and final deliverables.

## 1. Repository & Access
- **GitHub Repository:** https://github.com/ventora-team/tma3084-ventora (`PUBLIC`)
- **Lecturer Access:** `@jnurfauza` added as collaborator (`read`)
- **Sprint Board:** https://github.com/orgs/ventora-team/projects/1
- **Issues & PR History:**
  - Issues: https://github.com/ventora-team/tma3084-ventora/issues
  - Pull Requests: https://github.com/ventora-team/tma3084-ventora/pulls
- **CI/CD Workflow Runs:** https://github.com/ventora-team/tma3084-ventora/actions (`.github/workflows/ci.yml`)

## 2. Release & Live Deployment
- **Releases (`v1.0.0` APK + User Manual PDF):** https://github.com/ventora-team/tma3084-ventora/releases *(pending `develop` -> `main` merge, `v1.0.0` tag, and Android APK upload before 10 Jan 2027)*
- **Customer QR Menu (static web):** https://benevolent-elf-19fcbc.netlify.app/ *(Netlify; `qr-menu/` source in this repo)*
- **Supabase Backend:** Project ref `pdnhqcjlyszohoxnxzeg` (Singapore, free plan; no secrets or API keys stored in this repo)

## 3. Source Code & Tests
- **Flutter app:** [`lib/`](../lib/) (`main.dart`, `features/` for orders, menu, inventory, loyalty/vouchers, enquiries, templates, complaints, AI reply drafts, admin, notifications)
- **Database migrations & Edge Functions:** [`supabase/migrations/`](../supabase/migrations/) (43 migrations live through `20261227100000`) and [`supabase/functions/`](../supabase/functions/) (`ai-reply-draft`, `admin-*`; `staff-login` v3 is deployed live, source not in this repo)
- **Automated tests:** [`test/`](../test/) (`develop` `13d25bb`: `252/252` Flutter tests passing, `64.64%` line coverage, `3247/5023`; `deno test --allow-env --allow-net`: `37/37` across 5 tested Edge Functions)
- **Static QR menu page:** [`qr-menu/`](../qr-menu/)

## 4. In-Repo Documentation & Process Logs
- [User Manual](USER_MANUAL.md)
- [Backend: Supabase (API, Schema, Deployment)](BACKEND_SUPABASE.md)
- [Git Flow & Team Rules](GIT_FLOW.md)
- [AI Usage Log (LOGAI)](LOGAI.md)
- [Defect Log (LOGD)](LOGD.md)
- [Test Log (LOGTEST)](LOGTEST.md)

## 5. External Final Submission Deliverables
*(Attach PDFs to the `v1.0.0` GitHub Release and/or upload the final package on eLEAP by Saturday, 2 January 2027, 10:00 PM.)*

- Final signed **SRS**, **SDS**, **STD**, **User Manual**, **Technical Manual**
- **Proposal** (`v1.0` / `v1.1`), **Team Charter**, **Client Approval & Meeting Minutes**, **Signed Client Sign-Off Form**
- **Sustainability Impact Statement** (`v1.0` / `v2.0` with measured results) & **Team ESD Reflection** (1-2 pages)
- **TSPi Workbook** (Excel Online): https://unimas-my.sharepoint.com/:x:/g/personal/105260_siswa_unimas_my/cQrPr08xOctFR5hFbOmpFAOYEgUDw3qOmKFJzpdnIYuj1oVAdw
- **Presentation Slide Handout** & **Demo Video** (if required by final instruction)
- **Completed Final Submission Checklist** (Table 11, 17 partitions)

## 6. Release Checklist (for `v1.0.0` e-Archive Tag)
- [x] Merge pending PRs (`#105`, `#106`, `#107` merged 30 Dec 2026; `#87` closed unmerged) into `develop`
- [ ] Merge `develop` into `main`
- [ ] Tag `v1.0.0` on `main` and publish GitHub Release
- [ ] Attach installable Android APK (`--split-per-abi` recommended) and final PDFs to the `v1.0.0` release
- [ ] Confirm `e-Archive` link (`https://github.com/ventora-team/tma3084-ventora/releases/tag/v1.0.0`) works in an incognito browser
