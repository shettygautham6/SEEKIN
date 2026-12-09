# TASKS.md — SEEKIN Phase 1 Admin Panel & Database Backlog

## Premium storefront continuation - 2026-12-09

| Task | Status | Evidence / remaining dependency |
|---|---|---|
| Refine customer-facing header labels and disclosure | DONE LOCALLY | Desktop browser shows New arrivals, Sneakers, Accessories, SEEKIN Lab and simulated prices/stock notice; mega-menu still opens. |
| Improve missing-photo state in product cards | DONE LOCALLY | ProductCard uses explicit Photo unavailable state without substituting imagery. Live `/shop` viewport sample: 4 loaded images and 13 unavailable slots among rendered cards; full catalogue coverage not counted. |
| Responsive and regression verification | DONE LOCALLY | Homepage/mobile width, build, lint, 57 unit tests, and full fixture E2E 40/40 exit 0. |
| Authorized exact-SKU photography | BLOCKED | Branded product images remain unavailable until rights-cleared files are supplied; no generated branded replacements. |


## Website issue repair follow-up - 2026-12-07

| Task | Status | Evidence / remaining dependency |
|---|---|---|
| Prevent direct Vercel routes from returning 404 | DONE locally | Added `vercel.json` SPA rewrite; preview/deployment refresh verification is pending. |
| Expand fuzzy autocomplete and clarify search errors | DONE locally | Search now caches all paginated catalogue items; unit tests passed. Fresh browser keyboard/console verification pending. |
| Prevent false product imagery and 360-degree claims | DONE locally | Branded listings with generic demo SVGs fall back honestly; only dedicated spin frames enable the viewer. Exact authorized photography remains blocked. |
| Keep recommendations and category results product-type compatible | DONE locally | Type/department recommendation guards and explicit category/type mismatch filter added; live source data remains inconsistent and unchanged. |
| Remove unverified demo specifications and label simulated commerce data | DONE locally | Care fallback removed; demo product details, reference codes, ratings, pricing, offers, and stock labeled. |
| Fixture end-to-end regression | DONE LOCALLY | Playwright config now starts and manages the fixture Vite server on port 5174. Full run passed 40/40 across desktop and 320px mobile. Card-title test hook fixed the 320px target obstruction in the tested journey. |
| Investigate fixture dev-server warnings | TODO | `Couldn't load preload assets` plus Lit development/update/rAF warnings occur in Vite fixture E2E. Local production preview had zero console errors/warnings and loaded the GLB. Diagnose dev preload warning without hiding logs. |
| Reduce optional `model-viewer` chunk safely | TODO | Build emits 1,024.82 kB chunk warning (>650 kB). Preserve lazy loading and warning threshold; investigate splitting only with regression checks. |

## Customer shopping workflow follow-up — 2026-12-07

| Task | Status | Evidence / remaining dependency |
|---|---|---|
| Verify existing search, filters, comparison, PDP, wishlist/cart, demo checkout, addresses, recommendations and order account flows | DONE locally | Source review + fixture Playwright regression; no duplicate rebuild. |
| Reorder uses live variant availability instead of a fixed stock allowance | DONE locally | Order detail resolves variant availability before adding items; covered in desktop/mobile fixture E2E. Live inventory remains unverified. |
| Customer selects return items and quantities | DONE locally | Request payload includes selected order item IDs and quantities bounded to purchased quantity; unit + desktop/mobile fixture E2E. Live RPC/RLS remains unverified. |
| Customer journey regression | DONE locally | lint, 38 unit tests, build, Playwright 36/36. Production data/payment and real address provider are not exercised. |

## Premium storefront and promotional media — 2026-12-07

| Task | Status | Evidence / remaining dependency |
|---|---|---|
| Homepage campaign hierarchy and resilient catalogue loading | DONE locally | Campaign first, empty featured slot suppressed, bounded retry/fallback; browser verified at 1440×900 and 390×844. |
| Home promo sections, responsive footer and working routes | DONE locally | 24 customer-facing internal links inspected; mobile running CTA route, mega-menu and search overlay exercised. Catalogue query results require external Supabase connectivity. |
| Desktop/mobile screenshot and accessibility review | DONE locally | `.ai/screenshots/sneakin-home-desktop.png`, `sneakin-home-mobile.png`; 0 axe violations, no overflow, 3/3 visible campaign images loaded. |
| Data-backed brand/new-arrival/trending/bestseller shelves | BLOCKED for browser verification | Uses existing storefront RPCs; external requests returned `ERR_NETWORK_ACCESS_DENIED` in this run. Do not add fabricated catalogue data. |


