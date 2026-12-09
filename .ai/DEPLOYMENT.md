# DEPLOYMENT.md — SNEAKIN Production & Staging Deployment Runbook

**Last Updated:** 2026-12-07 (Step 8 — Razorpay, GST & Production Domain Configuration)  
**Production Deployment Status:** Ready for Owner Credentialing & Manual Rollout (not yet deployed to a live production domain).

---

## 1. Frontend Build & Canonical Domain (`VITE_APP_URL`)

The React 19 + Vite 8 storefront, Owner Admin (`/admin/*`), and Staff Portal (`/staff/*`) use `getCanonicalAppUrl()` / `buildAppUrl()` (`src/lib/appUrl.js`) for Supabase Auth redirects (`emailRedirectTo`, `resetPasswordForEmail` `redirectTo`) and checkout metadata instead of relying solely on `window.location.origin`.

### Public Client Environment Variables (Hosting Provider / `.env.local`)
Configure these in your static host (Vercel / Netlify / Cloudflare Pages) and local `.env.local` (never commit `.env.local`!):

| Variable | Visibility | Purpose |
|---|---|---|
| `VITE_SUPABASE_URL` | Public | Your Supabase Project URL (`https://<project-ref>.supabase.co`) |
| `VITE_SUPABASE_PUBLISHABLE_KEY` | Public | Supabase `anon` / publishable key |
| `VITE_APP_URL` | Public | Canonical frontend URL without trailing slash (e.g. `https://sneakin.in`). Empty/placeholder values fall back to `window.location.origin` in dev/tests. |
| `VITE_RAZORPAY_TEST_KEY_ID` | Public | Razorpay Test Mode key (`rzp_test_...`) for staging / test-mode checkout |
| `VITE_RAZORPAY_LIVE_KEY_ID` | Public | Razorpay Live Mode key (`rzp_live_...`) only after KYC/go-live |
| `VITE_LIVE_MANUAL_UPI` | Public | Keep `false` in demo/staging unless manually enabling verified static UPI QR |

> **Security Rule:** NEVER place `RAZORPAY_KEY_SECRET`, `RAZORPAY_WEBHOOK_SECRET`, `SUPABASE_SERVICE_ROLE_KEY`, or `RESEND_API_KEY` in `VITE_*` variables or frontend source code.

---

## 2. Database Migration (`step_8_payments_gst_prod.sql`)

Execute the additive migration **`step_8_payments_gst_prod.sql`** (`4.0.0-step8-payments-gst`) manually inside **Supabase Dashboard -> SQL Editor**.

- **Do NOT re-run `database_setup.sql`** on an existing database.
- `step_8_payments_gst_prod.sql` idempotently adds:
  - Tables: `razorpay_orders`, `payment_attempts`, `webhook_events` (strict RLS: customer read-own, owner read-all, writes strictly `service_role`)
  - Columns on `payment_records`, `refunds`, `reconciliation_records`, `invoices` (`live_invoice_seq`, `uq_invoices_active_order_id`)
  - Settings seeds: `business_profile`, `invoice_config`, `notification_config`
  - RPCs: `backend_issue_order_invoice`, `backend_confirm_razorpay_payment`, `backend_mark_razorpay_payment_failed`, `backend_record_razorpay_refund`, `storefront_get_public_business_info`
  - Payment method support on `storefront_place_order`: `'cod'`, `'razorpay_manual_upi'`, `'razorpay'`, `'razorpay_test'`

Verify after execution:
```sql
SELECT version, applied_at FROM public.schema_versions ORDER BY applied_at DESC LIMIT 5;
```

---

## 3. Supabase Auth Dashboard URLs

In **Supabase Dashboard -> Authentication -> URL Configuration**:

1. **Site URL:** Set to your production `VITE_APP_URL` (e.g. `https://sneakin.in`).
2. **Additional Redirect URLs:** Add every auth landing route for both local testing and production:
   - `https://<your-domain>/auth/reset-password`
   - `https://<your-domain>/account`
   - `https://<your-domain>/admin/login`
   - `https://<your-domain>/staff/login`
   - `https://<your-domain>/staff/reset-password`
   - Keep `http://localhost:5173/*` only during local development/staging.

---

## 4. Supabase Edge Functions (`supabase/functions/`)

Four Deno Edge Functions handle all privileged Razorpay & email operations using server-only secrets (`supabase/functions/_shared/razorpay.ts`):

