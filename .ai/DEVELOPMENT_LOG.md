# DEVELOPMENT_LOG.md — SEEKIN Chronological Change Log

Append-only log. Record real executed actions, paths, commands, and results only.

## 2026-12-03 — Reference Audit & Initial Planning (`P1-T1`)
- Audited `c:\ecommerce\ref\` and created initial `AGENTS.md` + `.ai/` memory.

## 2026-12-03 — Earlier Next.js/TS Phase 1 Session *(Superseded by ADR-005)*
- Earlier session created Next.js 16 + TypeScript + PGlite scaffold and split `supabase/migrations/`. Superseded by Owner's "Phase 1 Admin Panel & Database Development Prompt v1.0".

## 2026-12-03 — Audit of Conflict & Authorization (`A1`)
- Audited repo, `ref/`, `.ai/`, and identified conflicting Next.js/TS/PGlite files. Owner authorized `continue` (2026-12-03T15:19:13+05:30).

## 2026-12-03 — Consolidated Database & React+Vite+JS Foundation (`A2`)
- **Action:** Updated `.ai/` (`ADR-005`, `ADR-006`, ERD, RBAC matrix, state transitions, RPC signatures); removed conflicting Next.js/TS/PGlite/split-SQL files; initialized React 19 + Vite 8 + JS/JSX + Tailwind v4 + `@supabase/supabase-js` scaffold; authored 18-section root `database_setup.sql` and `DATABASE_SETUP_GUIDE.md`; wrote unit tests for integer-paise money, GST rounding, and CSV formula-injection protection.
- **Commands / Results:** `pnpm install` (exit 0), `pnpm lint` (exit 0), `pnpm test` (6/6 passed), `pnpm build` (exit 0 in 702ms), `.ts`/`.tsx` scan (0 files remaining).
- **Follow-up:** Stop at `A3` Manual Supabase Handoff Gate for owner execution and verification output.

## 2026-12-03 — Supabase Publishable Key Support & `.env.local` (`A3` Prep)
- **Action:** Owner provided Supabase React connect snippet (`VITE_SUPABASE_URL` + `VITE_SUPABASE_PUBLISHABLE_KEY`). Updated `src/lib/supabase.js`, `.env.example`, `DATABASE_SETUP_GUIDE.md`, and `.ai/DEPLOYMENT.md` to support `VITE_SUPABASE_PUBLISHABLE_KEY` (with `VITE_SUPABASE_ANON_KEY` fallback); wrote gitignored `.env.local` (never stored in `.ai/`). Ignored generic TS/`todos` example snippet per `ADR-005`.
- **Follow-up:** Confirm owner ran `database_setup.sql` and Section 18 verification queries before starting `A4`–`A10`.

## 2026-12-03 — Admin Panel Modules A–H Implementation Against Approved Schema (`A4`–`A10` UI)
- **Action:** Owner authorized `continue` to build the Admin UI against `database_setup.sql` while `A3` remains pending. Implemented `src/lib/{validators,theme,cn}.js`, expanded `src/lib/csv.js`, created `src/services/adminApi.js`, `src/components/ui/Primitives.jsx`, `src/app/{AuthContext,ProtectedRoute,AdminLayout,App}.jsx`, and all 9 Admin feature pages (`LoginPage`, `MfaPage`, `GovernancePage`, `DashboardPage`, `CataloguePage`, `InventoryPage`, `PricingPage`, `OrdersPage`, `CustomersPage`, `MarketplacePage`, `SettingsPage`), plus expanded unit tests (`tests/unit/core.test.js`) and Playwright smoke spec (`tests/e2e/admin-smoke.spec.js`).
- **Commands / Results:** `pnpm lint` (exit 0, 0 errors, 0 warnings), `pnpm test` (8/8 passed), `pnpm build` (exit 0 in 749ms). Connected Supabase CRUD & Playwright E2E marked `BLOCKED` pending `A3`.
- **Follow-up:** Owner executes `database_setup.sql` in Supabase (`A3`), verifies Section 18 queries, and runs connected Admin & E2E verification.

## 2026-12-04 — Demo Assets & Standalone Idempotent `demo_seed.sql` (`SEED-1`)
- **Action:** Audited `database_setup.sql` constraints/triggers (`trg_inventory_movements_immutable`, `trg_refund_cap`, `trg_price_tiers_no_overlap`, `trg_categories_no_cycle`) and Admin UI queries (`DashboardPage.jsx` `order_items.created_at` date filter alignment). Generated 33 local Kinetic Minimalism SVG assets in `public/demo-assets/` (25 product graphics + 8 banners). Authored standalone idempotent `demo_seed.sql` (without modifying `database_setup.sql`, `auth.users`, `profiles`, or `settings`). Updated 9 `.ai/` docs.
- **Commands / Results:** `node gen-assets.mjs` (33 SVGs), `pnpm lint` (exit 0, 0 errors/warnings), `pnpm test` (8/8 passed), `pnpm build` (exit 0, 960ms, 33 files in `dist/demo-assets/`).
- **Follow-up:** Stop for owner manual execution of `demo_seed.sql` (`SEED-2`) and verification query confirmation before live UI QA (`SEED-3`).

## 2026-12-04 — Baseline Count Verification (`A3` Confirmed; `demo_seed.sql` Pending)
- **Evidence Reported by Owner:** Entity count query returned `brands=9, categories=4, suppliers=1, sellers=0, demo_products=2, variants=3, purchase_orders=0, inventory_movements=3, customers=1, demo_orders=1, demo_invoices=1, returns_exchanges=0, promotions=0, demo_reviews=0, expenses=0, banners=0, notifications=1` (`negative_balances=0, stock_mismatches=0`). This confirms `database_setup.sql` Section 16B ran, and `demo_seed.sql` has not yet been executed.
- **Fix (`ISS-006`):** Owner ran `demo_seed.sql` and hit `products_gender_target_check` on `demo-seed-p-086` (`accessories`). Fixed `gender_target` in `demo_seed.sql` (`CASE WHEN v_dept = 'accessories' THEN 'unisex' ELSE v_dept END`) and audited all remaining `CHECK` constraints.
- **Follow-up:** Owner to re-run updated `demo_seed.sql` in Supabase SQL Editor and re-run verification queries.

## 2026-12-04 — `demo_seed.sql` Entity Counts, Owner Role Verified & Browser Opened (`SEED-2`)
- **Evidence Reported by Owner:** Query `1A` confirmed `brands=9, categories=25, suppliers=15, sellers=10, demo_products=102, variants=603, purchase_orders=50, inventory_movements=1081, customers=151, demo_orders=301, demo_invoices=271, returns_exchanges=25, promotions=15, demo_reviews=200, expenses=40, banners=8, notifications=31`. Query `1B` (scoped per `(variant_id, location_id)`) confirmed `negative_balances=0` and `stock_mismatches=0`. Owner profile/role check confirmed `5bfefeea-4a24-483a-be9e-0860a45331ae` has `profile_active = true`, `role_code = owner`, `role_active = true`.
- **Browser Preview:** Confirmed Vite dev server already active on `http://localhost:5173/` (PID `21524`); browser agent loaded `http://localhost:5173/login` cleanly (0 console/network errors) and paused for Owner login + TOTP MFA.
- **Follow-up:** Owner signs in at `http://localhost:5173/login` → `/mfa` (`aal2`) and inspects live populated Admin modules (`A4`–`A10`).

