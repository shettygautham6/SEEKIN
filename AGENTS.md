# AGENTS.md — SNEAKIN Workspace Entry Point

**Project:** SNEAKIN — Best or Nothing (`c:\ecommerce`)

**Scope:** Single-retailer, multi-brand B2C sneaker e-commerce (Customer Storefront, Owner Admin Panel, Staff Operations Panel on Supabase PostgreSQL). Earlier hybrid designs and SQL are historical. Preserve their records and migrations. Current work excludes wholesale and marketplace workflows.

## Mandatory Start-of-Session Reading Order (Codex & All AI Coding Agents)
Before inspecting code, modifying files, or planning changes, explicitly read these files in full:

1. [`.ai/HANDOFF.md`](.ai/HANDOFF.md) — Complete agent-independent technical handoff, architecture, verified vs. pending features, SQL state, and prioritized next tasks.
2. [`.ai/CURRENT_STATE.md`](.ai/CURRENT_STATE.md) — Live session handoff, current phase, active blockers, and latest verification outputs.
3. [`.ai/PROGRESS.md`](.ai/PROGRESS.md) — Phase 1, Phase 2, and Phase 3 milestone status and database execution tracking.
4. [`.ai/DECISIONS.md`](.ai/DECISIONS.md) — Append-only architectural decisions (`ADR-001`–`ADR-010`).
5. [`.ai/KNOWN_ISSUES.md`](.ai/KNOWN_ISSUES.md) — Known bugs, resolved defects, SQL errors/fixes, and open verification gaps.
6. [`.ai/DEVELOPMENT_RULES.md`](.ai/DEVELOPMENT_RULES.md) — Workflow, coding, security, design, and testing rules.
7. [`.ai/PROJECT_CONTEXT.md`](.ai/PROJECT_CONTEXT.md) & [`.ai/DATABASE_SCHEMA.md`](.ai/DATABASE_SCHEMA.md) — Confirmed business scope and Supabase schema/RPC architecture.

## Shared Project Memory (Codex and Antigravity)

- Use [`.ai/CURRENT_STATE.md`](.ai/CURRENT_STATE.md) as the primary resume point. Read it first for the active task, blocker, and next action, then complete the mandatory reading above in its listed order before starting work.
- Follow the [session and memory rules](.ai/DEVELOPMENT_RULES.md#3-session--memory-maintenance). Use the existing `.ai/` documents for project decisions and status, and consult the local ECC project vault for relevant cross-agent handoffs. Load only the ECC skills needed for the active task.

## Mandatory Operating Rules
- **Verify Before Claiming:** Never rely on stale summaries; verify file paths, SQL column names, and command outputs directly. Clearly separate **verified** items from **pending/untested** items.
- **`ref/` Is Strictly Read-Only:** Never modify or overwrite `ref/DESIGN.md`, `ref/PROJECT_OVERVIEW.md`, or `ref/Dynamic Sneaker Logo Banner.png`.
- **Technology Stack Lock:** React `19` + Vite `8` + JavaScript (`.js`/`.jsx` only, no TypeScript) + Tailwind CSS `4` + Supabase (`@supabase/supabase-js`). Use `pnpm` only (never `npm`).
- **Database Safety:** Never execute remote SQL directly, never reset the database, never rerun fresh-install `database_setup.sql` on an existing DB, and never expose `SUPABASE_SERVICE_ROLE_KEY` in client code. Generate additive migrations for manual execution in Supabase SQL Editor.
- **No Fabricated Evidence or Secrets:** Never commit passwords, tokens, keys, `.env.local`, or real PII, and never report unexecuted tests as passing.
