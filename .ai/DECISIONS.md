# DECISIONS.md — SEEKIN Architectural & Scope Decision Log

Append-only record. Supersede rather than silently overwrite prior decisions.

## ADR-001 — Phase Order & Scope Priority Precedence *(Superseded by ADR-005)*
- **Date:** 2026-12-03
- **Status:** Superseded by `ADR-005`
- **Context:** Earlier planning followed a 6-phase Next.js roadmap (`Phase 1 Setup → Phase 2 Admin → Phase 3 Storefront...`).
- **Superseded By:** `ADR-005` (Owner Phase 1 Admin Panel & Database Development Prompt).

## ADR-002 — Modular Full-Stack Monolith Stack *(Superseded by ADR-005)*
- **Date:** 2026-12-03
- **Status:** Superseded by `ADR-005`
- **Context:** Earlier planning proposed Next.js App Router + TypeScript + `next-intl` + embedded PGlite.
- **Superseded By:** `ADR-005` (Mandatory React + Vite + JavaScript JS/JSX + Tailwind + Supabase stack).

## ADR-003 — Reversible Academic Demo Defaults *(Retained & Refined in ADR-006)*
- **Date:** 2026-12-03
- **Status:** Active (refined by `ADR-006`)
- **Context:** Undecided commercial parameters in `ref/PROJECT_OVERVIEW.md` §21.
- **Decision:** Keep all business defaults explicitly marked `DEMO`, editable in Admin `settings`, and block affected demo transactions if a required setting is left unconfigured.

## ADR-004 — Visual Reference Gap & Brand Asset Strategy
- **Date:** 2026-12-03
- **Status:** Approved
- **Context:** `ref/Nike Zoom Shoe Design.jpeg` is absent from `ref/`; `ref/Dynamic Sneaker Logo Banner.png` (1774 × 887) is present.
- **Decision:** Follow `ref/DESIGN.md` v1.0 Kinetic Minimalism baseline + clean original SVG SEEKIN wordmark/emblem inspired by `Dynamic Sneaker Logo Banner.png`, using synthetic demo assets without third-party trademark infringement.

## ADR-005 — Owner-Authorized Phase 1 Stack & Scope Override (Supersedes ADR-001 & ADR-002)
- **Date:** 2026-12-03
- **Status:** Approved (Owner `continue` on Phase 1 Admin Panel & Database Prompt)
- **Context:** Owner issued "SEEKIN — Phase 1 Admin Panel & Database Development Prompt v1.0" mandating React + Vite + JavaScript (JS/JSX, no TypeScript) + Tailwind CSS + Supabase PostgreSQL/Auth/Storage (`@supabase/supabase-js`) and scoping Phase 1 to the **complete Owner Admin Panel (Modules A–H)** + **one consolidated root `database_setup.sql`** + **`DATABASE_SETUP_GUIDE.md`** (manual Supabase handoff).
- **Decision:**
  1. Remove/replace conflicting Next.js, TypeScript, `next-intl`, PGlite, custom scrypt/HMAC cookie auth, and split `supabase/migrations/` files.
  2. Standardize on **React + Vite + JavaScript (`.js`/`.jsx`) + Tailwind CSS + `@supabase/supabase-js`** (proposed supporting libs: `react-router-dom`, `@tanstack/react-query`, `react-hook-form`, `zod`, `lucide-react`, `recharts`, `@tanstack/react-table`, `vitest`, `@playwright/test`, `@axe-core/playwright`).
  3. Deliver **root `database_setup.sql`** (18 numbered sections, Supabase-native `auth.users` FK + TOTP MFA `aal2` + RLS + Storage + atomic RPCs) and **`DATABASE_SETUP_GUIDE.md`**.
  4. Defer customer storefront, separate staff/seller portals, live Razorpay/courier integrations, and AI shopping features out of Phase 1.
- **Consequences:** All `.ai/` docs, `package.json`, `src/`, and SQL deliverables follow the React+Vite+JS+Supabase architecture cleanly.

## ADR-006 — Phase 1 Manual Auth Provisioning, Demo Defaults & Multi-Seller Invoice Rule
- **Date:** 2026-12-03
- **Status:** Approved (Owner `continue`)
- **Context:** Client-side `supabase-js` cannot safely call Supabase Auth Admin APIs, and multi-seller invoice ownership + sample data behavior needed clarity.
- **Decision:**
  1. **Staff & Owner Provisioning:** Document manual Supabase Auth user creation + SQL/RPC role assignment in `DATABASE_SETUP_GUIDE.md` (no fake email-invite UI; Edge Function deferred unless separately approved and deployed).
  2. **Unconfigured Settings Guard:** `database_setup.sql` seeds essential roles, permissions, brands, taxonomy, and an explicitly flagged `is_configured = FALSE` commercial settings profile (or clearly toggleable demo baseline) so unconfigured tax/shipping/commission rules visibly warn and block affected actions until saved/confirmed by the owner in Admin Settings.
  3. **Invoice Issuer (Demo):** Record `SEEKIN (DEMO Platform Issuer)` as the default demo invoice issuer while preserving `seller_id` per `order_item` and `seller_commission_ledger` so future seller-issued invoicing remains reversible.
  4. **Opt-In Sample Transactions:** Include essential configuration seeds unconditionally in `database_setup.sql` Section 16A, and place sample synthetic products/suppliers/demo orders in a clearly separated, idempotent Section 16B `DO $$` block in `database_setup.sql`.

