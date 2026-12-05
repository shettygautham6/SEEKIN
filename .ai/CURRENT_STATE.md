# CURRENT_STATE.md — SEEKIN Session Handoff

## Last updated
2026-12-05T10:45:00+05:30 (Asia/Calcutta / IST)

## Repository / branch / verified commit
- **Workspace path:** `c:\ecommerce`
- **Git status:** No `.git` repository (`git` CLI not installed on system `PATH`).
- **Verified commit:** None (local workspace only).

## Current phase and task ID
- **Current Phase:** Store Settings & Checkout Configuration Workflow Fix (`checkout_settings_fix.sql` + Admin Settings & Checkout UI)
- **Completed & Verified:**
  - `A1`–`A3`, `SEED-1`–`SEED-2`: Phase 1 DB + `demo_seed.sql` verified.
  - `P2-01`–`P2-07`, `P2-06B`: Storefront `/`, `/admin/*`, EN/HI/KN, Cart/Wishlist, Checkout, Manual UPI Verification Queue, `ISS-007`/`ISS-009` fixed.
  - **Store Settings & Checkout Workflow Fix:**
    - Diagnosed exact root cause blocking `/checkout`: live DB `gst_config` (`is_configured = FALSE`, `origin_state = null`, missing `tax_inclusive`) and `shipping_config` (`is_configured = FALSE`, `fixed_fee_paise = null`, `pickup_address = null`, missing ETA/payment flags), compounded by generic blocker text in `storefront_quote_checkout`, stale non-hydrated draft state & missing fields in `SettingsPage.jsx`, unregistered-business GST charging bug in SQL, and incomplete cache invalidation (`["storefront-quote"]`, `["storefront-home"]`).
    - Built shared Zod + diagnostics library `src/lib/settingsConfig.js`, Owner-only validated Admin Settings UI (`SettingsPage.jsx`) supporting legitimate unregistered business (zero fabricated GSTIN), GST-registered tax-rate lookup, academic demonstration mode, proposed defaults preview button (`₹49` fixed shipping, free `>= ₹1,999`, `3–7 days`, COD Demo ON, Manual UPI Demo ON, Live Razorpay OFF, 7-day returns), and granular checkout diagnostics (`CheckoutPage.jsx`, `OrdersPage.jsx`, `AdminLayout.jsx`).
    - Created consolidated `checkout_settings_fix.sql` (`app_validate_store_settings`, `app_inspect_checkout_settings`, `admin_confirm_store_settings`, upgraded `storefront_quote_checkout`/`storefront_place_order`/`storefront_check_pincode`/`storefront_get_home_payload`, plus gated Section 5 `v_owner_approved := FALSE`), and repaired/synchronized `database_phase2_storefront.sql` & `database_setup.sql` (also fixing `$` quote corruption in `database_setup.sql` Section 17B).

## Approved scope
- React + Vite + JavaScript (JS/JSX, no TypeScript) + Tailwind CSS + `@supabase/supabase-js` serving **Storefront (`/`)** + **Owner Admin Panel (`/admin/*`)** + `database_setup.sql` + `demo_seed.sql` + `database_phase2_storefront.sql` + `checkout_settings_fix.sql`.

## In-progress changes and affected paths
- `c:\ecommerce\src\lib\settingsConfig.js`
- `c:\ecommerce\src\services\adminApi.js`
- `c:\ecommerce\src\features\admin\settings\SettingsPage.jsx`
- `c:\ecommerce\src\features\admin\orders\OrdersPage.jsx`
- `c:\ecommerce\src\app\AdminLayout.jsx`
- `c:\ecommerce\src\features\storefront\checkout\CheckoutPage.jsx`
- `c:\ecommerce\checkout_settings_fix.sql`
- `c:\ecommerce\database_phase2_storefront.sql`
- `c:\ecommerce\database_setup.sql`
- `c:\ecommerce\tests\unit\settings.test.js`

## Pending work
- **Owner Manual SQL Execution:** Run `c:\ecommerce\wholesale_checkout_and_address_fix.sql` in the Supabase SQL Editor to purge seeded `Primary: Demo Residency` rows from `public.addresses`, raise `cart_items.qty <= 500`, expose `wholesale_tiers`, and enable `checkout_mode = 'wholesale'` (minimum 20 total units) in `storefront_quote_checkout` and `storefront_place_order`.

## Blockers and unresolved decisions
- `ISS-001`: `git` CLI not installed on `PATH`.
- `ISS-008`, `ISS-010`, `ISS-011`, `ISS-012`: **ALL CLOSED & VERIFIED**.

## Last commands and results (including not-run)
- `pnpm lint` → exit 0 (`0` errors, `0` warnings).
- `pnpm test` → exit 0 (**22/22** unit tests passed across 3 files in `343ms`).
- `pnpm build` → exit 0 (`vite build` succeeded in `786ms`).
- `pnpm test:e2e` → exit 0 (**10/10** Playwright E2E tests passed in `10.0s` across `desktop-chrome` and `mobile-320`).
- `pnpm build` → exit 0 (`782ms`).
- `pnpm test:e2e` → exit 0 (**8/8** Playwright + axe-core WCAG 2.2 AA tests passed in `8.2s` across `desktop-chrome` `1440px` and `mobile-320` `320px`, including PIN-first checkout `400001`/`560001` + `Update via Map` modal).
- Live Supabase RPC verification (`2026-12-05T10:02:01+05:30`) → `app_inspect_checkout_settings` (`ready: true`); `storefront_quote_checkout` below threshold (`₹249 + ₹49 = ₹298`) & above threshold (`₹4,999 + ₹0 = ₹4,999`).

## Database & SQL execution status
- **`database_setup.sql`:** `1.0.0-phase1` applied live; fresh baseline synchronized.
- **`demo_seed.sql`:** `DONE` & verified.
- **`database_phase2_storefront.sql`:** `2.0.0-phase2` applied live & updated.
- **`checkout_settings_fix.sql`:** `DONE` & verified live (`v_promo` fix confirmed active on Supabase).

## Exact next action
All automated unit, build, E2E/axe-core (`desktop` + `mobile-320`), and live Supabase quote checks pass. Open `http://localhost:5173/checkout` to place a demonstration order (`COD` or `Manual UPI`) if you want to verify order/invoice rows end-to-end.
