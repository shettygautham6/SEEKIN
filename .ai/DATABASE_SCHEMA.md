# DATABASE_SCHEMA.md — SEEKIN Consolidated PostgreSQL / Supabase Schema

**SNEAKIN scope update:** The application is single-retailer B2C. This file documents the inherited schema, including historical seller and wholesale structures. The submission changes no database schema. The locally disabled wholesale interfaces do not prove server-side enforcement. Preserve historical records and review the direct quote, order and permission contracts before production.

**Schema Version:** `1.0.0-phase1` (executed on dev Supabase); Phase 2 upgrade `2.0.0-phase2` generated in `database_phase2_storefront.sql` (`EXECUTION PENDING`) & synchronized into fresh baseline `database_setup.sql`.  
**Execution Status:** Phase 1 `database_setup.sql` + `demo_seed.sql` executed & verified (`102` demo products, `603` variants, `301` demo orders, `0` negative/mismatch); `database_phase2_storefront.sql` generated, awaiting manual SQL Editor execution (`P2-02` Gate).
**Money Convention:** All monetary values stored as `BIGINT` integer paise (`1 INR = 100 paise`).  
**Timestamps:** `TIMESTAMPTZ` UTC; business/reporting day grouped in `Asia/Kolkata`.

## 1. Entity Relationship Overview (Mermaid)
```mermaid
erDiagram
  auth_users ||--|| profiles : "1:1 id"
  profiles ||--o{ user_roles : "has"
  roles ||--o{ user_roles : "assigned"
  roles ||--o{ role_permissions : "grants"
  permissions ||--o{ role_permissions : "granted"

  brands ||--o{ products : "owns"
  sellers ||--o{ products : "optional seller_listed"
  size_charts ||--o{ products : "uses"
  products ||--o{ product_categories : "tagged"
  categories ||--o{ product_categories : "contains"
  products ||--o{ product_activities : "tagged"
  activities ||--o{ product_activities : "contains"
  products ||--o{ variants : "has"
  variants ||--o{ variant_options : "configured_by"
  option_values ||--o{ variant_options : "value"
  option_types ||--o{ option_values : "defines"
  products ||--o{ product_media : "has"
  variants ||--o{ product_media : "optional"

  suppliers ||--o{ variant_suppliers : "supplies"
  variants ||--o{ variant_suppliers : "sourced_by"
  suppliers ||--o{ purchases : "issues"
  purchases ||--o{ purchase_items : "lines"
  purchases ||--o{ receipts : "receives"

  variants ||--o{ inventory_balances : "stocked_at"
  stock_locations ||--o{ inventory_balances : "holds"
  variants ||--o{ inventory_movements : "ledger"
  variants ||--o{ reservations : "reserves"

  customers ||--o{ addresses : "owns"
  customers ||--o| business_accounts : "optional_b2b"
  customers ||--o{ orders : "places"
  orders ||--|| order_addresses : "snapshots"
  orders ||--o{ fulfilment_groups : "splits"
  orders ||--o{ order_items : "snapshots"
  orders ||--o{ payment_records : "paid_by"
  payment_records ||--o{ refunds : "refunded_by"
  orders ||--o{ shipments : "shipped_by"
  orders ||--o{ returns : "returned_via"
  orders ||--o{ invoices : "billed_by"
  invoices ||--o{ credit_notes : "adjusted_by"
```

## 2. Tables by SQL Section (`database_setup.sql`)
- **Sec 4 (Identity & RBAC):** `profiles`, `roles`, `permissions`, `role_permissions`, `user_roles`
- **Sec 5 (Catalogue & Media):** `brands`, `categories`, `product_types`, `activities`, `size_charts`, `option_types`, `option_values`, `products`, `product_categories`, `product_activities`, `variants`, `variant_options`, `product_media`
- **Sec 6 (Suppliers, Sellers & Purchases):** `suppliers`, `variant_suppliers`, `purchases`, `purchase_items`, `receipts`, `sellers`, `seller_applications`, `listing_approvals`, `seller_disputes`, `commission_entries`
- **Sec 7 (Inventory):** `stock_locations`, `inventory_balances`, `inventory_movements`, `reservations`
- **Sec 8 (Pricing, Tax & Promotions):** `price_tiers`, `tax_classes`, `tax_rates`, `promotions`, `promotion_scopes`, `coupon_redemptions`
- **Sec 9 (Customers & Orders):** `customers`, `addresses`, `business_accounts`, `orders`, `order_addresses`, `fulfilment_groups`, `order_items`, `order_status_history`
- **Sec 10 (Payments, Returns, Invoices & Accounting):** `payment_records`, `refunds`, `shipments`, `tracking_events`, `returns`, `return_items`, `exchanges`, `invoices`, `invoice_items`, `credit_notes`, `expenses`, `reconciliation_records`
- **Sec 11 (Content, Settings, Alerts & Audit):** `reviews`, `banners`, `content_sections`, `serviceable_pincodes`, `settings`, `notifications`, `audit_logs`, `import_jobs`, `schema_versions`