## ADR-007 — Standalone Idempotent `demo_seed.sql` & Local SVG Demo Assets
- **Date:** 2026-12-04
- **Status:** Implemented (Pending Owner SQL Execution)
- **Context:** Owner requested comprehensive academic demonstration data (100 products, ~600 variants, 150 customers, 300 orders over 6 months, 50 POs, 200+ invoices, 25 returns/exchanges, 15 coupons, 200 reviews, 10 sellers, 40 expenses, 8 banners, 30 notifications) in a standalone `demo_seed.sql` without recreating schema, touching `auth.users`, or inventing external image URLs.
- **Decision:**
  1. Generate 33 local Kinetic Minimalism SVG assets under `public/demo-assets/` (25 product visuals + 8 banners) served at `/demo-assets/*.svg` via existing `getPublicMediaUrl()` support for relative `/` paths.
  2. Populate `customers` (`profile_id = NULL`) and `sellers` (`owner_user_id = NULL`) without fabricating `auth.users` or `profiles` rows.
  3. Use a single preflighted, transaction-wrapped, idempotent `demo_seed.sql` (`ON CONFLICT DO NOTHING` + `'demo-seed-p-001'` guard) and document safe removal of demo rows respecting `trg_inventory_movements_immutable` and `trg_audit_logs_immutable`.
- **Consequences:** Existing `database_setup.sql`, owner credentials, and `settings` remain untouched; `demo_seed.sql` can be executed safely in Supabase SQL Editor.

## ADR-008 — Phase 2 Storefront & §6A Manual Razorpay UPI Scope Amendment
- **Date:** 2026-12-04
- **Status:** Approved (`P2-01` Owner `continue`; `P2-02` SQL execution pending manual run)
- **Context:** Owner issued "SEEKIN — Phase 2 Customer Website & Manual Razorpay Payment Development Prompt v2.0", adding the public/customer storefront on top of the existing Phase 1 admin database plus Section 6A manual Razorpay UPI proof submission & Admin verification workflow (`https://razorpay.me/@gauthamrshetty` + `QrCode.jpeg`).
- **Decision:**
  1. **Scope Amendment (§6A):** Permit COD (PIN-serviceable) and **manual Razorpay UPI proof submission + independent Admin verification (`aal2`)** in Phase 2, keeping gateway APIs/webhooks/auto-settlement/live card capture strictly out of scope.
  2. **Demo vs Live Asset Guard:** Because `ref/QrCode.jpeg` is currently missing and live activation requires separate explicit approval, keep public storefront builds in **demo simulated mode** (`non-payable placeholder + synthetic UTR`), strictly excluding `QrCode.jpeg` and `razorpay.me` links from `public/` and `dist/` until separately activated.
  3. **Route Partition:** Relocate Admin SPA routes from `/` & `/login` cleanly under `/admin/*` (`/admin`, `/admin/login`, `/admin/mfa`, `/admin/catalogue`, etc.) so Storefront owns `/` and `/login`, while keeping all Phase 1 Admin modules intact.
  4. **Zero Cost/Supplier Leakage:** Keep raw `variants` (`cost_paise`) and `inventory_balances` (`avg_cost_paise`) denied to `anon` and `customer`, serving public catalogue/search/PDP/cart data strictly via `SECURITY DEFINER` RPCs (`SET search_path = public, auth, extensions`).
  5. **Additive SQL Upgrade:** Ship standalone `database_phase2_storefront.sql` (`2.0.0-phase2`) for existing `1.0.0-phase1` Supabase projects and synchronize `database_setup.sql` for future fresh installs without re-running it on live data.
  6. **Dashboard Revenue Integrity:** Fix `DashboardPage.jsx` in `P2-06B` so `pending_payment`, unverified UPI, and demo records never inflate verified paid revenue.

