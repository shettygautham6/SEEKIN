# PHASE_3_DATABASE_SETUP_GUIDE.md — SEEKIN Phase 3 Database Upgrade Guide

**Migration files:** `phase_3_staff_panel_upgrade.sql` (`3.0.0-phase3`) and `phase_3_access_hardening.sql` (`3.0.1-access-hardening`)  
**Scope:** Non-destructive Phase 3 Staff Panel tables, granular RBAC overrides, support tickets, tasks, financial segregation, and `FOR ALL` RLS hardening.  
**Rule:** Do **NOT** re-run `database_setup.sql` or `demo_seed.sql` on your live Supabase project.

## Step 2. Read-only deployment evidence

### Access hardening only runbook

**Current deployment:** Owner-provided Blocks A and B report PostgreSQL 17.12, schema version `3.0.0-phase3`, the latest wholesale routines, and no access-hardening version. The only pending file is [phase_3_access_hardening.sql](phase_3_access_hardening.sql).

1. Confirm a recoverable database backup or PITR checkpoint and restore access. Save Block A's policy definitions and capture the exact pre-migration ACLs below. Keep backup artifacts private. If staging is available, restore a comparable database there and test the exact file and the role checks before production.
2. After separate owner approval, open a new SQL Editor tab for the intended project. Paste the entire access-hardening file, including its `BEGIN` and `COMMIT`, and run it once. The migration checks the Phase 3 marker, private bucket and exact finance guards first. A statement error aborts the transaction and the version marker will not commit. If the session reports an aborted transaction, issue `ROLLBACK;` there and inspect the error before retrying.
3. Run [Blocks A and B](PHASE_3_READ_ONLY_VERIFICATION.sql) again. Expect the new marker, finance anonymous EXECUTE false and authenticated EXECUTE true, owner plus MFA in both inventory SELECT policies, customer-own or owner plus MFA in proof metadata, customer-folder-only proof Storage SELECT, and owner plus MFA in private-document SELECT. Expect wholesale checks, bucket privacy, permission count and backfill to stay consistent with the baseline. If anonymous EXECUTE remains true, investigate inherited grants before calling the gate complete.
4. Smoke-test owner inventory and proof access with MFA, staff inventory through the existing RPC, and customer own-folder Storage access. Verify finance behavior and location/cost restrictions with designated staging accounts. Previous signed URLs may remain valid until expiration.

**Rollback after commit:** Prefer a separately approved, transactional rollback that restores only the five changed policies and the two RPC ACLs from the pre-change capture. Restore grants based on their actual source, including whether PUBLIC access was implicit. Reconcile the migration marker in the same rollback so it cannot imply the policies are still active. This would reopen the recorded gaps, so verify the rollback outcome and restrict exposure. A full snapshot restore is a fallback and can discard writes made after the checkpoint.

**Read-only ACL capture and follow-up audit**  
The baseline defines privileged operations such as stock adjustment, stock transfer, purchase receiving, role assignment, and order transitions without corresponding explicit PUBLIC revokes in the inspected scripts. Phase 3 also has PUBLIC revokes that do not establish the absence of explicit or inherited `anon` grants. Check the deployed effective privileges without calling any RPCs. Treat additional results as a separate review.

```sql
SELECT p.oid::regprocedure AS rpc, p.prosecdef AS security_definer,
       p.proacl AS stored_acl,
       coalesce(p.proacl, acldefault('f', p.proowner)) AS acl_with_defaults,
       has_function_privilege('anon', p.oid, 'EXECUTE') AS anon_execute,
       has_function_privilege('authenticated', p.oid, 'EXECUTE') AS authenticated_execute
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.prokind = 'f'
  AND (p.proname ~ '^(admin_|staff_)' OR p.proname = 'storefront_create_support_ticket')
ORDER BY p.proname, p.oid;
```

For this migration's two finance RPCs, `anon_execute` must change from true to false. Client-facing privileged RPCs generally should exclude anonymous calls. An ACL finding alone does not show that a routine's internal authorization can be bypassed.