## 2026-12-04 — Product Photos Thumbnail Grid, Inline Modal Upload & Studio SVG Upgrade
- **Action:**
  - Attempted AI photo generation via `image-generator` subagent; hit HTTP `429 RESOURCE_EXHAUSTED` quota limit (resets after ~4h28m), so no external PNGs were generated.
  - Upgraded all `25` product SVG illustrations (`sneakers`, `shoes`, `sandals`, `t-shirts`, `accessories` × `obsidian`, `pink`, `sky`, `amber`, `violet`) in `public/demo-assets/` with studio gradients, drop shadows, and product detail while preserving the exact `/demo-assets/*.svg` paths already seeded in Supabase `public.product_media`.
  - Updated `src/features/admin/catalogue/CataloguePage.jsx` to render product photo thumbnails (`48×48`) and photo counts on every row in the **Products** table (with type-aware default previews for starter products lacking `product_media` rows), add a **`Photos`** quick filter action, show existing photos + **Make primary** / delete / inline **Upload Photo / MP4** inside the **Create/Edit Product & Variants** modal (including uploading a selected photo automatically on new product save), and add a **Filter Grid by Product** + **Set Primary** action in **Media Manager**.
- **Commands / Results:** `pnpm lint` (exit 0), `pnpm test` (`8/8` passed in 457ms), `pnpm build` (exit 0 in 867ms).

