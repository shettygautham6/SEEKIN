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

### Start or resume

- Both Codex and Antigravity open the same `C:\ecommerce` workspace and follow [AGENTS.md](../AGENTS.md). Start with [CURRENT_STATE.md](CURRENT_STATE.md) for the active task, then complete the required reading and consult the relevant entry in [TASKS.md](TASKS.md). Read additional material only when it affects the task.
- For cross-agent work, use `ecc:unified-memory` when available and search `.ecc/memory/project/` by task ID or feature. Read the latest relevant active handoff. Both agents can read the Markdown directly if their ECC CLI is unavailable. Load other ECC skills only when needed for the task.
- Treat vault entries as historical context. Resolve discrepancies using the current source, Git state, test evidence, approved decisions, and owner-provided database verification. Keep unconfirmed results marked pending. A handoff cannot authorize new work.

### Record a milestone or pause

Update the affected records in the same change batch. Give each fact one home and link to it from the resume point.

| Record | What belongs there |
|---|---|
| [TASKS.md](TASKS.md) and [PROGRESS.md](PROGRESS.md) | Task completion and phase milestones, respectively. Link related entries by task ID. |
| [DECISIONS.md](DECISIONS.md) | Approved architectural decisions, rationale, and impact. Append a superseding ADR when a decision changes. |
| [KNOWN_ISSUES.md](KNOWN_ISSUES.md) | Open or resolved issues, blockers, evidence, and outstanding verification. Update existing issue IDs. |
| [TESTING.md](TESTING.md) | Commands actually run, results, and checks still pending. |
| [CURRENT_STATE.md](CURRENT_STATE.md) | A short rolling resume note with date, task ID, current status, evidence links, blocker, and one concrete next action. Update it after each task and before handing off. |

Use an ECC handoff when switching agents or pausing work with context the next agent needs. Search for an existing handoff first. If there is a meaningful change, save a short project-scope note with the task ID, source agent, date, evidence links, blocker, and next action. Link an earlier handoff when correcting it, and flag the earlier record for operator review and supersession. Use the repository records for context that must survive a fresh checkout, since Git ignores the project vault.

Exclude passwords, API keys, tokens, cookies, private keys, `.env` values, sensitive personal data, and raw transcripts from memory and documentation. Review handoff text before saving. This workflow uses local files and the existing ECC CLI. Enabling hooks, external services, or MCP integrations requires separate approval.