## ADR-009 — Phase 3 Staff Panel, Granular RBAC Overrides & Backend Security Hardening
- **Date:** 2026-12-05
- **Status:** Approved (Owner `continue` on Phase 3 Staff Panel prompt)
- **Context:** Owner approved the Phase 3 repository & security audit (`P3-01`) extending SEEKIN with a dedicated Staff Panel (`/staff/*`), Admin Staff Management (`/admin/staff/*`), granular permissions + individual `allow`/`deny` overrides, operational task & support ticket workflows, and fixes for critical `FOR ALL` RLS, profile self-reactivation, and financial privilege leakage findings.
- **Decision:**
  1. **Three-Portal SPA Topology:** Extend existing SPA with `/staff/*` (`StaffLayout.jsx`, `StaffRoute.jsx`) and `/admin/staff/*` while preserving all `/` Customer Storefront and `/admin/*` Owner Admin routes.
  2. **Secure Onboarding Without Browser `service_role`:** Owner generates invite/staff records in `/admin/staff/create` with SHA-256 hashed activation tokens (`/staff/activate`), paired with Supabase Dashboard Auth provisioning or an optional documented server-side Edge Function template (`PHASE_3_DATABASE_SETUP_GUIDE.md`); zero real emails sent in academic demo mode.
  3. **Financial Segregation & Column Redaction:** Restrict `admin_verify_manual_payment` and `admin_record_refund` strictly to `finance:verify_payment` / `finance:refund` (owner-only by default), enforce unpaid-order dispatch block, mask customer PII without `customers:contact_read`, and hide `cost_paise`/`avg_cost_paise` without `catalogue:cost_read`.
  4. **Customer Support Minimal Integration:** Add minimal support ticket submission in `/help` and `/account/orders/:id` reusing `support_tickets` / `support_ticket_messages` (with RLS-enforced separation between customer-visible replies and staff internal notes).

## ADR-010 — Wholesale vs. Consumer Checkout Split, Pan-India PIN Fallback & Phase 3 Schema Alignment
- **Date:** 2026-12-06
- **Status:** Implemented (`wholesale_checkout_and_address_fix.sql` & `phase_3_staff_panel_upgrade.sql` pending confirmed live SQL run)
- **Context:** Owner requested (1) removing all `Primary: Demo Residency` seeded addresses, (2) a separate Business Wholesale checkout (`/b2b/checkout`) with a 20-unit minimum while keeping Consumer `/checkout` clean of GST/GSTIN/MOQ UI, (3) always-editable manual address fields + pan-India 6-digit PIN serviceability (`576212`), and (4) fixing Phase 3 SQL column mismatches uncovered against live `database_setup.sql`.
- **Decision:**
  1. Keep `/checkout` strictly consumer (`retail` mode) and `/b2b/checkout` strictly wholesale (`wholesale` mode, min 20 total units, max 500/variant). Filter `Demo Residency` addresses in both client helpers and SQL purge script.
  2. Default any valid 6-digit Indian PIN (`^[1-9][0-9]{5}$`) not explicitly blocked in `serviceable_pincodes` to pan-India serviceable, falling back to customer-entered state/`origin_state` for `place_of_supply_state`.
  3. Add missing `profiles.avatar_url` and `roles.is_active` additively in `phase_3_staff_panel_upgrade.sql`, align SQL queries to existing `inventory_balances.low_stock_threshold`, `customers.status`, `purchases.notes`, and `inventory_movements.movement_type`, expand `notifications.category` check, and guard all `CREATE POLICY` statements with `DROP POLICY IF EXISTS` for safe re-runs.

## ADR-011 — Step 8 Razorpay Gateway Edge Functions, GST Slabs & Canonical Production URL
- **Date:** 2026-12-07
- **Status:** Implemented (`step_8_payments_gst_prod.sql` & Edge Functions pending Owner credentialing/deploy)
- **Context:** Owner initiated Step 8 ("Payment Gateway, Razorpay, GST & Production Configuration") to support live/test-mode Razorpay Checkout, automatic HMAC-SHA256 signature & webhook verification, Razorpay refunds, Indian GST slabs (`0/5/12/18/28%`, CGST+SGST / IGST, inclusive/exclusive), formal GST PDF tax invoices, business profile/email preferences, and replacing hardcoded `window.location.origin` auth redirects with canonical `VITE_APP_URL`.
- **Decision:**
  1. **Zero Client Secrets:** Keep `RAZORPAY_KEY_SECRET`, `RAZORPAY_WEBHOOK_SECRET`, `SUPABASE_SERVICE_ROLE_KEY`, and optional `RESEND_API_KEY` strictly inside Supabase Edge Functions (`supabase/functions/`). Client builds receive only public keys (`VITE_RAZORPAY_TEST_KEY_ID` / `VITE_RAZORPAY_LIVE_KEY_ID`) and `VITE_APP_URL`.
  2. **Authoritative Server Verification:** `create-razorpay-order` computes payable amount exclusively from DB `orders.total_paise`; `verify-razorpay-payment` and `razorpay-webhook` verify Web Crypto HMAC-SHA256 signatures, cross-check Razorpay's API `GET /v1/payments/:id`, and commit inventory + immutable invoices idempotently via `SECURITY DEFINER` `service_role` RPCs (`backend_confirm_razorpay_payment`, `backend_issue_order_invoice`).
  3. **Backward Compatibility for Demo & Fixture E2E:** Preserve `cod`, `razorpay_manual_upi`, and `razorpay_test` (with Test Sandbox fallback when Edge Functions are undeployed in local/fixture runs), while unlocking `live_razorpay_enabled` cleanly in `/admin/settings` whenever Academic Demonstration Mode is unchecked.
  4. **Canonical URL Helper:** Route all Supabase Auth email/reset links through `buildAppUrl()` (`src/lib/appUrl.js`) preferring valid `VITE_APP_URL` and falling back to `window.location.origin` locally.