## 2026-12-04 — Phase 2 (`P2-01` Approved) & Phase 2 SQL Contract (`P2-02` Generated)
- **Audit & Authorization:** Inspected `ref/`, `.ai/`, `src/`, `database_setup.sql`, `demo_seed.sql`, `OrdersPage.jsx`, and `DashboardPage.jsx` against Phase 2 v2.0 prompt (including missing `ref/QrCode.jpeg` and un-wired `reconciliation_records` / pending-revenue issue). Delivered `P2-01` audit; owner authorized `continue`.
- **SQL & Docs Delivered (`P2-02`):** Created standalone additive `database_phase2_storefront.sql` (`2.0.0-phase2` — `carts`, `cart_items`, `wishlists`, `wishlist_items`, `manual_payment_submissions`, `orders.guest_access_token_hash`, `orders.reservation_expires_at`, customer Auth signup provisioning trigger, customer/public RLS, owner-scoped `private-documents` proof upload policies, and 18 storefront/admin-UPI `SECURITY DEFINER` RPCs protecting `variants.cost_paise` and `inventory_balances.avg_cost_paise`). Synchronized fresh-install baseline `database_setup.sql` (5,044 lines) and updated `DATABASE_SETUP_GUIDE.md` + `.ai/` docs (`ADR-008`).
- **Next Gate:** Owner executes `database_phase2_storefront.sql` manually in Supabase SQL Editor and shares Section 10 verification query results before `P2-03` implementation starts.

## 2026-12-04 — Phase 2 Storefront & Manual Razorpay UPI Delivered (`P2-03`–`P2-08`)
- **Action:**
  - Owner confirmed `done continue` and live browser checks verified Supabase Phase 2 RPCs returning `HTTP 200` (`/`, `/shop`, `/product/:slug`, `/offers`, `/checkout`).
  - Implemented Storefront routes (`/`, `/shop`, `/search`, `/departments/*`, `/collections/*`, `/brands/*`, `/activities/*`, `/b2b`, `/product/:slug`, `/cart`, `/wishlist`, `/checkout`, `/order-confirmation`, `/track-order`, `/login`, `/register`, `/account/*`, `/offers`, `/help`, `/policies/:key`, `*`) and relocated Admin Panel cleanly under `/admin/*`.
  - Added EN/HI/KN localization (`i18n.js` + Devanagari/Kannada font fallbacks), `ProductCard`, `CartDrawer`, `ManualUpiPanel` (strictly non-payable demo placeholder when `VITE_LIVE_MANUAL_UPI !== "true"`), Admin `Manual UPI Queue` + `Reconciliation` tabs (`OrdersPage.jsx`), and `DashboardPage.jsx` pending-payment GMV fix + `180`-day option.
  - Fixed unescaped `&` in `banner-{1,3,4,6}.svg` (`ISS-007`) and mobile header `<640px` utility overflow (`ISS-008`).
  - Created `PHASE_2_COMPLETION_REPORT.md`, `tests/unit/storefront.test.js`, `tests/e2e/storefront.spec.js`, and updated `README.md` + `.ai/*`.