## 3. Role & Permission Matrix
| Role Code | Default Permissions | MFA (`aal2`) Required for Admin Mutations |
|---|---|---|
| `owner` | All permissions (`*`, bypasses role_permissions lookup in helper + explicit grants) | Yes |
| `staff_manager` | `analytics:read`, `catalogue:*`, `inventory:*`, `orders:*`, `pricing:write`, `customers:read`, `sellers:*`, `content:write`, `finance:read` | Yes |
| `staff_inventory` | `catalogue:read`, `catalogue:write`, `inventory:read`, `inventory:write` | Yes |
| `staff_orders` | `orders:read`, `orders:write`, `customers:read`, `finance:read` | Yes |
| `staff_support` | `orders:read`, `customers:read`, `reviews:moderate` | Yes |
| `seller` | Future seller portal scope only (`seller_id = app_current_seller_id()`) | N/A |
| `b2b_buyer` | Future B2B portal scope only | N/A |
| `customer` | Future storefront account scope only (denied all admin tables/RPCs) | N/A |

## 4. State Transitions (Enforced in RPCs & CHECK Constraints)
- **Product `listing_status`:** `draft` -> `submitted` -> `approved`/`rejected` -> `published` -> `archived` (never hard-deleted when referenced).
- **Purchase `status`:** `draft` -> `ordered` -> `partially_received` -> `received` (or `cancelled` before receipt).
- **Order `order_status`:** `pending_payment` -> `confirmed` -> `processing` -> `partially_shipped` / `shipped` -> `delivered` -> `return_requested` -> `returned` (or `cancelled` before dispatch).
- **Payment `status`:** `pending` -> `authorized` -> `captured` / `failed` / `cod_pending` -> `cod_collected` -> `partially_refunded` / `refunded`.
- **Return `status`:** `requested` -> `approved`/`rejected` -> `pickup_scheduled` -> `received` -> `inspected_pass`/`inspected_fail` -> `refunded`/`replaced` -> `closed`.

## 5. Trusted RPC Signatures (`SECURITY DEFINER`, `SET search_path = public, auth`)
- `app_current_user_id() RETURNS UUID`
- `app_has_role(p_role_code TEXT) RETURNS BOOLEAN`
- `app_has_permission(p_perm_code TEXT) RETURNS BOOLEAN`
- `app_is_mfa_verified() RETURNS BOOLEAN` (`auth.jwt()->>'aal' = 'aal2'`)
- `admin_assign_user_role(p_target_user_id UUID, p_role_code TEXT, p_active BOOLEAN, p_reason TEXT) RETURNS UUID`
- `admin_upsert_product_bundle(p_payload JSONB) RETURNS UUID`
- `admin_commit_import_batch(p_filename TEXT, p_rows JSONB) RETURNS UUID`
- `admin_receive_purchase(p_purchase_id UUID, p_location_id UUID, p_items JSONB, p_notes TEXT, p_idempotency_key TEXT) RETURNS UUID`
- `admin_adjust_stock(p_variant_id UUID, p_location_id UUID, p_qty_delta INTEGER, p_reason TEXT, p_idempotency_key TEXT) RETURNS UUID`
- `admin_transfer_stock(p_variant_id UUID, p_from_location_id UUID, p_to_location_id UUID, p_qty INTEGER, p_reason TEXT, p_idempotency_key TEXT) RETURNS UUID`
- `admin_create_demo_order(p_payload JSONB) RETURNS UUID`
- `admin_transition_order(p_order_id UUID, p_new_order_status TEXT, p_note TEXT) RETURNS VOID`
- `admin_record_refund(p_payment_id UUID, p_amount_paise BIGINT, p_reason TEXT, p_idempotency_key TEXT) RETURNS UUID`
- `admin_process_return(p_return_id UUID, p_new_status TEXT, p_restock_location_id UUID, p_decision_reason TEXT) RETURNS VOID`

## 6. Storage Buckets
- `product-media` (Public read; authenticated admin write/delete; MIME `image/jpeg,image/png,image/webp,image/avif,video/mp4`, max 10 MB).
- `private-documents` (Private bucket; signed URLs only; authenticated admin read/write/delete; plus Phase 2 owner-scoped customer `payment-proofs/<auth.uid()>/...` upload/read policies; MIME `application/pdf,image/jpeg,image/png,text/csv`, max 10 MB).

