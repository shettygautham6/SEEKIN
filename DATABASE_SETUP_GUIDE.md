# DATABASE_SETUP_GUIDE.md — SEEKIN Manual Supabase Setup & Verification (`A3`)

> **Important:** The coding agent has **not** executed any SQL on remote Supabase. Follow this guide step by step in your **development** Supabase project, then share the verification query results before connected Admin CRUD testing begins.

---

## 1. Pre-Setup Checklist (Do First)
1. **Confirm Target Project:** Ensure you are logged into your **SEEKIN development** Supabase project (never a production or shared database with unrelated data).
2. **Backup Existing Data (If Applicable):** If the project already has tables or data, export/backup first. `database_setup.sql` includes a preflight check that **aborts safely** if `public.schema_versions` or `public.profiles` already exists.
3. **Review Demo Data Option:** By default, Section 16B inside `database_setup.sql` sets `v_load_demo_samples := TRUE;` to insert clearly labeled `DEMO` products, variants, opening stock, 1 supplier, 1 customer, and 1 sample order (`SKN-DEMO-2026-0001`). Change it to `FALSE` before pasting if you want taxonomy & RBAC seeds only.

---

## 2. Run `database_setup.sql` (Run Once)
1. Open your Supabase Dashboard → **SQL Editor** → **New Query**.
2. Open `database_setup.sql` from `c:\ecommerce\database_setup.sql`, copy the **entire** file, and paste it into the SQL Editor.
3. Click **Run** once.
4. **If an error occurs:** Capture the exact error message and line number and **stop**—do not blindly re-run a partial script. Report the error so a clean recovery/upgrade step can be prepared.
5. Expected completion: `COMMIT` succeeds with `schema_versions` = `1.0.0-phase1`.

---

## 3. Create Initial Owner User & Assign `owner` Role
Never ship or hardcode owner passwords in SQL or source files. Provision your Owner account manually:

1. In Supabase Dashboard → **Authentication → Users → Add user → Create new user**:
   - Enter your owner email and a strong unique password.
   - Ensure **Auto Confirm User** is checked (or verify email via your confirmation flow).
   - Copy the newly created **User UID** (`<OWNER_AUTH_USER_UUID>`).
2. In **SQL Editor**, run the following **narrowly scoped** SQL (replace `<OWNER_AUTH_USER_UUID>`, `<OWNER_EMAIL>`, and `<OWNER_FULL_NAME>`):

```sql
INSERT INTO public.profiles (id, email, full_name, is_active)
VALUES (
  '<OWNER_AUTH_USER_UUID>'::uuid,
  '<OWNER_EMAIL>',
  '<OWNER_FULL_NAME>',
  TRUE
);

INSERT INTO public.user_roles (user_id, role_id, assigned_by, is_active)
SELECT
  '<OWNER_AUTH_USER_UUID>'::uuid,
  r.id,
  '<OWNER_AUTH_USER_UUID>'::uuid,
  TRUE
FROM public.roles r
WHERE r.code = 'owner';
```

---

## 4. Configure Auth, TOTP MFA & Security Settings (Dashboard)
1. **Enable TOTP MFA:** In Supabase Dashboard → **Authentication → Multi-Factor Authentication (MFA)**, ensure **TOTP (App Authenticator)** is **Enabled**. Privileged admin RPCs and RLS write policies enforce `aal2` (`app_is_mfa_verified()`).
2. **Restrict Public Signups (Recommended for Phase 1 Admin):** In **Authentication → Providers → Email** / **Sign Up settings**, disable open self-signup if only the owner/invited staff should exist during Phase 1, or keep email confirmations enabled.
3. **Auth URLs & Redirects:** In **Authentication → URL Configuration**:
   - **Site URL:** `http://localhost:5173`
   - **Redirect URLs:** Add `http://localhost:5173/**` (and only add approved preview origins later if authorized).
4. **Password Recovery:** Confirm email templates and recovery redirect (`http://localhost:5173/reset-password`) are enabled.

---

## 5. Manual Provisioning of Future Staff Users (Phase 1 Policy)
Because client-side `supabase-js` cannot safely call Supabase Auth Admin APIs (`service_role` must never be exposed in Vite), staff accounts in Phase 1 are provisioned via:
1. Owner creates the staff user in **Supabase Dashboard → Authentication → Users**.
2. Owner inserts their `public.profiles` row (or staff user completes initial profile row) and assigns their staff role (`staff_manager`, `staff_inventory`, `staff_orders`, `staff_support`) inside the Admin Governance UI (`admin_assign_user_role` RPC) or scoped SQL.
3. Optional Edge Function (`supabase/functions/`) for automated staff email invites will only be added/deployed with separate owner approval.

