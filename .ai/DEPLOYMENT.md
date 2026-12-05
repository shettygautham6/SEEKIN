# DEPLOYMENT.md — SEEKIN Environments & Manual Supabase Handoff

**Status:** Not deployed. No GitHub remote, Vercel deployment, or remote Supabase execution performed by agent.

## Environment Matrix
| Environment | Purpose | Database | Mode | Verified URL |
|---|---|---|---|---|
| Local Dev | React + Vite JS Storefront + Admin SPA (`vite dev`) | Owner's dev Supabase Project | `DEMO` / Manual setup | Phase 1 `1.0.0-phase1` + `demo_seed.sql` verified; `2.0.0-phase2` SQL execution pending (`P2-02`) |
| Preview / Prod | Future (requires explicit owner approval) | Separate Supabase DB | N/A | Not provisioned |

## Allowed Client Environment Variable Names (`VITE_` only; never store actual values here)
- `VITE_SUPABASE_URL`
- `VITE_SUPABASE_PUBLISHABLE_KEY` (or legacy `VITE_SUPABASE_ANON_KEY`)
- `VITE_APP_NAME` (optional, default `SEEKIN Admin`)
- `VITE_DEMO_MODE` (`true`)

## Forbidden in Client (`VITE_*`)
- `SUPABASE_SERVICE_ROLE_KEY` (never expose in client bundle, `.env.local` for Vite, or logs)
- Any payment/courier/AI API secrets

## Manual Supabase Setup Procedure
See `DATABASE_SETUP_GUIDE.md` in repository root for step-by-step SQL Editor execution, verification queries, initial Owner Auth user creation, scoped `owner` role assignment SQL, TOTP MFA enrollment, Auth redirect URLs, and Storage configuration.