## Autonomous website completion

| Task | Status | Evidence or dependency |
|---|---|---|
| Featured catalogue, homepage, navigation and shared image fallback | DONE locally | Existing data contracts, scoped motion and local UI regression suite. |
| Media replacement | PARTIAL | Demo asset manifest and transparent cut-outs complete. Obtain an authorized production asset inventory for SKU and colourway review. |
| Order support entry | DONE locally | Text order reference and corrected session handling. Structured order linking awaits separate SQL review. |
| Admin banners and public content editing | IMPLEMENTED | Existing tables and policies. Authenticated Admin testing pending. |
| Staff receiving | PARTIAL | Explicit warehouse selection locally. Scoped receiving and permission workflows still need a server contract and isolated QA. |

Statuses: `TODO` | `IN_PROGRESS` | `BLOCKED` | `DONE` | `DEFERRED`  
Rule: Never mark connected tasks `DONE` until `database_setup.sql` is executed and connected functionality is verified.

## Phase 1 — Owner Admin Panel & Consolidated Database (`A1`–`A10`)
| ID | Title | Deps | Acceptance Criteria | Status | Evidence / Notes |
|---|---|---|---|---|---|
| `A1` | Audit repo/`ref/`/`.ai/`, identify conflicts & plan | — | Complete audit, conflict identification & task plan. | `DONE` | Owner authorized `continue` 2026-12-03 |
| `A2` | ERD, RBAC matrix, `database_setup.sql`, `DATABASE_SETUP_GUIDE.md` & Vite JS scaffold | `A1` | Sole 18-section `database_setup.sql` + guide + Vite JS passing `lint`/`test`/`build`. | `DONE` | `pnpm lint` (0 err/warn), `pnpm test` (8/8), `pnpm build` (749ms) |
| `A3` | Owner executes `database_setup.sql` in Supabase & verifies | `A2` | Owner runs SQL once, creates Owner Auth user, assigns `owner` role, enrolls MFA, shares Section 18 output. | `DONE` | Schema verified (`profiles`, `roles.code`, `schema_versions` confirmed) |
| `A4` | Admin shell (light/dark), Supabase Auth, TOTP MFA & Staff Governance | `A3` | Login/logout/recovery/MFA challenge, suspended check, responsive sidebar/drawer, RBAC matrix & last-owner guard verified. | `IN_PROGRESS` | Owner profile & `owner` role verified (`5bfefeea-4a24-483a-be9e-0860a45331ae`); browser open at `http://localhost:5173/login` for live MFA/module verification |
| `A5` | Catalogue CRUD, taxonomy cycle guard, variants, Storage media & CSV import | `A3`, `A4` | Products/taxonomy persist; Storage upload/cleanup works; CSV preview/errors/bounded commit verified. | `BLOCKED` | UI & RPC wiring implemented; live Supabase verification pending `A3` |
| `A6` | Suppliers, POs, partial receipts & atomic inventory RPC ledger | `A3`, `A4` | Deterministic row locks, zero negative stock, partial receipts, balanced transfers, append-only `inventory_movements`. | `BLOCKED` | UI & RPC wiring implemented; live Supabase verification pending `A3` |
| `A7` | Variant pricing, B2B tiers, HSN/GST tax rates & promotions | `A3`, `A4` | `selling <= mrp`, non-overlapping B2B tiers, effective-dated HSN CGST/SGST/IGST math & promo scopes verified. | `BLOCKED` | UI & unit tests done; live Supabase verification pending `A3` |
| `A8` | Orders, demo order builder, transitions, refunds, 7-day returns & DEMO invoices | `A3`, `A6`, `A7` | Snapshot lines, atomic stock, inspection restock, refund cap <= captured, `INV-DEMO-*`, customers & reviews. | `BLOCKED` | UI & RPC wiring implemented; live Supabase verification pending `A3` |
| `A9` | Seller moderation, banners/content/SEO, shipping PINs, settings, alerts & audit | `A3`, `A4` | Seller review/approvals/disputes/commission ledger, safe URLs, PIN serviceability, settings gate, alerts & audit logs. | `BLOCKED` | UI & RPC wiring implemented; live Supabase verification pending `A3` |
| `A10` | Dashboard, reconciled reports, safe CSV exports, E2E/a11y QA & Phase 1 Gate | `A3`, `A5`–`A9` | Reconciled GMV/revenue/profit, "Not collected" traffic/carts, formula-safe CSV, Vitest + Playwright/axe pass against dev Supabase. | `BLOCKED` | UI & unit tests done; connected E2E/a11y QA pending `A3` |
| `SEED-1` | Generate local demo SVG assets & idempotent `demo_seed.sql` | `A2` | 33 SVG assets in `public/demo-assets/` + transaction-safe `demo_seed.sql` (100 products, 600 variants, 150 customers, 300 orders, 50 POs, 200+ invoices, 200 reviews, 10 sellers, 40 expenses, 8 banners, 30 alerts). | `DONE` | Files created; `pnpm lint`, `pnpm test` (8/8), `pnpm build` (33 assets) exit 0 |
| `SEED-2` | Owner executes `demo_seed.sql` & verifies populated counts and Admin modules | `A3`, `SEED-1` | Verification queries match expected counts; ledger integrity (`0` negative, `0` mismatches) confirmed. | `DONE` | Query `1A` counts (`102` demo products, `603` variants, `301` demo orders, `1081` movements) & `1B` (`0` negative balances, `0` stock mismatches) verified |