- **Verification:** `pnpm lint` (exit 0), `pnpm test` (`12/12` passed in `314ms`), `pnpm build` (exit 0 in `716ms`), `dist/` scan (`0` `razorpay.me`/`QrCode.jpeg` leaks). Live browser verified `/`, `/shop`, `/product/seekin-pro-laces-demo` + `Add to Bag`, `/offers`, `/track-order`, `/help`, `/checkout` settings blocker, `/admin/login`, and all 20 homepage images (`HTTP 200`). `pnpm test:e2e` failed due to missing local Chromium (`chrome-headless-shell.exe`), and post-edit `375px`/`320px` re-check hit browser subagent quota 429 (`RESOURCE_EXHAUSTED`).

## 2026-12-04 — Fix React Render-Phase `navigate()` Warning (`ISS-009`)
- **Action:** Replaced render-time `navigate()` calls in `src/features/storefront/account/CustomerAuthPages.jsx` (`CustomerLoginPage`) and `src/features/admin/auth/LoginPage.jsx` with declarative `<Navigate to={...} replace />`; audited all remaining `navigate()` call sites across `src/`.
- **Verification:** `pnpm lint` (exit 0), `pnpm test` (`12/12` passed in `327ms`), `pnpm build` (exit 0 in `697ms`).

## 2026-12-05 — Diagnose & Fix Checkout Paused / Store Settings Confirmation Workflow (`ISS-010`)
- **Root Cause Identified:**
  1. In Supabase (`database_setup.sql` lines 2407–2412), both `gst_config` (`origin_state: null`, missing `tax_inclusive`) and `shipping_config` (`fixed_fee_paise: null`, `free_threshold_paise: null`, `pickup_address: null`, missing ETA/payment toggles), plus `return_policy` & `commercial_rules`, were seeded with `is_configured = FALSE`. Live RPC inspection confirmed `storefront_quote_checkout` returned `ready: false`.
  2. `SettingsPage.jsx` initialized fake hardcoded defaults (`₹79` / `₹2,999`) instead of hydrating from Supabase, omitted `gst_status` (unregistered vs registered), `tax_inclusive`, `demo_mode`, `shipping_type`, delivery `eta_min_days`/`eta_max_days`, `pickup_address`, payment-mode toggles (`cod_enabled`, `manual_upi_enabled`, `live_razorpay_enabled`), `return_policy` form, Owner-only confirmation guard + MFA (`aal2`) check, Zod validation, and invalidation of storefront caches (`["storefront-quote"]`, `["storefront-home"]`).
  3. SQL RPC `storefront_quote_checkout` emitted a generic single blocker string without per-setting/field diagnostics, computed GST from `tax_rates` even when `is_gst_registered = FALSE`, and ignored store-level `cod_enabled`/`manual_upi_enabled`/`live_razorpay_enabled` and shipping ETA defaults; additionally `database_setup.sql` Section 17B had earlier `$`-quote corruption (`AS $`).
- **Action:**
  - Created `src/lib/settingsConfig.js` (Zod schemas, Indian GSTIN regex, DB hydration `hydrateSettingsFormFromDb`, draft preview preset `PROPOSED_DEMO_DEFAULTS`, diagnostic inspector `inspectSettingsReadiness`).
  - Updated `src/services/adminApi.js`, `src/features/admin/settings/SettingsPage.jsx`, `src/features/admin/orders/OrdersPage.jsx`, `src/app/AdminLayout.jsx`, and `src/features/storefront/checkout/CheckoutPage.jsx` (specific missing settings/field badges & bulleted reasons, `"Load Proposed Demo Defaults (Draft)"` helper, Owner + MFA `aal2` gated `"Save & Confirm Store Configuration"`, immediate `["storefront-quote"]`/`["storefront-home"]` invalidation & `refetchOnMount: "always"`).
  - Created non-destructive consolidated SQL fix `checkout_settings_fix.sql` (`app_validate_store_settings`, `app_inspect_checkout_settings`, `admin_confirm_store_settings`, upgraded `storefront_quote_checkout`, `storefront_place_order`, `storefront_check_pincode`, `storefront_get_home_payload`, plus gated Section 5 `v_owner_approved := FALSE`), and synchronized `database_phase2_storefront.sql` & repaired `database_setup.sql`.
  - Added 6 Vitest tests in `tests/unit/settings.test.js`.