In Supabase SQL Editor for the existing SEEKIN project, open a new query and paste only Block A from [PHASE_3_READ_ONLY_VERIFICATION.sql](PHASE_3_READ_ONLY_VERIFICATION.sql). Run it and save the single JSON result. If all three `phase3_tables` values are true, run Block B in a separate query and save that JSON result too. Share the results without project identifiers, credentials, or any custom policy literals containing personal information. The queries inspect metadata, policy expressions, and aggregate counts. They return no customer rows or address text.

| Result | Expected for the completed gate |
|---|---|
| Versions | `1.0.0-phase1`, `2.0.0-phase2`, `3.0.0-phase3`, and `3.0.1-access-hardening` appear. The settings and wholesale scripts do not insert their own version rows. A missing marker with Phase 3 objects already present indicates possible partial execution and requires inspection. |
| Wholesale | The minimum, final state fallback, order mode, and bulk-cart routine markers are true. The cart quantity constraint allows 500. These are deployment indicators. Check all related RPC bodies if they disagree. |
| Backfills | At least 50 permissions, zero missing eligible staff profiles, and active owner/staff profiles where expected. Review status mismatches and active scoped staff without an active assigned location. |
| Inventory and MFA | RLS is enabled. Direct balance and movement reads require owner and MFA. Staff read through the RPC, which requires `inventory:read` and MFA, filters assigned locations when scoped, and exposes average cost only with `catalogue:cost_read`. Review grants and overrides against intended assignments. |
| Finance | Both exact finance RPCs have their expected guard, allow authenticated execution, and deny anonymous execution. Only the owner has the two protected finance grants. Review the owner-lock and MFA routine markers. |
| Storage and legacy policy checks | `private-documents` is private, `product-media` is public, and Storage object RLS is enabled. Customer proof access stays within the caller's own folder. Owner proof reads require MFA. No overlapping policy grants broader proof access and no legacy `*_admin_all` policy remains. |

These queries establish deployment evidence from definitions, privileges, and data counts. Authenticated behavior tests with dedicated accounts are a later verification step.

### Pre-approval review of candidate migrations

1. **Settings prerequisites, only if missing.** Check the existing Phase 2 marker and checkout settings RPCs first. The settings script writes confirmed demo GST, shipping, and return defaults. If absent or inconsistent, inspect the deployed settings and prepare a targeted upgrade before any application. Applying an older checkout/settings script after wholesale can replace newer checkout RPCs.
2. **Wholesale, only if the deployed definitions are older.** The existing transaction starts with a case-insensitive substring deletion against either address line. It has no synthetic-data identifier, account restriction, or default-address safeguard. It can match a legitimate address. The repository defines order-address snapshots independently. Check deployed inbound foreign keys and delete triggers as well. Zero matches means there are no candidates at verification time. A positive count is evidence of impact, not of synthetic ownership. Keep the cleanup out of a functional wholesale upgrade unless separately approved after reviewing the candidate rows privately. The script also replaces cart and checkout functions and changes the cart quantity constraint; review in staging and avoid overwriting a newer live routine.
3. **Phase 3, only if pending.** The file adds tables, columns, permissions, staff profiles and RPCs, replaces policies and a notifications constraint, and changes existing authorization behavior. Runtime mutations inside RPC bodies are distinct from migration-time writes. The script has no explicit transaction wrapper. Check for partial application after the reported failed run and test the current script atomically on a restored staging database before any owner-run live migration. Check existing notification categories and prefixed staff-code collisions against the deployed data before application.
4. **Access hardening, after a verified Phase 3 installation.** This file applies policy and execute-privilege changes in one explicit transaction, with no business-record deletion. It fails early if the Phase 3 version, private bucket, or exact finance guards are missing. Existing legacy non-owner Admin access paths should be checked in staging alongside the owner workflow and dedicated staff RPC path.

Before any approved change, confirm a recoverable database snapshot with a tested restore path. Retain previous function definitions, policies, and grants so targeted rollback can be prepared without restoring the entire database. Keep any address backup private. A full database restore can discard changes made after the snapshot and should be a separate recovery decision. After each approved script, rerun the relevant read-only checks and stop on any mismatch. After access hardening, rerun both blocks and verify owner, staff, and customer flows with dedicated test accounts.