## Phase 2 — Customer Storefront & Manual Razorpay Payment (`P2-01`–`P2-08`, v2.0)
| ID | Title | Deps | Acceptance Criteria | Status | Evidence / Notes |
|---|---|---|---|---|---|
| `P2-01` | v2.0 Audit, QR/payment/reconciliation inspection, coverage matrix & contracts | `A3`, `SEED-2` | Actual repo/`ref/`/`.ai/` inspection, gap matrix, route map & stop for approval. | `DONE` | Delivered v2.0 audit; Owner replied `continue` (`2026-12-04`) |
| `P2-02` | Phase 2 SQL contract (`database_phase2_storefront.sql`), RLS, public/checkout/UPI RPCs & baseline sync | `P2-01` | Additive upgrade SQL + baseline sync + guide + `.ai/` scope amendments; Owner executes manually & returns Section 10 output. | `PARTIAL` | Owner reported `done continue` and 6 storefront RPCs returned `HTTP 200` in live browser; Section 10 SQL query table outputs not pasted yet |
| `P2-03` | Route partition (`/admin/*` + storefront), Kinetic Minimalism shell, EN/HI/KN i18n, dark/light & Homepage | `P2-02` | `/admin/*` intact; `/` storefront hero, dynamic banners/sections, nav, footer & 404 verified. | `DONE` | Live browser verified `/`, `/admin/login`, `storefront_get_home_payload` HTTP 200 & 20/20 images after banner SVG `&amp;` fix (post-edit mobile header re-check `NOT TESTED` on browser 429) |
| `P2-04` | Catalogue browse, multi-facet filters, debounced search, URL state & PDP (gallery, variants, PIN checker) | `P2-03` | Same-variant filter semantics, URL state, 3/6/3 PDP, size guide, mobile bar & PIN check verified. | `DONE` | Live browser verified `/shop` (87 products), `/product/seekin-pro-laces-demo` & variant `Add to Bag` drawer |
| `P2-05` | Customer Auth, signup provisioning, profile/addresses, persistent Cart/Wishlist & login merge | `P2-02`, `P2-03` | `'customer'`-only signup, ownership RLS, guest→login cart/wishlist merge capped by stock. | `PARTIAL` | Implemented UI + `storefront.test.js` cart merge unit tests passed; authenticated customer login/RLS flow `NOT TESTED` live |
| `P2-06` | Trusted server quote, coupons, GST/shipping gate, COD & guest/account checkout | `P2-04`, `P2-05` | Server-derived quote/tax/shipping, idempotency, atomic stock, guest access token. | `PARTIAL` | Live browser verified `/checkout` invokes `storefront_quote_checkout` HTTP 200 & displays unconfigured Settings blocker; live order placement awaits Owner confirming `/admin/settings` |
| `P2-06B` | Manual Razorpay UPI proof submission (demo mode), Admin verification queue, reconciliation UI & revenue fix | `P2-06` | Non-payable demo placeholder (no real QR/link), replay UTR block, MFA `aal2` queue, `DashboardPage` pending-payment fix. | `PARTIAL` | Implemented `ManualUpiPanel`, Admin Manual UPI Queue & Reconciliation tabs, `DashboardPage` pending-payment GMV fix + `dist/` guard (`0` QR/link leaks); interactive verification `NOT TESTED` |
| `P2-07` | Order history/tracking, scoped guest lookup, DEMO invoices, self-cancel/7-day returns & reviews | `P2-06` | Scoped order/DEMO invoice reads, token-verified guest lookup, moderated pending reviews. | `PARTIAL` | Live browser verified `/offers`, `/track-order`, `/help`; authenticated order history/return/review mutations `NOT TESTED` live |
| `P2-08` | Responsive (`320`–`1920`, 200%), axe WCAG 2.2 AA, RLS/replay security tests, Admin regression & Completion Report | `P2-06B`, `P2-07` | Unit + RLS + E2E/a11y + Admin regression pass; `PHASE_2_COMPLETION_REPORT.md`. | `PARTIAL` | `pnpm lint` (`0`), `pnpm test` (`12/12`), `pnpm build` (`716ms`) pass & `PHASE_2_COMPLETION_REPORT.md` written; `pnpm test:e2e` blocked on missing Chromium binary & mobile 375/320 re-check blocked on browser 429 |

