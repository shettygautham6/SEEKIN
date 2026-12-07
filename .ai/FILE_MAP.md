# FILE_MAP.md — SEEKIN Workspace File Map

| Path | Responsibility |
|---|---|
| `ref/*` | Read-only baseline specs (`DESIGN.md`, `PROJECT_OVERVIEW.md`) & logo concept banner |
| `AGENTS.md`, `.ai/*`, `README.md`, `PHASE_2_COMPLETION_REPORT.md`, `PHASE_3_COMPLETION_REPORT.md` | Agent governance, ADRs, ERD/RBAC/RPC specs, live handoff, test logs & Phase 2/3 completion reports |
| `database_setup.sql`, `database_phase2_storefront.sql`, `checkout_settings_fix.sql`, `wholesale_checkout_and_address_fix.sql`, `phase_3_staff_panel_upgrade.sql` | Consolidated schema, Phase 2 storefront upgrade, Settings fix, Pan-India PIN / Wholesale MOQ fix, and Phase 3 Staff Panel & Security Hardening SQL (`3.0.0-phase3`) |
| `DATABASE_SETUP_GUIDE.md`, `PHASE_3_DATABASE_SETUP_GUIDE.md`, `PHASE_3_ROLE_PERMISSION_MATRIX.md`, `PHASE_3_SECURITY_AUDIT.md` | Setup verification guides, RBAC evaluation spec, and backend RLS audit |
| `demo_seed.sql` | Standalone idempotent academic demo seed (real addresses, zero `Demo Residency`) |
| `public/demo-assets/*.svg` | 33 local Kinetic Minimalism SVG assets (25 upgraded studio product SVGs + 8 XML-escaped banners) |
| `package.json`, `pnpm-lock.yaml`, `vite.config.js`, `vitest.config.js`, `eslint.config.js`, `playwright.config.js`, `index.html`, `.env.example`, `.gitignore`, `.github/workflows/ci.yml` | React + Vite + JS/JSX build, font fallbacks, lint, unit, E2E + a11y, and CI configuration |
| `src/styles/tokens.css`, `src/styles/globals.css` | Kinetic Minimalism light/dark CSS tokens, typography, and reduced-motion rules |
| `src/lib/{supabase,money,tax,csv,validators,theme,cn,i18n,settingsConfig,storefrontHelpers,staffHelpers}.js` | Supabase client, integer-paise INR math, GST math, formula-safe CSV, Zod schemas, theme, EN/HI/KN localization, settings validation, storefront & staff RBAC/PII helpers |
| `src/services/{adminApi,storefrontApi,staffApi}.js` | Admin, Storefront, and Staff Supabase RPC/query/Storage wrappers |
| `src/components/ui/{SeekinLogo,Primitives}.jsx` | Original SEEKIN SVG brand mark & accessible UI primitives |
| `src/components/storefront/{ProductCard,CartDrawer,DeliveryMapModal}.jsx` | Storefront cards, slide-over bag drawer & OSM/Nominatim map picker |
| `src/app/{AuthContext,CustomerContext,ProtectedRoute,CustomerRoute,StaffRoute,AdminLayout,StaffLayout,StorefrontLayout,App}.jsx` | Three-portal Storefront (`/`) + Admin (`/admin/*`) + Staff (`/staff/*`) routing, MFA guards, guest/DB cart merge |
| `src/features/storefront/**/*` | Homepage, Multi-Facet Catalogue/Search, `/b2b` & `/b2b/checkout` (min 20 units), PDP, Cart/Wishlist, Consumer `/checkout`, Manual UPI Proof Panel, Track Order, Account & Help Ticket Form |
| `src/features/admin/**/*` | Modules A–H (`/admin/*`), Manual UPI Verification Queue, Settings Confirmation, and Owner Staff Governance (`/admin/staff/*`) |
| `src/features/staff/**/*` | Phase 3 Staff Portal: Auth/MFA/Activation, Dashboard, Orders, Catalogue, Inventory/Movements/Receiving, Customers (masked PII), Support Tickets, Shipments/Returns, Tasks, Notifications, Activity, Reports, Profile/Security |
| `tests/unit/{core,settings,storefront,staff}.test.js`, `tests/e2e/{admin-smoke,storefront,staff}.spec.js` | Vitest unit tests (25 cases) & Playwright + axe-core specs (12 cases across desktop + 320px mobile) |
