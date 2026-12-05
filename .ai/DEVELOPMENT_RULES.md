# DEVELOPMENT_RULES.md — SEEKIN Phase 1 Engineering & Agent Workflow

## 1. Phase Gate & Scope Discipline
- Work strictly inside the authorized **Phase 1 (`/admin/*`) + Phase 2 (Customer Storefront & §6A Manual Razorpay UPI in demo-safe mode)** scope (`ADR-005`, `ADR-008`). Do not build separate staff/seller portals, live Razorpay APIs/webhooks/auto-settlement, live couriers, or AI shopping features unless separately authorized.
- Keep `ref/QrCode.jpeg` and `razorpay.me` links strictly excluded from `public/` and `dist/` while in demo mode; live manual UPI requires a separate explicit owner approval gate.
- Maintain **one active task** (`IN_PROGRESS`) in `TASKS.md` unless parallel work is explicitly approved.
- Keep `ref/` strictly read-only. Never modify or delete reference files.
- **Manual Supabase Handoff Rule:** Never execute SQL on remote Supabase, never push migrations remotely, and never claim a remote database upgrade is verified until the owner runs the SQL script and returns verification output.
- Never fabricate test passes, commits, deployments, GST registrations, profit without cost data, or traffic/cart metrics ("Not collected" when uninstrumented).

## 2. Stack & Code Standards (`ADR-005`)
- **Mandatory Stack:** React + Vite + **JavaScript (`.js` / `.jsx` only — NO TypeScript `.ts` / `.tsx`)**, HTML/CSS, Tailwind CSS, and `@supabase/supabase-js`.
- **Single Authoritative DB:** Supabase PostgreSQL/Auth/Storage configured via root `database_setup.sql` only (no disconnected SQL files, no PGlite, no second ORM/DB).
- **Security & Secrets:**
  - Never expose `SUPABASE_SERVICE_ROLE_KEY` in `VITE_*` variables, browser bundles, logs, or `.ai/`.
  - Client receives only `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY`.
  - Enforce authorization in PostgreSQL RLS & `SECURITY DEFINER` RPCs (fixed `search_path`, `auth.uid()`, permission + MFA `aal2` checks), not React route guards alone.
  - Neutralize spreadsheet formula injection (`=`, `+`, `-`, `@`, `\t`, `\r`) in CSV/Excel exports.
- **Financial & Stock Integrity:** Integer paise (`BIGINT`), immutable order/invoice snapshots, deterministic rounding, row-locked atomic inventory RPCs, append-only `inventory_movements` and `audit_logs`.
- **Admin Design Contract:** Kinetic Minimalism tokens (`#FFFFFF`, `#F7F7F9`, `#161616`, `#F04485`, `#B51E58`, `#2459C4`, `#176B43`, `#B42318`, `#805400`), Inter + Barlow Condensed, 4 px scale, ≥44 px touch targets, semantic dark mode, WCAG 2.2 AA, subtle 150–250 ms motion with `prefers-reduced-motion` support.

## 3. Session & Memory Maintenance
- Read `CURRENT_STATE.md`, `TASKS.md`, `PROJECT_CONTEXT.md`, and `DEVELOPMENT_RULES.md` at session start; reconcile docs with actual files before editing.
- Update affected `.ai/` docs in the same change batch as code/SQL changes; update `CURRENT_STATE.md` after every task and before stopping.