---

## 6. Storage Limits & Bucket Verification
`database_setup.sql` Section 15 creates two buckets:
- `product-media` (**Public read** for published product visuals; authenticated admin-only write/update/delete with MFA; max 10 MB; JPEG/PNG/WebP/AVIF/MP4).
- `private-documents` (**Private**; signed URLs only; authenticated admin read/write; max 10 MB; PDF/JPEG/PNG/CSV).

Confirm both appear under **Storage → Buckets** in your Supabase Dashboard and match your Supabase plan's file size limits.

---

## 7. Local `.env.local` Setup (Zero Secrets in Git)
1. Copy `.env.example` to `.env.local` in `c:\ecommerce\.env.local`.
2. From Supabase Dashboard → **Project Settings → API** (or **Connect**):
   - Set `VITE_SUPABASE_URL` to your Project URL.
   - Set `VITE_SUPABASE_PUBLISHABLE_KEY` (or legacy `VITE_SUPABASE_ANON_KEY`) to your **publishable / anon** key.
3. **NEVER** put `SUPABASE_SERVICE_ROLE_KEY` in `.env.local` or any `VITE_*` variable.

---

## 8. Read-Only Verification Queries (Run & Report Output)
> **Important Note on SQL Editor:** Supabase SQL Editor runs with elevated database privileges that **bypass normal RLS**. Therefore, passing these SQL Editor checks confirms schema/policy creation only—**application-level tests using real `anon` and authenticated `owner` (with MFA) sessions are still required in Tasks `A4`–`A10`**.

Uncomment and run the 10 read-only queries in **Section 18 of `database_setup.sql`** (`18.1` through `18.10`) and paste/confirm the results (schema version, `rowsecurity = true` on all `public` tables, bucket rows, and seed counts) to unlock **`A4`**.

---

## 9. Phase 2 Storefront & Manual UPI Upgrade (`P2-02` — Existing `1.0.0-phase1` Databases Only)
> **Warning:** Do **NOT** re-run `database_setup.sql` on your existing populated database (its preflight safely aborts). Apply **`database_phase2_storefront.sql`** once in Supabase SQL Editor.

1. **Backup First:** Take a manual snapshot/export in Supabase Dashboard before applying schema upgrades.
2. **Execute Upgrade:** In Supabase Dashboard → **SQL Editor → New Query**, paste the entire `c:\ecommerce\database_phase2_storefront.sql` file and click **Run** once (`COMMIT` adds `carts`, `cart_items`, `wishlists`, `wishlist_items`, `manual_payment_submissions`, `orders.guest_access_token_hash`, `orders.reservation_expires_at`, customer Auth provisioning trigger, customer/public RLS, and storefront/manual-UPI RPCs up to `2.0.0-phase2`).
3. **Verify Dashboard Auth & Settings:**
   - **Authentication → Providers → Email:** Ensure Email signup/login and password recovery are enabled (`http://localhost:5173/reset-password` in **Redirect URLs**). Keep unconfigured external providers (Google/SMS OTP) disabled.
   - **Admin Settings Gate:** Confirm `gst_config` and `shipping_config` inside `/admin/settings` before testing live/demo checkout placement (checkout stays safely blocked while `is_configured = FALSE`).
   - **Live Manual UPI Guard:** `QrCode.jpeg` / `https://razorpay.me/@gauthamrshetty` are **not** included in public builds during demo mode; keep `VITE_LIVE_MANUAL_UPI=false` unless separately approved after adding `ref/QrCode.jpeg`.
4. **Run Section 10 Verification Queries** (from `database_phase2_storefront.sql`) and paste the results:
   ```sql
   SELECT * FROM public.schema_versions ORDER BY applied_at;

   SELECT count(*) AS total_tables, count(*) FILTER (WHERE rowsecurity) AS rls_enabled
   FROM pg_tables WHERE schemaname = 'public';

   SELECT routine_name FROM information_schema.routines
   WHERE routine_schema = 'public'
     AND (routine_name LIKE 'storefront_%' OR routine_name = 'admin_verify_manual_payment')
   ORDER BY routine_name;
   ```