---

## 1. Pre-Execution Checklist & Backup
1. Open **Supabase Dashboard → Database → Backups** and take/confirm a manual database snapshot (or `pg_dump` backup) before executing the upgrade.
2. Confirm the existing baseline, Phase 2 storefront, and checkout settings upgrade. Check wholesale status with the read-only query below. The wholesale script includes a saved-address cleanup. If the latest wholesale fix is missing, agree with the owner on that cleanup before scheduling the existing script.
3. Verify no customer or owner accounts will be deleted (Phase 3 uses `CREATE TABLE IF NOT EXISTS`, `ADD COLUMN IF NOT EXISTS`, and `ON CONFLICT DO NOTHING` / additive backfills only).

---

## 2. Supabase SQL Editor Execution Order
1. Open **Supabase Dashboard → SQL Editor → New query**.
2. Copy the complete contents of [`phase_3_staff_panel_upgrade.sql`](phase_3_staff_panel_upgrade.sql) and paste into the editor.
3. Click **Run**.
4. Confirm completion with zero errors (the script auto-backfills active `staff_profiles` rows for existing `owner` and `staff_*` accounts). If this exact upgrade has already succeeded, proceed to the follow-up.
5. In a new query, run [`phase_3_access_hardening.sql`](phase_3_access_hardening.sql). It requires the Phase 3 version, a private document bucket, and both exact finance RPC signatures with their Phase 3 permission and MFA guards. The transaction rolls back if a prerequisite fails.

The wholesale fix has no schema version entry. Check the live quote definition for both markers below. A missing RPC raises an error. A false value requires checking which revision is applied. These markers do not establish that saved-address cleanup ran.

```sql
WITH quote AS (
  SELECT pg_get_functiondef('public.storefront_quote_checkout(jsonb)'::regprocedure) AS body
)
SELECT strpos(body, 'minimum total quantity of 20 units') > 0 AS wholesale_minimum,
       strpos(body, 'COALESCE(NULLIF(v_pin.state, ''''), NULLIF(v_state, ''''), v_origin_state)') > 0
         AS final_place_of_supply_fallback
FROM quote;
```

---

## 3. Authentication, Onboarding & TOTP MFA Configuration
1. **Supabase Auth → Sign In / Providers:** Keep Email + Password enabled. Enable **Multi-Factor Authentication (TOTP)** so staff can enroll Authenticator apps (`aal2` required for `/staff/*` and `/admin/*`).
2. **Environment Variables (`.env.local` — NEVER commit or expose `service_role` in client):**
   - `VITE_SUPABASE_URL`
   - `VITE_SUPABASE_PUBLISHABLE_KEY` (or `VITE_SUPABASE_ANON_KEY`)
   - `VITE_APP_NAME`
   - `VITE_DEMO_MODE`
   - `VITE_LIVE_MANUAL_UPI=false`
3. **Onboarding a New Staff Member (Academic Safe Flow — No Email Server Required):**
   - **Step A (Owner in `/admin/staff/create`):** Owner enters staff name, email, role, department, location scope, and clicks **Create Staff Invitation**. The UI displays the generated **Staff Code (`STF-XXXXXX`)** and one-time **Activation Token** (`staff_invitations` stores only its SHA-256 hash).
   - **Step B (Supabase Auth Account Creation):** In **Supabase Dashboard → Authentication → Users → Add user**, create the Auth user with the exact invited email and a temporary password (or deploy an Edge Function using `auth.admin.inviteUserByEmail`).
   - **Step C (Staff Member Activation):** Staff visits `/staff/login`, signs in with their email/password, sets up TOTP MFA at `/staff/mfa` (`aal2`), then opens `/staff/activate` and enters their Staff Code + Activation Token. Access activates only after email match + `aal2` MFA pass.

---

## 4. Post-Migration Verification Queries
Run these read-only queries in **Supabase SQL Editor** and confirm expected outputs:

