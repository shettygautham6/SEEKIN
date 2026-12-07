# TESTING.md — SEEKIN Verification & Test Log

## Customer shopping workflow follow-up — 2026-12-07

- `pnpm.cmd lint`: passed (exit 0).
- `pnpm.cmd test`: passed, 38 tests across 7 files; added return-item selection bounds test.
- `pnpm.cmd build`: passed in 1.06 s. Existing warning: lazy `model-viewer` chunk is 1,024.72 kB, above Vite's 650 kB advisory threshold.
- `SEEKIN_E2E_FIXTURES=1 pnpm.cmd test:e2e --workers 2`: passed 36/36 across desktop Chrome (1440x900) and mobile Chrome (320x640), 1.9m. Added order-detail test verifies current-stock reorder and explicit return line/quantity payload on both viewports.
- The fixture suite uses fake Supabase host/responses. It verifies frontend request behavior, not live account ownership/RLS, actual stock transactions, maps provider uptime/GPS permission, fulfilment, or payment processing.
- Vite emitted `Couldn't load preload assets` warnings during the fixture E2E navigation. The warning did not fail a test; its source remains unresolved and is tracked in `KNOWN_ISSUES.md`.

## Premium storefront and promotional media — 2026-12-07

- `pnpm.cmd lint`: pass, exit 0.
- `pnpm.cmd test`: pass, 37/37 across 7 files.
- `pnpm.cmd build`: pass (1.20 s); existing large lazy model-viewer chunk warning (1,024.72 kB).
- Playwright Chrome browser script `.ai/screenshots/capture-homepage.mjs`: 1440×900 and 390×844, 0 horizontal overflow, 3/3 campaign images loaded, 0 axe violations; mobile drawer route, desktop mega-menu and search overlay verified.
- Supabase/external requests were blocked by browser network restrictions; data-driven collections/search are unverified. One 404 console message was seen but not attributed. Full test suite not rerun; previous full attempt failed 14/34 as recorded in `TEST_REPORT.md`.


## Website completion audit

Autonomous implementation final local regression: `pnpm lint` passed with exit 0, `pnpm test` passed 25/25, `pnpm build` passed with the existing main chunk size warning (760.15 kB minified, 221.03 kB gzip), and the complete fixture-enabled Playwright suite passed 24/24 with two workers. The suite includes axe checks, eight homepage widths, reduced-motion, catalogue search, size/colour and bag, retail and wholesale checkout navigation, signed-in support submission, staff direct-link denial, and owner dashboard links. Browser development runs showed preload warnings. The JavaScript-only project has no TypeScript check script. An earlier full browser run with Playwright-owned Vite passed its 18 test bodies but timed out in Windows server teardown. Final run used a manually started fixture server and exited cleanly.

Real Supabase account provisioning, MFA, payments, support ticket ownership, private proof access, and scoped inventory authorization were not exercised. No live migrations or writes were run.

Local Playwright smoke with Supabase disabled passed 6/6 across desktop and 320 px mobile. Covered Admin login, Staff auth and route guards, and public storefront route navigation and 404. Data-backed catalogue, authenticated portal workflows and checkout were outside this run.

## Phase 3 Step 1 local checks

| Check | Result |
|---|---|
| `pnpm lint` | Passed, exit 0. |
| `pnpm test` | 25 passed across four files. |
| `pnpm build` | Passed. Vite reported its bundle-size warning. |
| Playwright with Supabase disabled, desktop and mobile | Six passed (Admin login, staff auth and guards, storefront routes). Two homepage cases timed out waiting for the heading because there was no storefront payload. Four seeded browse and checkout cases were excluded from this offline run. |
| Static migration checks | Confirmed finance guard literals in the migration chain, both wholesale quote markers in the local script, and absence of record deletion, truncation, or table drops in the new migration. |
| Database verification | Source review only. PostgreSQL execution, authenticated inventory and finance authorization, Storage policy behavior, and the deployed wholesale revision remain pending. |

## Phase 3 Step 2 live read-only evidence

PostgreSQL 17.12 client setup verified locally: `pg_dump`, `pg_dumpall`, `pg_restore`, and `psql` all reported version 17.12 from the installed client directory. No authenticated connection or database archive was tested.

2026-12-07: Manual execution conditionally approved for access hardening only. No staging environment was available. Backup and rollback captures, migration execution, post-migration read-only checks, separate ACL audit, and designated-account QA remain unconfirmed.

2026-12-07: Free-plan backup preparation documented. Client binaries were not found locally. No dump, file integrity result, or staging restore is verified. Second-project availability requires owner Dashboard confirmation.

Owner supplied the JSON matching [Block B](../PHASE_3_READ_ONLY_VERIFICATION.sql). The following results describe the observed database snapshot.