- **Verification:** `pnpm lint` (exit 0), `pnpm test` (`18/18` passed across 3 files in `388ms`), `pnpm build` (exit 0 in `1.01s`), SQL single-dollar check (`0` issues).

## 2026-12-05 — Verify Owner Settings Confirmation & Fix `v_promo` Unassigned Record (`ISS-010` / `ISS-011`)
- **Verified Live After Owner Clicked Save:** `app_inspect_checkout_settings()` returned HTTP `200` with `ready: true, gst_confirmed: true, shipping_confirmed: true, return_policy_confirmed: true, missing_configs: [], missing_details: []`. `storefront_get_home_payload().shipping_summary` confirmed `fixed_fee_paise: 4900, free_threshold_paise: 199900, eta_min_days: 3, eta_max_days: 7, cod_enabled: true, manual_upi_enabled: true, live_razorpay_enabled: false, demo_mode: true`.
- **Caught & Fixed (`ISS-011`):** Live quote test on `storefront_quote_checkout` without a coupon returned HTTP `500` (`55000`: `record "v_promo" is not assigned yet`). Fixed in `checkout_settings_fix.sql`, `database_phase2_storefront.sql`, and `database_setup.sql` using initialized scalar variables `v_applied_promo_id UUID := NULL` and `v_applied_coupon_code TEXT := NULL`.
- **Live Verification After Re-Run (`2026-12-05T10:02:01+05:30`):** Re-running `storefront_quote_checkout` against live Supabase returned HTTP `200`:
  - Below threshold (`SEEKIN Reflective Laces (DEMO)`, PIN `560001`): `subtotal_paise: 24900`, `shipping_paise: 4900`, `free_shipping_remaining_paise: 175000`, `total_paise: 29800`, `tax_paise: 0` (`is_gst_registered: false`), `cod_available: true`, `eta: 3–7 days`.
  - Above threshold (`SEEKIN Apex Runner (DEMO)`, PIN `560100`): `subtotal_paise: 499900`, `shipping_paise: 0`, `free_shipping_remaining_paise: 0`, `total_paise: 499900`, `cod_available: false`, `manual_upi_enabled: true`, `live_razorpay_enabled: false`.

## 2026-12-05 — PIN-First Delivery Check, Residency Default Removal & Map Address Picker
- **Action:** Removed hardcoded storefront residency defaults (`Bengaluru`, `Karnataka`, `560001`) from `CheckoutPage.jsx`, `AccountPages.jsx`, and `ProductDetailPage.jsx`. Implemented PIN-first verification (`Check Availability` + instant 6-digit lookup via shared `usePincodeAutofill.js`) unlocking manual address typing with auto-filled City/State. Added reusable `DeliveryMapModal.jsx` (OpenStreetMap preview + Nominatim place search + browser GPS reverse-geocode + `parseNominatimPlace`/`buildOsmEmbedUrl` in `storefrontHelpers.js`).
- **Accessibility & E2E Fixes (`ISS-008`):** Configured `playwright.config.js` with installed `channel: "chrome"`; moved announcement bar inside `<header>` (`StorefrontLayout.jsx`) and changed `/admin/login` & `/admin/mfa` outer containers to `<main>` so `axe-core` WCAG 2.2 AA reports `0` violations. Expanded `tests/e2e/storefront.spec.js` to verify `/shop` -> PDP -> `Add to Bag` -> `/checkout` PIN-first auto-fill (`400001` -> `Mumbai, Maharashtra`; `560001` -> `Bengaluru, Karnataka`) -> `Update via Map` modal at both `1440px` and `320px`.
- **Verification:** Storefront `Bengaluru|Karnataka|560001` scan (`0` matches); `pnpm lint` (exit 0), `pnpm test` (**20/20** passed in `352ms`), `pnpm build` (exit 0 in `782ms`), `pnpm test:e2e` (**8/8** passed in `8.2s`).