## Phase 3 — Staff Panel & Management System (`P3-01`–`P3-15`)
| ID | Title | Deps | Acceptance Criteria | Status | Evidence / Notes |
|---|---|---|---|---|---|
| `P3-01` | Repository audit, RLS security assessment & plan | Phase 2 | Full code/SQL/doc inspection, `SEC-01`..`SEC-05` audit & owner approval gate. | `DONE` | Owner replied `continue` (`2026-12-05`) |
| `P3-02` | Staff architecture, `PHASE_3_ROLE_PERMISSION_MATRIX.md` & `PHASE_3_SECURITY_AUDIT.md` | `P3-01` | Effective RBAC evaluation order, `allow`/`deny`/`inherit` matrix, financial separation. | `DONE` | Docs + `tests/unit/staff.test.js` (`3/3` pass) |
| `P3-03` | Consolidated `phase_3_staff_panel_upgrade.sql` & `PHASE_3_DATABASE_SETUP_GUIDE.md` | `P3-02` | Phase 3 schema and backfill verification | `DONE` | Owner-provided Blocks A and B confirm `3.0.0-phase3`, 56 permissions, and no missing eligible staff profiles. |
| `P3-03` access hardening | Apply and verify `phase_3_access_hardening.sql` | `P3-03` | Owner-only direct inventory and finance access, scoped proof reads, authenticated QA | `BLOCKED` | Manual execution conditionally approved. Awaiting confirmation of recoverable backup and rollback captures. Staging unavailable. |
| `P3-03` Step 1 | Inventory, finance RPC, and proof access hardening | `P3-02` | Prepare the additive access migration, inspect owner and staff access paths, and record local checks. | `DONE` | `phase_3_access_hardening.sql` prepared. Local results in `TESTING.md`. Step 2 approval, owner SQL execution, and authenticated QA remain under `P3-03`. |
| `P3-04`–`P3-13` | Staff auth/MFA/activation, Admin Staff Centre (`/admin/staff/*`) & `/staff/*` operational modules | `P3-03` | Dedicated UI/routes, task Kanban, support tickets, shipments, returns, reports, `/help` form. | `PARTIAL` | Code complete & builds cleanly; authenticated live-DB E2E pending `P3-03` SQL run |
| `P3-14`–`P3-15` | Lint/unit/build/E2E+axe verification, `.ai/` sync & `PHASE_3_COMPLETION_REPORT.md` | `P3-04`–`P3-13` | `pnpm lint`, `pnpm test`, `pnpm build`, `pnpm test:e2e`, and handoff reports. | `DONE` | `pnpm lint` (`0`), `pnpm test` (`25/25`), `pnpm build` (`780ms`), `pnpm test:e2e` (`12/12`) pass |
# 2026-12-07 Product media follow-up

- [x] Add a factual reference/rights ledger for the 16 researched sneaker styles.
- [x] Add local media intake validation and staged admin previews with source/rights note, alt text and existing variant association.
- [ ] Obtain authorized exact-SKU product photographs and owner-approved demo product/variant data (blocked; 0/16 authorized assets).
- [ ] Validate admin upload against isolated Supabase Storage/RLS.
- [x] Stabilize Playwright fixture server, correct failing gallery/filter fixture assertions, and achieve a clean desktop/mobile regression run (40/40; see latest test report).