```sql
-- 1. Confirm 3.0.0-phase3 schema version
SELECT version, applied_at FROM public.schema_versions ORDER BY applied_at DESC LIMIT 5;

-- 2. Confirm granular permissions & backfilled owner/staff profiles
SELECT COUNT(*) AS permissions_count FROM public.permissions;
SELECT COUNT(*) AS staff_profiles_count, COUNT(*) FILTER (WHERE status = 'active') AS active_staff FROM public.staff_profiles;

-- 3. Confirm ALL vulnerable *_admin_all FOR ALL policies were removed (expected: 0 rows)
SELECT policyname, tablename, cmd
FROM pg_policies
WHERE (schemaname = 'public' OR (schemaname = 'storage' AND tablename = 'objects'))
  AND cmd = 'ALL' AND policyname LIKE '%admin_all';

-- 4. Confirm staff_orders does NOT hold finance:verify_payment or finance:refund
SELECT r.code AS role_code, p.code AS perm_code
FROM public.role_permissions rp
JOIN public.roles r ON r.id = rp.role_id
JOIN public.permissions p ON p.id = rp.permission_id
WHERE r.code LIKE 'staff_%' AND p.code LIKE 'finance:%';
```

**Expected Results:**
- Query 1 includes `3.0.0-phase3` and `3.0.1-access-hardening`.
- Query 2 shows `>= 50` permissions and your existing owner/staff profile(s) active.
- Query 3 returns **0 rows**.
- Query 4 does **not** return `finance:verify_payment` or `finance:refund` for any `staff_*` role.

### Access hardening checks

```sql
WITH finance_rpcs(signature, permission) AS (
  VALUES
    ('public.admin_verify_manual_payment(uuid,text,text,text)', 'finance:verify_payment'),
    ('public.admin_record_refund(uuid,bigint,text,text)', 'finance:refund')
)
SELECT signature,
       strpos(pg_get_functiondef(signature::regprocedure),
              format('public.app_require_admin_perm(%L, TRUE)', permission)) > 0 AS guard_present,
       has_function_privilege('authenticated', signature, 'EXECUTE') AS authenticated_execute,
       has_function_privilege('anon', signature, 'EXECUTE') AS anon_execute
FROM finance_rpcs;

SELECT id, public FROM storage.buckets
WHERE id IN ('private-documents', 'product-media') ORDER BY id;

SELECT schemaname, tablename, policyname, cmd, roles, qual, with_check
FROM pg_policies
WHERE (schemaname = 'public'
       AND tablename IN ('inventory_balances', 'inventory_movements', 'manual_payment_submissions'))
   OR (schemaname = 'storage' AND tablename = 'objects')
ORDER BY schemaname, tablename, policyname;
```

- Both finance rows show `guard_present = true`, `authenticated_execute = true`, and `anon_execute = false`. The Phase 3 permission resolver reserves both permission codes for owners before considering staff overrides.
- `private-documents.public = false` and `product-media.public = true`.
- The direct inventory SELECT policies require owner plus MFA. Private proof metadata is visible to its customer or the MFA-verified owner. Private Storage policies permit the customer's own `payment-proofs/<uid>/` folder and MFA-verified owner access. Review the full policy list for any overlapping SELECT or ALL policy that permits wider access.
- In authenticated QA, confirm that the owner can still load the Admin Dashboard and Inventory, that location-scoped staff see their assigned stock and movements through the staff RPC, and that costs follow the permission. Confirm the owner can access proofs after MFA, the customer can upload and read their own proof, and staff and other customers cannot read it. Exercise finance authorization with designated test accounts and records in a test environment.

---

## 5. Rollback Guidance
- Additive Phase 3 tables (`staff_profiles`, `staff_invitations`, `staff_permission_overrides`, `staff_location_assignments`, `staff_order_assignments`, `staff_tasks`, `staff_task_history`, `support_tickets`, `support_ticket_messages`, `support_ticket_history`) do not modify existing order/product/customer data and can remain harmlessly if UI routes are disabled.
- If reverting `3.0.0-phase3` completely: restore the pre-migration database snapshot taken in Step 1. Wait before dropping `staff_profiles` if any staff audit records are referenced.
