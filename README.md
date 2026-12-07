# SNEAKIN — Storefront, Owner Admin & Staff Operations Platform ("Best or Nothing")

**Tagline:** Best or Nothing  
**Project Scope:** Single-retailer, multi-brand B2C sneaker, apparel, and accessories e-commerce platform (`MCA Academic Demonstration Project`). All listed brand trademarks and manufacturer references belong to their respective owners; bundled catalog prices, stock counts, Razorpay Test Mode transactions (`rzp_test_*` / Sandbox), and printable DEMO receipts are explicitly labelled for academic demonstration.  
**Stack:** React 19 + Vite 8 + JavaScript (`.js`/`.jsx`) + Tailwind CSS v4 + Supabase (PostgreSQL / Auth / Storage)

## Authoritative Documents
- **References (Read-Only):** `ref/PROJECT_OVERVIEW.md`, `ref/DESIGN.md`, `ref/Dynamic Sneaker Logo Banner.png`
- **Database Setup & Additive Migrations (Manual SQL Editor):** `database_setup.sql` (fresh-install baseline — do not re-run), `database_phase2_storefront.sql`, `phase_3_staff_panel_upgrade.sql`, `sneakin_extensions_upgrade.sql` (`3.1.0-extensions`: `model_3d`/`spin_360` media + `razorpay_test` RPC), `demo_seed.sql`, `DATABASE_SETUP_GUIDE.md`
- **Reports & Agent Memory:** `PHASE_2_COMPLETION_REPORT.md`, `PHASE_3_COMPLETION_REPORT.md`, `AGENTS.md`, `.ai/*`

## Routes
- **Customer Storefront:** `/`, `/shop`, `/product/:slug`, `/compare`, `/sneaker-guide`, `/cart`, `/wishlist`, `/checkout`, `/order-confirmation`, `/track-order`, `/offers`, `/login`, `/register`, `/account/*`, `/account/notifications`, `/help`, `/policies/:key` (legacy `/b2b*` routes redirect cleanly to retail `/shop`)
- **Owner / Admin Panel (TOTP MFA `aal2`):** `/admin/login`, `/admin/mfa`, `/admin`, `/admin/catalogue` (includes CSV export, sort order & `.glb`/`.gltf`/`spin_360` uploads), `/admin/inventory`, `/admin/pricing`, `/admin/orders`, `/admin/customers`, `/admin/staff/*`, `/admin/settings`, `/admin/governance`
- **Staff Operations Panel (`/staff/*`, TOTP MFA `aal2` + RBAC):** `/staff/login`, `/staff/mfa`, `/staff/activate`, `/staff/dashboard`, `/staff/orders/*`, `/staff/catalogue`, `/staff/inventory`, `/staff/customers`, `/staff/support`, `/staff/shipments`, `/staff/returns`, `/staff/tasks`, `/staff/notifications`, `/staff/activity`, `/staff/reports`, `/staff/profile`

## Local Setup & Commands (`pnpm`)
1. Install dependencies (this repo uses `pnpm`, not `npm`):
   ```powershell
   pnpm install
   ```
2. Complete manual Supabase setup (`DATABASE_SETUP_GUIDE.md`, plus `sneakin_extensions_upgrade.sql` for 3D/360 media & Razorpay Test Mode RPC), copy `.env.example` to `.env.local`, and configure `VITE_SUPABASE_URL` and `VITE_SUPABASE_PUBLISHABLE_KEY` (`VITE_LIVE_MANUAL_UPI=false` for demo mode; optional `VITE_RAZORPAY_TEST_KEY_ID` with `rzp_test_*`). Never put `SUPABASE_SERVICE_ROLE_KEY` in client env files.
3. Start development server:
   ```powershell
   pnpm dev
   ```
4. Verification commands:
   - `pnpm lint` — ESLint checks across JS/JSX files
   - `pnpm test` — Vitest unit tests (`tests/unit/*.test.js` — 6 files, 32 tests)
   - `pnpm build` — Production Vite bundle + PWA manifest/service worker check
   - Fixture Playwright + `axe-core` E2E (start dev server with `VITE_SUPABASE_URL=https://seekin-test.invalid`, then run `$env:SEEKIN_E2E_FIXTURES='1'; pnpm.cmd test:e2e --workers 2`)

## 5-Minute Academic Demo Walkthrough
1. **Home (`/`) & Genuine Sneaker Reference (`/sneaker-guide`):** Inspect Kinetic Minimalism hero carousel, verified B2C navigation, and the 16-model manufacturer reference guide linking cleanly without fake merchant prices.
2. **Intelligent Search & Catalogue (`/shop`):** Open header search (`Search catalogue`), inspect Trending/Recent searches, type partial/typo queries (`runer`), filter by size/colour/availability across reloads, and click `Compare` on up to 3 sneakers.
3. **Premium PDP (`/product/:slug`) & Comparison (`/compare`):** Switch `Gallery` and `360° Interactive View`, toggle `UK` / `US` / `EU` / `CM` sizing and open the international Size Guide modal, save an out-of-stock Back-in-Stock alert (`/account/notifications`), and inspect side-by-side specs at `/compare`.
4. **Checkout & Order Lifecycle (`/checkout` -> `/account/orders`):** Apply a demo coupon, compare `COD`, `Manual UPI Proof (DEMO)`, and `Razorpay Test Mode (Sandbox)`, complete an idempotent order, print the DEMO receipt, or trigger `Reorder Items`.
5. **Admin Catalogue Media & CSV (`/admin/catalogue`):** Sign in via owner TOTP MFA to reorder media, upload `.glb`/`.gltf` 3D assets or 360° frame sequences, and export the catalogue CSV safely.
