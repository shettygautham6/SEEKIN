# HANDOFF.md — SEEKIN Complete Agent-Independent Development Handoff

**Last Updated:** 2026-12-06T16:45:00+05:30 (Asia/Kolkata / IST)  
**Workspace Root:** `c:\ecommerce`  
**Git Status:** Local repository initialized on `main` (`origin` -> `https://github.com/shettygautham6/SEEKIN.git`); Phase 3 changes present as uncommitted working tree / untracked files awaiting commit & GitHub auth push.

---

## 1. Project Objectives & Requirements
**SEEKIN — Best or Nothing** is an MCA academic hybrid B2C/D2C/B2B multi-brand footwear, apparel, and accessories e-commerce platform targeting India (INR integer paise storage, GST awareness, local/pan-India PIN delivery, 7-day returns). It operates as three segregated experiences on one Supabase PostgreSQL backend:
1. **Customer Website (`/`)**: Multi-language (EN/HI/KN), light/dark Kinetic Minimalism storefront with catalog browse/search, PDP, consumer cart & `/checkout`, **separate Business Wholesale** `/b2b` & `/b2b/checkout` (minimum 20 units at tiered wholesale prices), customer auth, order tracking, DEMO invoices, 7-day returns, manual UPI proof demo flow, and customer support request submission.
2. **Owner Admin Panel (`/admin/*`)**: Complete business governance (`Modules A–H`: Analytics dashboard, Catalogue & CSV import, Suppliers/POs/Inventory, Pricing/GST/Promos, Orders/Returns/Manual UPI Verification Queue, Customers/Reviews, Seller Moderation, Settings & Configuration, and Staff/Role Management `/admin/staff/*`).
3. **Staff Operations Panel (`/staff/*`)**: Dedicated employee workspace enforcing active staff lifecycle, TOTP MFA (`aal2`), granular role + per-user Allow/Deny overrides, masked PII by default, order packing/processing, inventory/receiving, shipments/return inspections, customer support tickets, operational tasks, notifications, audit activity, and operational reports — **strictly excluding** financial approvals (UPI UTR verification, refunds), settings changes, payroll, attendance, live payment gateways, or live courier APIs.

---

## 2. Technology Stack & Architecture
- **Frontend SPA (`package.json`, `vite.config.js`):** React `19.3.1`, Vite `8.4.1`, JavaScript (`.js`/`.jsx` only — zero TypeScript), Tailwind CSS `4.3.5`, `react-router-dom` `7.18.7`, `@tanstack/react-query` `5.108.4`, `react-hook-form` `7.92.0`, `zod` `4.6.7`, `lucide-react` `1.87.0`, `recharts` `3.11.3`, `@tanstack/react-table` `9.3.1`.
- **Package Manager:** `pnpm` exclusively.
- **Testing & A11y:** Vitest `5.1.2`, Playwright `1.65.2` (system Chrome channel in `playwright.config.js` hitting `http://localhost:5173`), `@axe-core/playwright` `4.14.1`.
- **Backend (`src/lib/supabase.js`, `.env.example`):** Supabase Managed PostgreSQL + Auth + Storage (`product-media` public bucket, `private-documents` private bucket with owner-scoped payment proofs). Client bundle reads only `VITE_SUPABASE_URL`, `VITE_SUPABASE_PUBLISHABLE_KEY` / `VITE_SUPABASE_ANON_KEY`, `VITE_APP_NAME`, `VITE_DEMO_MODE`, and `VITE_LIVE_MANUAL_UPI` (`false` in public builds; no `SUPABASE_SERVICE_ROLE_KEY` in client code). Business calculations, stock locks, order transitions, quotes, and staff operations run inside PostgreSQL `SECURITY DEFINER` RPCs (`SET search_path = public, auth[, extensions]`).
- **Schema Table Groups (`72` Phase 1+2 tables + `10` Phase 3 tables):**
  - Identity/RBAC: `profiles`, `roles`, `permissions`, `role_permissions`, `user_roles` (+ Phase 3 `staff_profiles`, `staff_invitations`, `staff_permission_overrides`, `staff_location_assignments`)
  - Catalogue/Pricing: `brands`, `categories`, `product_types`, `activities`, `size_charts`, `option_types`, `option_values`, `products`, `variants`, `product_media`, `price_tiers`, `tax_classes`, `tax_rates`, `promotions`
  - Inventory/Supply: `suppliers`, `variant_suppliers`, `purchases`, `purchase_items`, `receipts`, `stock_locations`, `inventory_balances`, `inventory_movements`, `reservations`
  - Customers/Orders/Fulfilment/Support: `customers`, `addresses`, `business_accounts`, `carts`, `cart_items`, `wishlists`, `wishlist_items`, `orders`, `order_addresses`, `fulfilment_groups`, `order_items`, `order_status_history`, `payment_records`, `manual_payment_submissions`, `refunds`, `shipments`, `tracking_events`, `returns`, `return_items`, `exchanges`, `invoices` (+ Phase 3 `staff_order_assignments`, `staff_tasks`, `staff_task_history`, `support_tickets`, `support_ticket_messages`, `support_ticket_history`)
  - System/Audit: `notifications`, `audit_logs`, `settings`, `serviceable_pincodes`, `reviews`, `banners`, `content_sections`, `schema_versions`.