| Check | Result |
|---|---|
| Staff profile coverage and status | 1 eligible profile, 0 missing staff profiles, 0 status mismatches, and 1 active profile with an active staff record. |
| Active location-scoped staff | 0 active scoped staff and 0 active scoped staff without an active location. Assignment coverage has no eligible cases. Location-scoped authorization remains behaviorally unverified. |
| Sensitive overrides | Empty result for overrides of `inventory:read`, `catalogue:cost_read`, `finance:verify_payment`, and `finance:refund`. Effective role grants and runtime enforcement remain separate checks. |

The owner also supplied Block A findings: PostgreSQL 17.12 with phases 1–3 installed, latest wholesale markers present, cart limit 500, zero address cleanup matches, 56 permissions, RLS on all four checked tables, and no legacy admin policies. Finance guards and owner-only role grants are present, with anonymous EXECUTE still effective for both RPCs. The inventory and proof policies retain the older permissions. Bucket privacy matches expectations. The access-hardening version is absent. The follow-up migration was statically reviewed. No staging or live migration was run, and authenticated behavior remains unverified.

**Last updated:** 2026-12-05T12:52:00+05:30 (historical runs below)

## Verified Runs (After Final Edit)
| Suite | Command | Status | Observed Output / Notes |
|---|---|---|---|
| Studio Product SVG Assets | `node upgrade-product-svgs.mjs` + banner `&amp;` fix | `PASS` | `25` upgraded product SVGs + `4` banner SVGs XML-escaped (`banner-{1,3,4,6}.svg`); `20/20` rendered cleanly on `/` |
| ESLint (JS/JSX) | `pnpm lint` | `PASS` | `eslint .` exited 0 (**0 errors, 0 warnings**) (`2026-12-05T12:16:53+05:30`) |
| Unit Tests (Vitest) | `pnpm test` | `PASS` | `4` files, **25/25 passed** (`staff.test.js` 3, `storefront.test.js` 8, `settings.test.js` 6, `core.test.js` 8) in `370ms` |
| Production Bundle (Vite) | `pnpm build` | `PASS` | `vite build` exited 0 in `780ms` |
| Playwright E2E + axe-core (`desktop-chrome` 1440px & `mobile-320` 320px) | `pnpm test:e2e` (`channel: "chrome"`) | `PASS` | **12/12 passed in 14.7s**: Storefront, Admin login, Consumer `/checkout` vs Wholesale `/b2b/checkout`, and Staff auth/guard routes (`/staff/login`, `/staff/activate`, `/staff/forgot-password`, `/staff/access-denied`, `/staff/dashboard` redirect) pass zero overflow + `0` axe-core violations. |
| SQL Dollar-Quote Integrity | `Select-String -Path database_setup.sql,database_phase2_storefront.sql,checkout_settings_fix.sql,wholesale_checkout_and_address_fix.sql,phase_3_staff_panel_upgrade.sql -Pattern 'AS \$[^$]'` | `PASS` | `0` malformed single-dollar PL/pgSQL headers across all SQL files |
| Live Supabase Settings & Checkout Quote RPCs | `app_inspect_checkout_settings`, `storefront_get_home_payload`, `storefront_check_pincode`, `storefront_quote_checkout` (`2026-12-05T10:02:01+05:30`) | `PASS` | All returned HTTP `200`. `ready: true`, `gst_confirmed: true`, `shipping_confirmed: true`, `return_policy_confirmed: true`. Below threshold (`₹249` on `560001`): `shipping_paise: 4900`, `total_paise: 29800`, `cod_available: true`, `eta: 3-7d`, `tax_paise: 0` (`is_gst_registered: false`). Above threshold (`₹4,999` on `560100`): `shipping_paise: 0`, `total_paise: 499900`, `cod_available: false`. |
| Built-In Browser Live Storefront Audit | Browser agent on `http://localhost:5173/` | `PARTIAL` | Earlier run verified `/`, `/shop` (87 products), `/product/seekin-pro-laces-demo` + `Add to Bag`, `/offers`, `/track-order`, `/help`, `/checkout` settings blocker, `/admin/login`. Post-edit `375px`/`320px` check hit subagent `RESOURCE_EXHAUSTED` (429). |
| Playwright E2E + axe-core | `pnpm test:e2e` | `FAILED (Env)` | `chrome-headless-shell.exe` not installed locally (`pnpm exec playwright install` required) |
# 2026-12-07 product media verification

Latest checks: `pnpm.cmd lint` passed; `pnpm.cmd test` passed (36/36); `pnpm.cmd build` passed with the existing oversized lazy 3D viewer chunk warning. Playwright attempt was **14 passed / 20 failed**, not a pass: fixture server termination, mobile-project setup failures, and two desktop assertion failures are recorded in [TEST_REPORT.md](TEST_REPORT.md). No live Supabase write or Storage upload was performed.

