# ARCHITECTURE.md — SEEKIN Phase 1 & Phase 2 Technical Architecture

**Status:** React + Vite + JavaScript (JS/JSX) + Tailwind CSS + Supabase (`ADR-005`, extended for Phase 2 Storefront in `ADR-008` and Phase 3 Staff Panel in `ADR-009`).

## 1. System Topology (Storefront + Admin + Staff SPA + Supabase Backend)
- **Frontend:** Single Vite SPA hosting three distinct experiences: Customer Storefront (`/`), Owner Admin Panel (`/admin/*`, `/admin/staff/*`), and Staff Operations Panel (`/staff/*`, `/staff/login`, `/staff/activate`, `/staff/mfa`) using React, React Router (`react-router-dom`), TanStack Query (`@tanstack/react-query`), React Hook Form + Zod, Lucide icons (`lucide-react`), Recharts, TanStack Table (`@tanstack/react-table`), Tailwind CSS (`src/styles/tokens.css` + `src/styles/globals.css`).
- **Backend / Database:** Supabase Managed PostgreSQL + Auth + Storage (`product-media`, `private-documents`), upgraded via `database_phase2_storefront.sql`, `checkout_settings_fix.sql`, `wholesale_checkout_and_address_fix.sql`, and `phase_3_staff_panel_upgrade.sql` (`3.0.0-phase3`).
- **Testing:** Vitest + Playwright & `@axe-core/playwright`.

## 2. Directory Layout
```text
c:\ecommerce\
├── ref/                        # Read-only design & requirements baselines
├── .ai/                        # Persistent agent memory & ADRs
├── database_setup.sql          # Sole consolidated 18-section Supabase SQL setup
├── DATABASE_SETUP_GUIDE.md     # Manual Supabase SQL Editor & verification guide
├── .env.example                # VITE_SUPABASE_URL & VITE_SUPABASE_ANON_KEY template
├── index.html                  # Vite HTML entry + Google Fonts (Inter, Barlow Condensed)
├── package.json                # React + Vite + JS scripts & dependencies
├── vite.config.js              # Vite + React + Tailwind configuration
├── vitest.config.js            # Vitest configuration
├── eslint.config.js            # Flat ESLint config for React JS/JSX
├── src/
│   ├── main.jsx                # React root mount + QueryClient + Auth/Theme providers
│   ├── app/                    # Router, AdminLayout (sidebar/topbar/mobile drawer), route guards
│   ├── components/             # Reusable accessible UI primitives, SeekinLogo, dialogs, tables
│   ├── features/admin/         # Modules A–H (auth/mfa, dashboard, catalogue, inventory, pricing, orders, marketplace, settings)
│   ├── lib/                    # supabase.js, money.js, tax.js, csv.js, validators.js, theme.js
│   ├── services/               # Supabase queries, RPC wrappers, Storage helpers
│   └── styles/                 # tokens.css (light + dark semantic tokens) & globals.css
└── tests/                      # Vitest unit/integration tests & Playwright E2E/a11y specs
```

## 3. Security & Transactional Boundaries
- **No `VITE_` Secrets:** Only `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` exist in client config.
- **No Client Access to `auth.users`:** All identity metadata lives in `public.profiles` synced via controlled signup/manual instructions and protected by RLS.
- **Transactional Business Logic in PostgreSQL RPCs:** Stock movements, PO receipts, bulk CSV commits, demo order creation, order transitions, returns/inspection restock, refunds, and role assignment execute inside `SECURITY DEFINER` RPCs with `SET search_path = public, auth`, `auth.uid()`, permission checks, MFA (`aal2`) enforcement, and deterministic row locks.
- **Module-to-Data Map:** Maintained in `.ai/DATABASE_SCHEMA.md` and synchronized with `database_setup.sql`.
