# PROGRESS.md — SEEKIN Phase 1 Progress

**Status:** Phase 2 Storefront, Manual Razorpay UPI Workflow (Demo Mode), Admin Route Partition (`/admin/*`), Admin UPI Verification Queue & Paid-Revenue Guard Implemented; `PHASE_2_COMPLETION_REPORT.md` delivered. Awaiting local Playwright Chromium install (`pnpm test:e2e`), post-edit mobile `320px`/`375px` re-check, and Owner Settings confirmation in `/admin/settings` to complete live checkout E2E testing.

## Task Milestone Summary
| Task | Description | Status | Evidence / Gate |
|---|---|---|---|
| `A1` | Repository, `ref/`, `.ai/` & conflict audit + plan | `DONE` | Audit delivered; owner authorized `continue`. |
| `A2` | Consolidated `database_setup.sql`, `DATABASE_SETUP_GUIDE.md` & React+Vite+JS setup | `DONE` | `pnpm lint` (0 err/warn), `pnpm test` (8/8), `pnpm build` (749ms). |
| `A3` | **Manual Gate:** Owner executes `database_setup.sql` in Supabase & verifies | `DONE` | Schema columns (`profiles`, `roles.code`, `schema_versions`) confirmed matching `database_setup.sql`. |
| `SEED-1` | Generate local SVG assets (`public/demo-assets/`) & standalone `demo_seed.sql` | `DONE` | 33 SVGs + `demo_seed.sql` generated; `pnpm lint`, `pnpm test` (8/8), `pnpm build` exit 0. |
| `SEED-2` | **Manual Gate:** Owner executes `demo_seed.sql` & runs verification queries | `DONE` | `1A` counts (`102` demo products, `603` variants, `301` demo orders, `1081` movements) & `1B` (`0` negative balances, `0` stock mismatches) verified. |
| `A4`–`A10` | Admin Modules A–H UI & RPC verification | `PARTIAL` | Code built & `/login` verified in browser; live Admin MFA/CRUD interactive verification ongoing (will preserve under `/admin/*` in Phase 2). |
| `P2-01` | Phase 2 v2.0 Audit, QR/payment/reconciliation inspection & contracts | `DONE` | Audit delivered; Owner replied `continue` (`2026-12-04`). |
| `P2-02` | **Manual Gate:** Phase 2 SQL contract (`database_phase2_storefront.sql`) & baseline sync | `PARTIAL` | Owner reported `done continue` and 6 storefront RPCs returned `HTTP 200` in live browser; Section 10 verification query outputs pending paste. |
| `P2-03`–`P2-04` | Route partition (`/admin/*`), Storefront shell, i18n (`en`/`hi`/`kn`), Homepage, Catalogue & PDP | `DONE` | Verified live against Supabase RPCs (`storefront_get_home_payload`, `storefront_browse_products`, `storefront_get_product_detail`), Add to Bag drawer, and `/admin/login`. |
| `P2-05`–`P2-07` & `P2-06B` | Auth/Account/Cart, Trusted Checkout, Manual UPI + Admin Verification/Reconciliation, Orders/Reviews | `PARTIAL` | All code, `storefront.test.js` (4/4), `/offers`, `/track-order`, `/help`, `/checkout` settings gate, and `dist/` QR/link leak checks pass; live order placement & Admin UPI verification await `/admin/settings` confirmation. |
| `P2-08` | Final Lint/Unit/Build, Browser Smoke, E2E/a11y & `PHASE_2_COMPLETION_REPORT.md` | `PARTIAL` | `pnpm lint` (0), `pnpm test` (12/12), `pnpm build` (716ms) pass; `pnpm test:e2e` blocked on missing local Chromium binary and mobile re-check hit browser 429 quota. |

## Database & Verification Tracking (Separate Statuses per §7/§8)
- **Consolidated SQL Baseline (`database_setup.sql`):** Synchronized with `2.0.0-phase2` for fresh installs (`DO NOT RE-RUN ON LIVE DB`).
- **Demo Seed SQL (`demo_seed.sql`):** Executed & Verified (`1A` + `1B` `0` mismatches).
- **Phase 2 Upgrade SQL (`database_phase2_storefront.sql`):** Owner confirmed & 6 public RPCs verified `HTTP 200` live; Section 10 SQL Editor query output not yet pasted.
- **Storefront & Manual UPI Implementation (`P2-03`–`P2-08`):** Code & unit/build/smoke checks delivered (`PHASE_2_COMPLETION_REPORT.md`); authenticated checkout/UPI/E2E tests pending Owner Settings & local Chromium install.
