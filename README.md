# SEEKIN — Storefront & Owner Admin Platform ("Best or Nothing")

**Tagline:** Best or Nothing  
**Stack:** React 19 + Vite 8 + JavaScript (`.js`/`.jsx`) + Tailwind CSS v4 + Supabase (PostgreSQL / Auth / Storage)

## Authoritative Documents
- **References (Read-Only):** `ref/PROJECT_OVERVIEW.md`, `ref/DESIGN.md`, `ref/Dynamic Sneaker Logo Banner.png`
- **Database Setup & Upgrade:** `database_setup.sql` (fresh-install baseline), `database_phase2_storefront.sql` (Phase 2 upgrade), `demo_seed.sql`, `DATABASE_SETUP_GUIDE.md`
- **Reports & Agent Memory:** `PHASE_2_COMPLETION_REPORT.md`, `AGENTS.md`, `.ai/*`

## Routes
- **Customer Storefront:** `/`, `/shop`, `/product/:slug`, `/cart`, `/wishlist`, `/checkout`, `/order-confirmation`, `/track-order`, `/offers`, `/b2b`, `/login`, `/register`, `/account/*`, `/help`, `/policies/:key`
- **Owner / Staff Admin Panel (TOTP MFA `aal2`):** `/admin/login`, `/admin/mfa`, `/admin`, `/admin/catalogue`, `/admin/inventory`, `/admin/pricing`, `/admin/orders`, `/admin/customers`, `/admin/marketplace`, `/admin/settings`, `/admin/governance`

## Local Setup & Commands (`pnpm`)
1. Install dependencies (this repo uses `pnpm`, not `npm`):
   ```powershell
   pnpm install
   ```
2. Complete manual Supabase setup in `DATABASE_SETUP_GUIDE.md`, copy `.env.example` to `.env.local`, and set `VITE_SUPABASE_URL` and `VITE_SUPABASE_PUBLISHABLE_KEY` (keep `VITE_LIVE_MANUAL_UPI=false` in demo mode).
3. Start development server:
   ```powershell
   pnpm dev
   ```
4. Verification commands:
   - `pnpm lint` — ESLint checks across JS/JSX files
   - `pnpm test` — Vitest unit tests (`tests/unit/core.test.js`, `tests/unit/storefront.test.js`)
   - `pnpm build` — Production Vite bundle check
   - `pnpm exec playwright install && pnpm test:e2e` — Playwright E2E + axe-core checks against `http://127.0.0.1:5173`
