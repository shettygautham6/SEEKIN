# FILE_MAP.md — SEEKIN Phase 1 & Phase 2 Workspace File Map

| Path | Responsibility |
|---|---|
| `ref/*` | Read-only baseline specs (`DESIGN.md`, `PROJECT_OVERVIEW.md`) & logo concept banner |
| `AGENTS.md`, `.ai/*`, `README.md`, `PHASE_2_COMPLETION_REPORT.md` | Agent governance, ADRs, ERD/RBAC/RPC specs, live handoff, test logs & Phase 2 completion report |
| `database_setup.sql`, `database_phase2_storefront.sql`, `DATABASE_SETUP_GUIDE.md` | Fresh-install Supabase baseline (`2.0.0-phase2`), standalone Phase 2 storefront & manual UPI upgrade SQL, and manual SQL setup/verification guide |
| `demo_seed.sql` | Standalone idempotent academic demo seed (100 products, 600 variants, 150 customers, 300 orders, 50 POs, 200+ invoices, 200 reviews, 10 sellers, 40 expenses, 8 banners, 30 alerts) |
| `public/demo-assets/*.svg` | 33 local Kinetic Minimalism SVG assets (25 upgraded studio product SVGs + 8 XML-escaped banners) |
| `package.json`, `pnpm-lock.yaml`, `vite.config.js`, `vitest.config.js`, `eslint.config.js`, `playwright.config.js`, `index.html`, `.env.example`, `.gitignore`, `.github/workflows/ci.yml` | React + Vite + JS/JSX build, font fallbacks (Barlow Condensed, Inter, Devanagari, Kannada), lint, test, and CI configuration |
| `src/styles/tokens.css`, `src/styles/globals.css` | Kinetic Minimalism light/dark CSS tokens, typography, and reduced-motion rules |
| `src/lib/{supabase,money,tax,csv,validators,theme,cn,i18n,storefrontHelpers}.js` | Supabase client, integer-paise INR math, GST math, formula-safe CSV, Zod schemas, theme, EN/HI/KN localization, cart/variant/status helpers |
| `src/services/{adminApi,storefrontApi}.js` | Admin & Storefront Supabase RPC/query/Storage wrappers |
| `src/components/ui/{SeekinLogo,Primitives}.jsx` | Original SEEKIN SVG brand mark & accessible UI primitives |
| `src/components/storefront/{ProductCard,CartDrawer}.jsx` | Kinetic Minimalism 4:5 catalog card & accessible slide-over shopping bag drawer |
| `src/app/{AuthContext,CustomerContext,ProtectedRoute,CustomerRoute,AdminLayout,StorefrontLayout,App}.jsx` | Dual Storefront (`/`) + Admin (`/admin/*`) routing, MFA guards, guest/DB cart & wishlist merge |
| `src/features/storefront/**/*` | Homepage, Multi-Facet Catalogue/Search, PDP (3/6/3 + PIN checker + reviews), Cart/Wishlist, Customer Auth/Account/Addresses, Checkout, Manual UPI Proof Panel, Guest Lookup, Customer Orders/DEMO Invoices/Returns, Offers/Help/Policies |
| `src/features/admin/**/*` | Modules A–H relocated under `/admin/*`, plus Manual UPI Verification Queue, Reconciliation UI & paid-revenue isolation (`DashboardPage`, `OrdersPage`) |
| `tests/unit/{core,storefront}.test.js`, `tests/e2e/{admin-smoke,storefront}.spec.js` | Vitest unit tests (12 cases) & Playwright + axe specs |
