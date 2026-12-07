# PHASE_3_SECURITY_AUDIT.md — Backend Authorization & Security Hardening Audit

**Audit Date:** 2026-12-05 (Asia/Kolkata)  
**Scope:** Existing Phase 1 & Phase 2 schema (`database_setup.sql`, `database_phase2_storefront.sql`, `checkout_settings_fix.sql`, `wholesale_checkout_and_address_fix.sql`) + Phase 3 Staff Panel design.

---

## 1. Critical & High Findings Remediated in `phase_3_staff_panel_upgrade.sql`

### Finding SEC-01 (`CRITICAL`): `FOR ALL` RLS Policies Permitted `DELETE` with Read-Only Permissions
- **Observed Defect (`database_setup.sql` lines 2018, 2124–2253, 2295–2298):**
  - Line 2018 executed `GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO authenticated;`.
  - Over 40 admin policies used `FOR ALL TO authenticated USING (app_has_permission('...:read')) WITH CHECK (app_has_permission('...:write') AND app_is_mfa_verified())`.
  - In PostgreSQL RLS, **`DELETE` checks `USING` (and ignores `WITH CHECK`)**. Therefore, any user holding only a `:read` permission (even at `aal1` without MFA!) satisfied `DELETE` authorization.
- **Remediation in `phase_3_staff_panel_upgrade.sql`:**
  - Drop all vulnerable `*_admin_all` policies (including `seekin_private_docs_admin_all` on `storage.objects`).
  - Create explicit, separated **`FOR SELECT`**, **`FOR INSERT`**, **`FOR UPDATE`**, and **`FOR DELETE`** policies, requiring `write`/`owner` permissions + `app_is_mfa_verified()` for `INSERT`/`UPDATE`/`DELETE`, and denying direct `DELETE` on orders, customers, variants, products, payments, invoices, audit logs, and ledger tables.

### Finding SEC-02 (`CRITICAL`): `profiles_self_update` Allowed Self-Reactivation of Suspended Accounts
- **Observed Defect (`database_setup.sql` lines 2111–2114):**
  - `profiles_self_update` permitted `FOR UPDATE TO authenticated USING (id = auth.uid()) WITH CHECK (id = auth.uid())` while `GRANT UPDATE ON profiles TO authenticated` applied to all columns.
  - A suspended user (`is_active = FALSE`) could theoretically issue a direct PostgREST `PATCH /profiles?id=eq.<uid>` setting `is_active = TRUE`.
- **Remediation:**
  - Attach `BEFORE UPDATE` trigger `trg_protect_profile_privileged_columns` blocking non-owner / non-service updates to `is_active` and `email`.
  - Restrict column-level `UPDATE` on `public.profiles` for `authenticated` to safe UI fields only (`full_name`, `phone`, `avatar_url`, `preferred_theme`, `preferred_locale`) unless executed via owner RPCs.

### Finding SEC-03 (`HIGH`): Financial Privilege Leakage via `orders:write`
- **Observed Defect (`database_setup.sql` lines 1549 & 4777):**
  - `admin_record_refund` and `admin_verify_manual_payment` checked `app_require_admin_perm('orders:write', TRUE)`, which was granted to `staff_orders`. That allowed order-processing staff to verify UPI payments and issue refunds.
- **Remediation:**
  - Introduce `finance:verify_payment` and `finance:refund` (assigned strictly to `owner`).
  - Upgrade `admin_verify_manual_payment` to require `finance:verify_payment` (or `owner`) and `admin_record_refund` to require `finance:refund` (or `owner`).
  - Enforce in `admin_transition_order` / `staff_transition_order` that unpaid orders (`order_status = 'pending_payment'`) **cannot** advance to `'processing'` or `'shipped'` until payment is verified (`captured`/`cod_pending`)!

### Finding SEC-04 (`HIGH`): Supplier Cost & Customer PII Column Exposure via Direct `SELECT`
- **Observed Defect:**
  - RLS governs rows, not columns. Staff with `catalogue:read` or `inventory:read` querying `variants` or `inventory_balances` directly could read `cost_paise` / `avg_cost_paise`; staff querying `customers` without `customers:contact_read` could read full emails/phones.
- **Remediation:**
  - Provide trusted `SECURITY DEFINER` staff query RPCs (`staff_list_products`, `staff_list_inventory`, `staff_list_customers`, `staff_get_order_detail`, `staff_get_dashboard_payload`, `staff_list_shipments`, `staff_list_returns`, `staff_get_reports`) that redact `cost_paise`/`avg_cost_paise` unless `catalogue:cost_read` is held and mask customer email/phone (`ab***@domain.com`, `******4321`) unless `customers:contact_read` is held.
  - Lock down direct `SELECT` on `variant_suppliers`, `manual_payment_submissions`, `payment_records`, `expenses`, `reconciliation_records`, and `private-documents` Storage objects away from ordinary staff roles unless explicitly permitted by owner-only grants.

### Finding SEC-05 (`MEDIUM`): Suspended Session Persistence & `admin_get_my_access()`
- **Observed Defect:** `admin_get_my_access()` fetched `user_roles` without filtering `profiles.is_active` or `staff_profiles.status`.
- **Remediation:** Update `app_has_role()`, `app_has_permission()`, `admin_get_my_access()`, and add `staff_get_my_access()` so suspended/deactivated accounts immediately return `staff_active = FALSE` and zero permissions across both RLS and RPCs even if an Auth JWT hasn't expired yet.

---

## 2. Storage & Audit Controls
- Separate `private-documents` `storage.objects` policies into `SELECT`, `INSERT`, `UPDATE`, `DELETE` (`seekin_private_docs_owner_*` vs customer `payment-proofs/<auth.uid()>/...`), keeping payment proof uploads hidden from staff by default.
- Preserve immutable `audit_logs` (`BEFORE UPDATE OR DELETE` trigger) and write all staff lifecycle, permission override, task, order, shipment, inventory, support ticket, and return inspection mutations from trusted `SECURITY DEFINER` RPCs with `SET search_path = public, auth, extensions`.