- **Verified Assumption Boundaries:** All Supabase integration facts come from checked-in SQL scripts, frontend services, and prior owner-confirmed live checks; remote SQL execution cannot be run by local agents and requires manual Owner SQL Editor runs.
- **Key Source Structure:**
  - `src/app/`: `App.jsx`, `AuthContext.jsx`, `CustomerContext.jsx`, `ProtectedRoute.jsx`, `CustomerRoute.jsx`, `StaffRoute.jsx`, `StorefrontLayout.jsx`, `AdminLayout.jsx`, `StaffLayout.jsx`.
  - `src/features/{storefront,admin,staff}/`: Route-lazy feature modules.
  - `src/services/{storefrontApi,adminApi,staffApi}.js`: Supabase RPC/query/Storage wrappers.
  - `src/lib/`: `money.js` (paise integer math), `tax.js`, `csv.js` (formula-injection safe), `validators.js`, `settingsConfig.js`, `storefrontHelpers.js`, `staffHelpers.js`, `i18n.js`, `theme.js`.
  - `src/hooks/usePincodeAutofill.js`, `src/components/storefront/DeliveryMapModal.jsx` (OpenStreetMap + Nominatim + GPS).

---

## 3. Feature Status: Verified vs. Implemented Pending Verification

### Customer Website (`/`)
- **Verified Working (Build + E2E + Live RPCs prior to Phase 3):**
  - Storefront shell, `EN/HI/KN` switcher, light/dark toggle, `20/20` homepage SVG assets (`public/demo-assets/*.svg`), zero horizontal overflow on `1440px` & `320px` + `0` `axe-core` violations.
  - Browse (`/shop`, `/b2b`, filters, search), PDP (`/product/:slug`, `/product/:slug?mode=wholesale`), PIN-first delivery check + always-editable manual address + **Update via Map** modal.
  - Consumer `/checkout` (strictly hides Company Name, Billing GSTIN, GST tax rows, Pricing Mode, and min-20 qty) vs. Wholesale `/b2b/checkout` (enforces min 20 total units, shows wholesale tiers, GST, Billing GSTIN, inline bulk qty controls).
  - Removal/filtering of all `Primary: Demo Residency` addresses in UI (`AccountPages.jsx`, `CheckoutPage.jsx`) and `demo_seed.sql`.
  - Demo-mode Manual UPI guard (`VITE_LIVE_MANUAL_UPI=false` verified: zero `razorpay.me` or `QrCode.jpeg` in `dist/`).
- **Implemented, Not End-to-End Tested Live:**
  - Authenticated customer login/signup cart & wishlist DB merge, live COD / Manual UPI order placement (`place_order`), customer support ticket creation on `/help` (`storefront_create_support_ticket`), and Pan-India PIN (`^[1-9][0-9]{5}$`, e.g. `576212`) + wholesale SQL checkout changes (pending manual execution of `wholesale_checkout_and_address_fix.sql` if not already run).
- **Partially Addressed / Missing:**
  - `/account/orders/:id` does not yet have a dedicated "Raise Support Ticket for this Order" shortcut button (currently customer support submission lives on `/help`).

### Owner Admin Panel (`/admin/*`)
- **Verified Working:**
  - `/admin/login` (zero overflow & `0` axe-core violations), MFA (`aal2`) route guard, live Admin `SettingsPage.jsx` confirmation flow (`app_inspect_checkout_settings` returned `ready: true`), `DashboardPage.jsx` excluding unverified `pending_payment` orders from paid GMV.