## 7. Phase 2 Storefront & Manual UPI Upgrade (`database_phase2_storefront.sql` -> `2.0.0-phase2`)
- **Additive Tables (`5`):** `carts`, `cart_items`, `wishlists`, `wishlist_items`, `manual_payment_submissions` (total `72` `public` tables, all RLS-enabled).
- **Extended Columns/Constraints:** `orders.guest_access_token_hash` (SHA-256), `orders.reservation_expires_at`; `payment_records.method` adds `'razorpay_manual_upi'`; `payment_records.status` adds `'pending_verification'`, `'rejected'`, `'expired'`.
- **Auth Provisioning Trigger:** `trg_on_auth_user_created` (`handle_new_auth_user`) creates `profiles` + `'customer'` role + `'retail'` `customers` row (never grants admin/staff/seller roles).
- **Storefront & Manual UPI RPCs (`SECURITY DEFINER`, `SET search_path = public, auth[, extensions]`):**
  - Public/Customer: `storefront_get_home_payload()`, `storefront_browse_products(JSONB)`, `storefront_get_product_detail(TEXT)`, `storefront_check_pincode(TEXT)`, `storefront_resolve_variants(UUID[])`, `storefront_get_public_offers()`, `storefront_quote_checkout(JSONB)`, `storefront_place_order(JSONB)`, `storefront_submit_manual_upi_proof(JSONB)`, `storefront_lookup_guest_order(TEXT, TEXT)`, `storefront_cancel_order(UUID, TEXT, TEXT)`, `storefront_request_return(UUID, TEXT, TEXT, JSONB, TEXT)`, `storefront_ensure_customer_profile()`, `storefront_sync_cart(JSONB, TEXT)`, `storefront_sync_wishlist(JSONB, TEXT)`, `storefront_submit_review(UUID, INTEGER, TEXT, TEXT)`, `storefront_release_expired_reservations()`, `app_current_customer_id()`, `app_is_approved_b2b()`.
  - Admin Verification (MFA `aal2` + `orders:write`): `admin_verify_manual_payment(UUID, TEXT, TEXT, TEXT)`.

## 8. Store Settings Validation & Checkout Fix (`checkout_settings_fix.sql` -> `2.1.0-checkout-settings`)
- **Non-Destructive Additive Upgrade:** Preserves all products, orders, customers, inventory, and administrator accounts; ensures `settings` rows (`store_identity`, `gst_config`, `shipping_config`, `return_policy`, `commercial_rules`) exist with complete schema keys (`currency`, `country`, `tax_inclusive`, `shipping_type`, `eta_min_days`, `eta_max_days`, `cod_enabled`, `manual_upi_enabled`, `live_razorpay_enabled`, `demo_mode`, `exchange_supported`) without forcing `is_configured = TRUE`.
- **New / Upgraded RPCs & Functions:**
  - `public.app_validate_store_settings(p_gst JSONB, p_ship JSONB, p_ret JSONB)` — validates INR/India, non-empty `origin_state`, unregistered vs GSTIN-validated registered status, fixed shipping charge >= 0, `0 <= eta_min_days <= eta_max_days <= 60`, non-empty `pickup_address`, >= 1 active payment mode (`live_razorpay_enabled` disabled in demo mode), and return window confirmation.
  - `public.app_inspect_checkout_settings()` — returns structured `{ready, gst_confirmed, shipping_confirmed, return_policy_confirmed, missing_configs, missing_details}`.
  - `public.admin_confirm_store_settings(p_payload JSONB)` — Owner-only (`app_has_role('owner')`) + `settings:write` + MFA `aal2` gated RPC that validates via `app_validate_store_settings`, persists normalized JSON, marks confirmed `is_configured = TRUE`, and logs `store_settings_confirmed` to `audit_logs`.
  - Upgraded `storefront_quote_checkout`, `storefront_place_order`, `storefront_check_pincode`, and `storefront_get_home_payload` to emit granular missing-configuration diagnostics, enforce `is_gst_registered = FALSE` (0% GST, no fake GSTIN) vs `TRUE` (DB `tax_rates`), apply saved shipping fees/free-shipping thresholds/ETA windows, and intersect PIN + store-level payment method toggles.
- **Synchronized Baselines:** Also repaired `$`-quote corruption in `database_setup.sql` Section 17B (`5,417` lines total) and synchronized `database_phase2_storefront.sql`.

## 9. Phase 3 Staff Panel & Security Hardening (`phase_3_staff_panel_upgrade.sql` -> `3.0.0-phase3`, `EXECUTION PENDING`)
- **Additive Tables (`10`):** `staff_profiles`, `staff_invitations`, `staff_permission_overrides`, `staff_location_assignments`, `staff_order_assignments`, `staff_tasks`, `staff_task_history`, `support_tickets`, `support_ticket_messages` (`is_internal_note` separated via RLS), `support_ticket_history`.
- **Extended Columns:** `notifications` (`recipient_user_id`, `is_read`, `read_at`, `action_url`); `shipments` (`dispatched_at`, `delivered_at`, `estimated_delivery_date`, `assigned_to`).
- **Hardening:** Dropped all `*_admin_all` `FOR ALL` policies in favor of separated `SELECT`/`INSERT`/`UPDATE`/`DELETE` policies; added `protect_profile_privileged_columns` trigger + column-level `UPDATE` restriction on `profiles`; segregated `finance:verify_payment` & `finance:refund` strictly to `owner`; added override-aware `app_has_permission()` evaluator (`deny` > `allow` > `role_permissions`).