| Function | JWT Verification | Responsibility |
|---|---|---|
| `create-razorpay-order` | Standard | Validates customer/guest ownership of order, reads authoritative DB `total_paise`, creates Razorpay Order via `POST /v1/orders`, inserts `razorpay_orders` & `payment_attempts` |
| `verify-razorpay-payment` | Standard | Verifies HMAC-SHA256 `razorpay_signature`, fetches `GET /v1/payments/:id`, verifies amount/INR/order match/status, commits inventory & GST invoice via `backend_confirm_razorpay_payment` |
| `razorpay-webhook` | **Disable Gateway JWT** (`--no-verify-jwt`) — verifies `x-razorpay-signature` via Web Crypto HMAC-SHA256 instead! | Idempotently stores events in `webhook_events` (`event_id`), handles `payment.captured`, `order.paid`, `payment.failed`, `refund.processed` |
| `admin-process-razorpay-refund` | Owner `aal2` MFA verified inside handler | Calls Razorpay Refunds API and records refund via `backend_record_razorpay_refund` |

### Required Edge Function Secrets
Set secrets via Supabase CLI (never commit values):
```powershell
supabase secrets set `
  RAZORPAY_KEY_ID="rzp_test_..." `
  RAZORPAY_KEY_SECRET="..." `
  RAZORPAY_WEBHOOK_SECRET="..." `
  APP_URL="https://sneakin.in" `
  ALLOWED_ORIGINS="https://sneakin.in" `
  RESEND_API_KEY="re_..." `
  RESEND_FROM_EMAIL="SNEAKIN Orders <orders@sneakin.in>"
```
*(Both `SENDER_EMAIL` and `RESEND_FROM_EMAIL` are supported by `_shared/razorpay.ts`. Optional during initial staging without email: omit `RESEND_API_KEY` to keep emails queued cleanly in database without failing checkouts.)*

### Deploy Edge Functions
```powershell
supabase functions deploy create-razorpay-order
supabase functions deploy verify-razorpay-payment
supabase functions deploy razorpay-webhook --no-verify-jwt
supabase functions deploy admin-process-razorpay-refund
```

---

## 5. Razorpay Dashboard Webhook & CORS Configuration

1. In **Razorpay Dashboard -> Account & Settings -> Webhooks -> + Add New Webhook**:
   - **Webhook URL:** `https://<project-ref>.supabase.co/functions/v1/razorpay-webhook`
   - **Secret:** Same string configured in `RAZORPAY_WEBHOOK_SECRET`
   - **Active Events:**
     - `payment.captured`
     - `order.paid`
     - `payment.failed`
     - `refund.processed`
2. **CORS Origins:** `_shared/razorpay.ts` dynamically allows `APP_URL`, comma-separated `ALLOWED_ORIGINS`, plus `http://localhost:*` / `http://127.0.0.1:*` for local testing. Remove localhost overrides only if desired in `ALLOWED_ORIGINS` / production policy, keeping `APP_URL` set to your exact HTTPS domain.

---

## 6. Owner Admin Panel Post-Deploy Configuration (`/admin`)

Log into `/admin/login` with MFA (`/admin/mfa`):
1. **Settings (`/admin/settings`):**
   - Configure `gst_config` (Origin State, GST Registered vs. Unregistered, actual 15-char GSTIN if registered, tax-inclusive pricing flag).
   - Uncheck **Academic Demonstration Mode** when moving to live/gateway staging, verify `shipping_config`, and enable **Live Razorpay Gateway Payments**.
   - Fill Section 5 (**Business Profile, GST Invoice & Email Notification Settings**): Legal Name, Address, Support Email/Phone, Production Website URL, Invoice Prefixes (`INV`), and Email Provider (`queued_only` or `resend`).
2. **Pricing (`/admin/pricing`):** Verify effective-dated HSN GST slabs (`0%`, `5%`, `12%`, `18%`, `28%`) and test intra-state (CGST+SGST) vs. inter-state (IGST) output.
3. **Shipping PINs (`/admin/settings` -> Shipping PINs):** Verify default pan-India behavior or block restricted PIN codes / configure per-PIN COD eligibility.

---

## 7. Production Verification Checklist

- [ ] `step_8_payments_gst_prod.sql` executed & recorded in `schema_versions` (`4.0.0-step8-payments-gst`)
- [ ] All 4 Edge Functions deployed cleanly (`razorpay-webhook` with `--no-verify-jwt`)
- [ ] Razorpay Test Mode end-to-end payment completes (`create-razorpay-order` -> `verify-razorpay-payment` -> `orders.payment_status = 'captured'` + GST invoice issued)
- [ ] Webhook signature test event (`payment.captured` / `payment.failed` / `refund.processed`) updates `webhook_events` idempotently
- [ ] Cancelled/dismissed Razorpay checkout modal marks attempt as failed/cancelled cleanly without corrupting stock
- [ ] Customer downloads PDF Tax Invoice / Order Receipt (`/account/orders/:id`) and Admin downloads/refunds via **Payments & Razorpay** (`/admin/orders`)
- [ ] Auth signup/password-reset links redirect to `VITE_APP_URL` (zero `localhost` redirects in production)