- **Implemented, Pending Live DB / E2E Interactive Verification:**
  - Modules B–G interactive CRUD E2E tests (`CataloguePage`, `InventoryPage`, `PricingPage`, `OrdersPage` Manual UPI verification queue, `CustomersPage`, `MarketplacePage`).
  - Phase 3 Admin Staff Management Centre (`/admin/staff`, `/admin/staff/create`, `/admin/staff/:id`, `/admin/staff/roles`, `/admin/staff/tasks`, `/admin/staff/reports`) — **builds & lints cleanly; requires `phase_3_staff_panel_upgrade.sql` execution before live testing**.

### Staff Operations Panel (`/staff/*`)
- **Verified (Unit + Build + Public/Guard E2E):**
  - `/staff/login` (show/hide password), `/staff/activate`, `/staff/forgot-password`, `/staff/access-denied`, and unauthenticated `/staff/dashboard` redirect pass E2E + `axe-core` across `320px`–`1920px`.
  - `evaluateEffectivePermissions` (`deny` > `allow` > role; suspended = deny all), `filterStaffNavItems`, PII masking unit tests pass (`25/25` unit suite).
- **Implemented, Pending SQL Migration Execution (`EXECUTION PENDING`):**
  - `StaffLayout`, `StaffRoute`, `StaffDashboardPage`, `StaffOrdersPages`, `StaffCataloguePages`, `StaffInventoryPages` (aligned to `low_stock_threshold`), `StaffCustomersPages`, `StaffSupportPages`, `StaffShipmentsReturnsPages`, `StaffTasksNotificationsPages`, `StaffProfileActivityReportsPages`.

---

## 4. Supabase Database Schema & Migration State

| Script | Target / Purpose | Execution Status | Important Rule |
|---|---|---|---|
| `database_setup.sql` | Original fresh-install consolidated baseline | **Executed** (`1.0.0-phase1` live DB) | **DO NOT RE-RUN** on existing live Supabase DB (synchronized through Phase 2 fixes only). |
| `demo_seed.sql` | 102 products, 603 variants, 150 customers, 301 orders (`Demo Residency` seed removed later) | **Executed & Verified** (`0` negative balances/mismatches) | Do not re-run unnecessarily. |
| `database_phase2_storefront.sql` | Phase 2 tables (`carts`, `wishlists`, `manual_payment_submissions`) & 18 storefront RPCs | **Executed** (Owner confirmed; 6+ public RPCs verified HTTP `200`) | Section 10 SQL query table output was not pasted verbatim. |
| `checkout_settings_fix.sql` | Settings diagnostics, `admin_confirm_store_settings`, unregistered GST handling | **Executed & Verified Live** (`ready: true`, HTTP `200` on quotes) | Verified with Owner confirmation in `/admin/settings`. |
| `wholesale_checkout_and_address_fix.sql` | Purge `Demo Residency` rows in `public.addresses`, `qty <= 500`, `checkout_mode = 'wholesale'` (20-unit MOQ), Pan-India valid 6-digit PIN fallback + `place_of_supply_state` null fix | **Generated; Live Run Unconfirmed/Pending** | Safe, idempotent; preserves `orders` & `order_addresses`. |
| `phase_3_staff_panel_upgrade.sql` | 10 Phase 3 tables (`staff_profiles`, `staff_invitations`, `staff_permission_overrides`, `staff_location_assignments`, `staff_order_assignments`, `staff_tasks`, `staff_task_history`, `support_tickets`, `support_ticket_messages`, `support_ticket_history`), 35 granular permissions, `FOR ALL` RLS replacement, `profiles` guard, financial RPC hardening, 30+ RPCs | **Generated; EXECUTION PENDING** | Fixed 7 schema mismatches (`avatar_url`, `roles.is_active`, `low_stock_threshold`, `customers.status`, `purchases.notes`, `inventory_movements` constraint, `notifications.category` constraint) + idempotent `DROP POLICY IF EXISTS`. Follow `PHASE_3_DATABASE_SETUP_GUIDE.md`. |

---