## 2026-12-05T10:45:00+05:30 — Primary Demo Residency Removal & Separate Consumer vs. Wholesale (/b2b/checkout)
- **Completed:**
  - Removed `Primary: Demo Residency` seeded addresses from `demo_seed.sql`, filtered them out in UI (`isDemoResidencyAddress` / `filterRealSavedAddresses` in `src/lib/storefrontHelpers.js`, `AccountPages.jsx`, `CheckoutPage.jsx`), and never auto-filled checkout addresses from `defAddr`.
  - Split Consumer (`/checkout`, `/shop`, `/product/:slug`, `/cart`, `CartDrawer.jsx`) from Business Wholesale (`/b2b`, `/product/:slug?mode=wholesale`, `/b2b/checkout`): consumer flows hide GSTIN, GST breakdown, and B2B MOQ; `/b2b/checkout` enforces a minimum of 20 total units (`WHOLESALE_MIN_ORDER_QTY = 20`, up to `500` per line), shows wholesale tier pricing, Company Name, Billing GSTIN, and inline quantity adjusters.
  - Created `wholesale_checkout_and_address_fix.sql` and synchronized `database_phase2_storefront.sql` and `database_setup.sql` (`storefront_quote_checkout`, `storefront_place_order`, `storefront_get_product_detail`, `storefront_sync_cart`, `cart_items` qty check).
  - Fixed missing `Link` import in `CatalogueBrowsePage.jsx` caught by Playwright E2E.
- **Verified:** `pnpm lint` (0 errors), `pnpm test` (22/22 passed), `pnpm build` (786ms), `pnpm test:e2e` (10/10 passed in 10.0s across `desktop-chrome` & `mobile-320`).

## 2026-12-05T12:18:00+05:30 — Phase 3 Staff Panel, Owner Staff Governance & RLS Hardening
- **Completed:**
  - Authored `PHASE_3_ROLE_PERMISSION_MATRIX.md`, `PHASE_3_SECURITY_AUDIT.md`, `PHASE_3_DATABASE_SETUP_GUIDE.md`, `PHASE_3_COMPLETION_REPORT.md`, and `ADR-009` in `.ai/DECISIONS.md`.
  - Generated `phase_3_staff_panel_upgrade.sql` (`3.0.0-phase3`): 10 additive tables, 35 granular permissions, `profiles` column update guard, replacement of `*_admin_all` `FOR ALL` RLS policies with explicit `SELECT`/`INSERT`/`UPDATE`/`DELETE` policies, financial segregation (`finance:verify_payment`, `finance:refund`), and 30+ `SECURITY DEFINER` RPCs.
  - Built `/staff/*` portal (`StaffLayout`, `StaffRoute`, `StaffAuthPages`, `StaffDashboardPage`, `StaffOrdersPages`, `StaffCataloguePages`, `StaffInventoryPages`, `StaffCustomersPages`, `StaffSupportPages`, `StaffShipmentsReturnsPages`, `StaffTasksNotificationsPages`, `StaffProfileActivityReportsPages`), `/admin/staff/*` (`AdminStaffPages`), and `/help` customer support form.
  - Verified `pnpm lint` (`0`), `pnpm test` (`25/25`), `pnpm build` (`780ms`), `pnpm test:e2e` (`12/12` in `14.7s`).