## 5. Authentication & Authorization Architecture
- **Three Session Scopes:**
  - **Customer (`CustomerRoute.jsx`, `CustomerContext.jsx`):** Self-registration triggers `handle_new_auth_user()` assigning `'customer'` role only; zero `/admin/*` or `/staff/*` access.
  - **Owner / Admin (`ProtectedRoute.jsx`, `AuthContext.jsx`):** Requires `auth.session`, active `public.profiles`, active admin/staff role, and Supabase TOTP MFA (`aal === 'aal2'`).
  - **Staff (`StaffRoute.jsx`, `AuthContext.jsx`):** Rejects `profiles.is_active = FALSE` or `staff_profiles.status IN ('suspended','deactivated','invited','pending_activation')`; redirects unactivated invited users to `/staff/activate`; requires `aal2`; enforces per-route permission (`perm` / `anyPerms`) with `/staff/access-denied`.
- **Onboarding Without Browser `service_role`:** Owner creates `staff_invitations` in `/admin/staff/create` (stores SHA-256 `token_hash` only; displays one-time activation code + Staff Code). Owner provisions the Auth user in Supabase Dashboard (no real emails sent in demo mode). Staff signs in at `/staff/login`, enrolls TOTP at `/staff/mfa`, and activates at `/staff/activate` (`staff_activate_invitation()`).
- **Backend RBAC Precedence (`app_has_permission` in `phase_3_staff_panel_upgrade.sql`):** Inactive profile/staff -> Deny; Owner -> Allow all; Owner-only locked perms (`governance:manage`, `settings:write`, `finance:verify_payment`, `finance:refund`, `staff:manage`) -> Deny for non-owners; Explicit `staff_permission_overrides.effect = 'deny'` -> Deny; Explicit `'allow'` -> Allow; Role `role_permissions` -> Allow; Location scope check (`enforce_location_scope`) in inventory RPCs; Default Deny.

---

## 5A. Important Architectural Decisions & Rationale ([`.ai/DECISIONS.md`](DECISIONS.md))
- **`ADR-005` Stack Pivot to React + Vite + JS/JSX + Supabase:** Replaced initial Next.js/TS/PGlite sketches to match the owner-mandated Vite SPA + managed Supabase PostgreSQL/Auth/RLS stack (`pnpm` only).
- **`ADR-006` & `ADR-009` Non-`service_role` Staff Onboarding & Financial Segregation:** Client code never holds `service_role` keys; owner creates hashed activation invites (`/admin/staff/create`), Auth accounts are created in Supabase Dashboard, and staff activate post-TOTP MFA (`/staff/activate`). Payment verification (`finance:verify_payment`) and refunds (`finance:refund`) are strictly segregated from `staff_orders` to Owner-only.
- **`ADR-007` Local Studio SVG Demo Assets (`public/demo-assets/`):** Avoids external third-party hotlinks or trademark violations while supporting relative-path resolution alongside Supabase Storage URLs.
- **`ADR-008` Phase 2 Manual UPI Demo Guard & Route Partition:** Keeps live `QrCode.jpeg` / `razorpay.me` disabled in public bundles (`VITE_LIVE_MANUAL_UPI=false`) and moves Admin cleanly under `/admin/*` so Storefront owns `/`.
- **`ADR-010` Consumer `/checkout` vs. Wholesale `/b2b/checkout` & Pan-India PIN Fallback:** Prevents B2B GST/MOQ fields from appearing in retail checkout, removes all `Primary: Demo Residency` seeded addresses, lets any valid 6-digit Indian PIN checkout without failing on the small seeded PIN table, and aligns Phase 3 SQL columns (`profiles.avatar_url`, `roles.is_active`, `low_stock_threshold`, `customers.status`).

---

## 6. Design System & UI Requirements (`ref/DESIGN.md`)
- **Theme:** Kinetic Minimalism — Primary Ink `#161616`, Canvas `#FFFFFF`, Soft Surface `#F7F7F9`, Energy Pink `#F04485`, Strong Accent `#B51E58`, Focus `#2459C4`. Both light and dark modes via CSS tokens (`src/styles/tokens.css`, `src/styles/globals.css`).
- **Typography:** Display `Barlow Condensed` uppercase bold; Body `Inter` + fallback `Noto Sans Devanagari` / `Noto Sans Kannada` (`index.html`).
- **Layout & Accessibility:** 4px spacing grid, >= 44px touch targets, accessible `useId()` form label binding (`Primitives.jsx`), zero horizontal overflow `320px`–`1920px`, WCAG 2.2 AA (`@axe-core/playwright` enforced).

---

## 7. Previous Errors & Successful Solutions (Do Not Reintroduce)
1. **`referenceError: Cannot access 'quote' before initialization` (`ISS-012`):** `CheckoutPage.jsx` read `quote?.ready` before `const quote = quoteQuery.data;`. Fixed declaration order.
2. **PostgreSQL SQLSTATE `55000: record "v_promo" is not assigned yet` (`ISS-011`):** In `storefront_quote_checkout`, reading `v_promo.id` when `v_coupon_code IS NULL` failed. Fixed by using scalar `v_applied_promo_id` & `v_applied_coupon_code` initialized to `NULL`.
3. **`ERROR 42703: column "avatar_url" of relation "profiles" does not exist` (plus 6 other SQL mismatches):** Running `phase_3_staff_panel_upgrade.sql` against live `database_setup.sql` failed because Phase 1 `profiles` lacked `avatar_url`, `roles` lacked `is_active`, `inventory_balances` used `low_stock_threshold` (not `reorder_threshold`), `customers` used `status` (not `is_blocked`), `purchases` lacked `expected_at`, and `inventory_movements` / `notifications` had strict `CHECK` constraints. Fixed all 7 in `phase_3_staff_panel_upgrade.sql` and synced `StaffInventoryPages.jsx`.
4. **PostgreSQL `null value in column "place_of_supply_state"`:** Adding Pan-India PIN fallback (e.g. `576212`) caused `v_pin.state` to be `NULL`. Fixed via `COALESCE(NULLIF(v_pin.state, ''), NULLIF(v_state, ''), v_origin_state)` in `wholesale_checkout_and_address_fix.sql`.
5. **Windows PowerShell & Localhost Pitfalls:**
   - Vite dev server binds IPv6 `[::1]:5173`; always use `http://localhost:5173`, NOT `127.0.0.1:5173`.
   - Use `;` instead of `&&` in PowerShell.
   - Beware PowerShell double-quoted `$`-interpolation corrupting PostgreSQL `$$` dollar quotes (verify with `Select-String -Pattern 'AS \$[^$]'`).
   - `git` is installed at `"C:\Program Files\Git\cmd\git.exe"` (not always on default shell `PATH`).

---

## 8. Testing Results Summary (Exact Observed State)
- **After final source edit (`StaffInventoryPages.jsx` `low_stock_threshold` fix, `2026-12-06T16:08`):**
  - `pnpm lint` -> **PASS** (`0` errors, `0` warnings).
  - `pnpm test` -> **PASS** (`4` files, `25/25` unit tests in `747ms`: `core.test.js` 8, `settings.test.js` 6, `storefront.test.js` 8, `staff.test.js` 3).
  - `pnpm build` -> **PASS** (`vite build` succeeded in `1.04s`).
- **Before the 2-line `low_stock_threshold` edit (`2026-12-05T12:51`):**
  - `pnpm test:e2e` -> **PASS** (`12/12` Playwright + `axe-core` tests in `14.9s` across `desktop-chrome` 1440px & `mobile-320` 320px). **Needs re-run after documentation/SQL updates to establish fresh post-final-edit E2E signoff.**
- **SQL Migration Verification:** Live execution of `phase_3_staff_panel_upgrade.sql` is **NOT YET VERIFIED** in Supabase.

---

## 9. Remaining Tasks in Priority Order & Exact Next Task
1. **Priority 1 (Exact Next Action — Owner Manual Gate):** Execute `wholesale_checkout_and_address_fix.sql` (if not yet executed) and `phase_3_staff_panel_upgrade.sql` in Supabase SQL Editor, then run and inspect the 4 verification queries in `PHASE_3_DATABASE_SETUP_GUIDE.md` Section 4.
2. **Priority 2:** Re-run `pnpm test:e2e` cleanly (note: ensure dev server or Playwright `webServer` is running at `http://localhost:5173`).
3. **Priority 3:** Live interactive verification of Phase 3 against Supabase:
   - Owner `/admin/staff/create` -> create Supabase Auth user -> Staff `/staff/login` -> `/staff/mfa` -> `/staff/activate`.
   - Test `allow`/`deny` overrides, suspension revocation, `staff_orders` payment/refund denial, masked PII toggle, inventory transfers/adjustments, support ticket internal notes vs customer replies, and task Kanban updates.
4. **Priority 4:** Add a quick "Raise Support Ticket for This Order" link/form inside `/account/orders/:id` (`CustomerOrdersPage.jsx`) prefilling `order_id`.
5. **Priority 5:** Commit Phase 3 files cleanly to `main` and push to `https://github.com/shettygautham6/SEEKIN.git` once GitHub auth completes.
