-- ============================================================================
-- SEEKIN — Phase 2 Storefront & Manual Razorpay Payment Upgrade SQL
-- File: database_phase2_storefront.sql (Run ONCE on existing 1.0.0-phase1 DB)
-- Schema Version Target: 2.0.0-phase2
-- Target: Supabase Managed PostgreSQL (PG 15/16/17) with Auth & Storage
--
-- EXECUTION POLICY:
-- 1. Backup your Supabase database before applying any upgrade.
-- 2. Preflight verifies 1.0.0-phase1 exists (does NOT reset or drop Phase 1 data).
-- 3. Does NOT embed merchant QR assets, razorpay.me links, real GSTINs, or secrets.
-- 4. Execute manually in Supabase SQL Editor, then run Section 10 verification queries.
-- ============================================================================

-- ============================================================================
-- SECTION 1: PREFLIGHT & TRANSACTION BOUNDARY
-- ============================================================================
DO $$
BEGIN
  IF to_regclass('public.schema_versions') IS NULL
     OR NOT EXISTS (SELECT 1 FROM public.schema_versions WHERE version = '1.0.0-phase1') THEN
    RAISE EXCEPTION
      'SEEKIN Phase 2 preflight failed: 1.0.0-phase1 baseline not found in public.schema_versions. Run database_setup.sql first.';
  END IF;
END
$$;

BEGIN;

-- ============================================================================
-- SECTION 2: ADDITIVE SCHEMA EXTENSIONS (PRESERVES ALL EXISTING PHASE 1 DATA)
-- ============================================================================
ALTER TABLE public.orders
  ADD COLUMN IF NOT EXISTS guest_access_token_hash TEXT,
  ADD COLUMN IF NOT EXISTS reservation_expires_at TIMESTAMPTZ;

CREATE INDEX IF NOT EXISTS idx_orders_guest_lookup
  ON public.orders (order_number, guest_access_token_hash)
  WHERE guest_access_token_hash IS NOT NULL;

ALTER TABLE public.payment_records
  DROP CONSTRAINT IF EXISTS payment_records_method_check;
ALTER TABLE public.payment_records
  ADD CONSTRAINT payment_records_method_check
  CHECK (method IN ('demo_manual', 'cod', 'bank_transfer', 'upi_demo', 'card_demo', 'razorpay_manual_upi'));

ALTER TABLE public.payment_records
  DROP CONSTRAINT IF EXISTS payment_records_status_check;
ALTER TABLE public.payment_records
  ADD CONSTRAINT payment_records_status_check
  CHECK (status IN ('pending', 'pending_verification', 'authorized', 'captured', 'cod_pending', 'cod_collected', 'rejected', 'expired', 'failed', 'refunded'));

-- Persistent Customer Carts & Wishlists
CREATE TABLE IF NOT EXISTS public.carts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  customer_id UUID NOT NULL UNIQUE REFERENCES public.customers(id) ON DELETE CASCADE,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.cart_items (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  cart_id UUID NOT NULL REFERENCES public.carts(id) ON DELETE CASCADE,
  variant_id UUID NOT NULL REFERENCES public.variants(id) ON DELETE CASCADE,
  qty INTEGER NOT NULL CHECK (qty > 0 AND qty <= 500),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (cart_id, variant_id)
);

CREATE TABLE IF NOT EXISTS public.wishlists (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  customer_id UUID NOT NULL UNIQUE REFERENCES public.customers(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.wishlist_items (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  wishlist_id UUID NOT NULL REFERENCES public.wishlists(id) ON DELETE CASCADE,
  product_id UUID NOT NULL REFERENCES public.products(id) ON DELETE CASCADE,
  variant_id UUID REFERENCES public.variants(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (wishlist_id, product_id)
);

-- Manual Razorpay / UPI Payment Verification Submissions (§6A)
CREATE TABLE IF NOT EXISTS public.manual_payment_submissions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id UUID NOT NULL REFERENCES public.orders(id) ON DELETE CASCADE,
  payment_record_id UUID NOT NULL REFERENCES public.payment_records(id) ON DELETE CASCADE,
  customer_id UUID REFERENCES public.customers(id) ON DELETE SET NULL,
  attempt_number INTEGER NOT NULL DEFAULT 1 CHECK (attempt_number > 0),
  mode TEXT NOT NULL DEFAULT 'demo_simulated' CHECK (mode IN ('demo_simulated', 'manual_upi_live')),
  expected_amount_paise BIGINT NOT NULL CHECK (expected_amount_paise > 0),
  currency TEXT NOT NULL DEFAULT 'INR' CHECK (currency = 'INR'),
  submitted_utr TEXT NOT NULL,
  normalized_utr TEXT NOT NULL,
  provider_tx_id TEXT,
  evidence_storage_path TEXT,
  status TEXT NOT NULL DEFAULT 'pending_verification' CHECK (status IN ('pending_verification', 'verified', 'rejected', 'expired')),
  is_demo BOOLEAN NOT NULL DEFAULT TRUE,
  expires_at TIMESTAMPTZ,
  submitted_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  reviewed_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  reviewed_at TIMESTAMPTZ,
  review_reason TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_manual_pay_order ON public.manual_payment_submissions (order_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_manual_pay_status ON public.manual_payment_submissions (status, submitted_at DESC);

-- Prevent replay of verified Razorpay provider transaction IDs and active/pending UTR claims
CREATE UNIQUE INDEX IF NOT EXISTS idx_manual_pay_unique_verified_tx
  ON public.manual_payment_submissions (provider_tx_id)
  WHERE status = 'verified' AND provider_tx_id IS NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS idx_manual_pay_unique_active_utr
  ON public.manual_payment_submissions (normalized_utr)
  WHERE status IN ('pending_verification', 'verified');

DROP TRIGGER IF EXISTS trg_carts_updated ON public.carts;
CREATE TRIGGER trg_carts_updated BEFORE UPDATE ON public.carts FOR EACH ROW EXECUTE FUNCTION public.touch_updated_at();

DROP TRIGGER IF EXISTS trg_cart_items_updated ON public.cart_items;
CREATE TRIGGER trg_cart_items_updated BEFORE UPDATE ON public.cart_items FOR EACH ROW EXECUTE FUNCTION public.touch_updated_at();

-- Prevent duplicate review spam per signed-in customer per product
CREATE UNIQUE INDEX IF NOT EXISTS idx_reviews_unique_customer_product
  ON public.reviews (product_id, customer_id)
  WHERE customer_id IS NOT NULL AND is_demo_review = FALSE;

-- ============================================================================
-- SECTION 3: CUSTOMER AUTH PROVISIONING & OWNERSHIP HELPERS
-- ============================================================================
CREATE OR REPLACE FUNCTION public.app_current_customer_id()
RETURNS UUID
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
  SELECT c.id
  FROM public.customers c
  JOIN public.profiles p ON p.id = c.profile_id
  WHERE c.profile_id = auth.uid()
    AND c.status = 'active'
    AND p.is_active = TRUE
  LIMIT 1;
$$;

CREATE OR REPLACE FUNCTION public.app_is_approved_b2b()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.customers c
    JOIN public.profiles p ON p.id = c.profile_id
    JOIN public.business_accounts ba ON ba.customer_id = c.id
    WHERE c.profile_id = auth.uid()
      AND c.status = 'active'
      AND p.is_active = TRUE
      AND ba.verification_status = 'approved'
  );
$$;

-- Safe idempotent provisioning for newly registered Supabase Auth users (ONLY 'customer' role)
CREATE OR REPLACE FUNCTION public.handle_new_auth_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_customer_role_id UUID;
  v_full_name TEXT := COALESCE(NULLIF(trim(NEW.raw_user_meta_data ->> 'full_name'), ''), split_part(COALESCE(NEW.email, 'user'), '@', 1));
BEGIN
  INSERT INTO public.profiles (id, email, full_name, phone, is_active)
  VALUES (NEW.id, COALESCE(NEW.email, ''), v_full_name, NULLIF(trim(NEW.raw_user_meta_data ->> 'phone'), ''), TRUE)
  ON CONFLICT (id) DO NOTHING;

  SELECT id INTO v_customer_role_id FROM public.roles WHERE code = 'customer' LIMIT 1;
  IF v_customer_role_id IS NOT NULL THEN
    INSERT INTO public.user_roles (user_id, role_id, assigned_by, is_active)
    VALUES (NEW.id, v_customer_role_id, NEW.id, TRUE)
    ON CONFLICT (user_id, role_id) DO NOTHING;
  END IF;

  IF COALESCE(NEW.email, '') <> '' THEN
    UPDATE public.customers
    SET profile_id = NEW.id,
        customer_type = CASE WHEN customer_type = 'guest' THEN 'retail' ELSE customer_type END,
        updated_at = NOW()
    WHERE LOWER(email) = LOWER(NEW.email)
      AND profile_id IS NULL;

    IF NOT FOUND THEN
      INSERT INTO public.customers (profile_id, email, full_name, phone, customer_type, marketing_consent, status)
      VALUES (
        NEW.id,
        LOWER(NEW.email),
        v_full_name,
        NULLIF(trim(NEW.raw_user_meta_data ->> 'phone'), ''),
        'retail',
        COALESCE((NEW.raw_user_meta_data ->> 'marketing_consent')::boolean, FALSE),
        'active'
      )
      ON CONFLICT (email) DO NOTHING;
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_on_auth_user_created ON auth.users;
CREATE TRIGGER trg_on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_auth_user();

CREATE OR REPLACE FUNCTION public.storefront_ensure_customer_profile()
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_email TEXT;
  v_name TEXT;
  v_cid UUID;
  v_customer_role_id UUID;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  SELECT email, COALESCE(NULLIF(trim(raw_user_meta_data ->> 'full_name'), ''), split_part(COALESCE(email, 'customer'), '@', 1))
  INTO v_email, v_name
  FROM auth.users WHERE id = v_uid;

  INSERT INTO public.profiles (id, email, full_name, is_active)
  VALUES (v_uid, COALESCE(v_email, ''), v_name, TRUE)
  ON CONFLICT (id) DO NOTHING;

  IF NOT EXISTS (SELECT 1 FROM public.user_roles WHERE user_id = v_uid AND is_active = TRUE) THEN
    SELECT id INTO v_customer_role_id FROM public.roles WHERE code = 'customer' LIMIT 1;
    IF v_customer_role_id IS NOT NULL THEN
      INSERT INTO public.user_roles (user_id, role_id, assigned_by, is_active)
      VALUES (v_uid, v_customer_role_id, v_uid, TRUE)
      ON CONFLICT (user_id, role_id) DO NOTHING;
    END IF;
  END IF;

  SELECT id INTO v_cid FROM public.customers WHERE profile_id = v_uid LIMIT 1;
  IF v_cid IS NOT NULL THEN
    RETURN v_cid;
  END IF;

  UPDATE public.customers
  SET profile_id = v_uid,
      customer_type = CASE WHEN customer_type = 'guest' THEN 'retail' ELSE customer_type END,
      updated_at = NOW()
  WHERE LOWER(email) = LOWER(v_email) AND profile_id IS NULL
  RETURNING id INTO v_cid;

  IF v_cid IS NULL THEN
    INSERT INTO public.customers (profile_id, email, full_name, customer_type, status)
    VALUES (v_uid, LOWER(v_email), v_name, 'retail', 'active')
    ON CONFLICT (email) DO UPDATE SET profile_id = COALESCE(public.customers.profile_id, EXCLUDED.profile_id)
    RETURNING id INTO v_cid;
  END IF;

  RETURN v_cid;
END;
$$;

-- ============================================================================
-- SECTION 4: SAFE RESERVATION EXPIRY & B2B / TAX HELPERS
-- ============================================================================
CREATE OR REPLACE FUNCTION public.storefront_release_expired_reservations()
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_res RECORD;
  v_count INTEGER := 0;
  v_exp_oid UUID;
BEGIN
  FOR v_res IN
    SELECT r.id, r.variant_id, r.location_id, r.qty, r.reference_key
    FROM public.reservations r
    WHERE r.status = 'active' AND r.expires_at <= NOW()
    ORDER BY r.variant_id, r.location_id
    FOR UPDATE SKIP LOCKED
  LOOP
    UPDATE public.inventory_balances
    SET reserved_qty = GREATEST(0, reserved_qty - v_res.qty),
        updated_at = NOW()
    WHERE variant_id = v_res.variant_id AND location_id = v_res.location_id;

    UPDATE public.reservations
    SET status = 'expired', updated_at = NOW()
    WHERE id = v_res.id;

    UPDATE public.manual_payment_submissions
    SET status = 'expired',
        review_reason = COALESCE(review_reason, 'Reservation window expired')
    WHERE order_id::text = v_res.reference_key
      AND status = 'pending_verification';

    UPDATE public.payment_records
    SET status = 'expired'
    WHERE order_id::text = v_res.reference_key
      AND status IN ('pending', 'pending_verification');

    UPDATE public.orders
    SET order_status = 'cancelled',
        payment_status = CASE WHEN payment_status = 'pending' THEN 'failed' ELSE payment_status END,
        updated_at = NOW()
    WHERE id::text = v_res.reference_key
      AND order_status = 'pending_payment'
    RETURNING id INTO v_exp_oid;

    IF v_exp_oid IS NOT NULL THEN
      INSERT INTO public.order_status_history (order_id, from_status, to_status, note)
      VALUES (v_exp_oid, 'pending_payment', 'cancelled', 'Manual payment reservation window expired');
    END IF;

    v_count := v_count + 1;
  END LOOP;

  RETURN v_count;
END;
$$;

-- ============================================================================
-- SECTION 4B: STORE SETTINGS VALIDATION & OWNER CONFIRMATION RPCs
-- ============================================================================
CREATE OR REPLACE FUNCTION public.app_validate_store_settings(
  p_gst JSONB,
  p_ship JSONB,
  p_ret JSONB DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_errors TEXT[] := ARRAY[]::TEXT[];
  v_is_gst_registered BOOLEAN := COALESCE((p_gst ->> 'is_gst_registered')::boolean, FALSE);
  v_gstin TEXT := NULLIF(UPPER(trim(COALESCE(p_gst ->> 'gstin', ''))), '');
  v_origin_state TEXT := NULLIF(trim(COALESCE(p_gst ->> 'origin_state', '')), '');
  v_currency TEXT := UPPER(COALESCE(NULLIF(trim(COALESCE(p_gst ->> 'currency', p_ship ->> 'currency', '')), ''), 'INR'));
  v_country TEXT := COALESCE(NULLIF(trim(COALESCE(p_gst ->> 'country', p_ship ->> 'country', '')), ''), 'India');
  v_ship_type TEXT := COALESCE(NULLIF(trim(COALESCE(p_ship ->> 'shipping_type', '')), ''), 'fixed');
  v_fixed_fee BIGINT;
  v_free_thresh BIGINT;
  v_eta_min INTEGER;
  v_eta_max INTEGER;
  v_pickup TEXT := NULLIF(trim(COALESCE(p_ship ->> 'pickup_address', '')), '');
  v_cod_enabled BOOLEAN := COALESCE((p_ship ->> 'cod_enabled')::boolean, TRUE);
  v_upi_enabled BOOLEAN := COALESCE((p_ship ->> 'manual_upi_enabled')::boolean, TRUE);
  v_live_rp BOOLEAN := COALESCE((p_ship ->> 'live_razorpay_enabled')::boolean, FALSE);
  v_demo_mode BOOLEAN := COALESCE((p_gst ->> 'demo_mode')::boolean, COALESCE((p_ship ->> 'demo_mode')::boolean, TRUE));
  v_ret_days INTEGER;
BEGIN
  IF p_gst IS NULL THEN
    v_errors := array_append(v_errors, 'GST configuration payload (gst_config) is missing.');
  ELSE
    IF v_currency <> 'INR' THEN
      v_errors := array_append(v_errors, 'Store currency must be INR.');
    END IF;
    IF LOWER(v_country) <> 'india' THEN
      v_errors := array_append(v_errors, 'Store country must be India.');
    END IF;
    IF v_origin_state IS NULL OR length(v_origin_state) < 2 THEN
      v_errors := array_append(v_errors, 'Origin state (origin_state) is missing in gst_config.');
    END IF;
    IF v_is_gst_registered THEN
      IF v_gstin IS NULL OR v_gstin !~ '^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z]{1}[1-9A-Z]{1}Z[0-9A-Z]{1}$' THEN
        v_errors := array_append(v_errors, 'GST-registered store requires a valid 15-character Indian GSTIN.');
      END IF;
    ELSIF v_gstin IS NOT NULL THEN
      v_errors := array_append(v_errors, 'Clear GSTIN when operating as an unregistered business (never fabricate a GSTIN).');
    END IF;
  END IF;

  IF p_ship IS NULL THEN
    v_errors := array_append(v_errors, 'Shipping configuration payload (shipping_config) is missing.');
  ELSE
    IF v_ship_type <> 'fixed' THEN
      v_errors := array_append(v_errors, 'Shipping type must be fixed.');
    END IF;

    IF NULLIF(trim(COALESCE(p_ship ->> 'fixed_fee_paise', '')), '') IS NULL THEN
      v_errors := array_append(v_errors, 'Fixed shipping charge (fixed_fee_paise) is missing in shipping_config.');
    ELSE
      v_fixed_fee := (p_ship ->> 'fixed_fee_paise')::bigint;
      IF v_fixed_fee < 0 THEN
        v_errors := array_append(v_errors, 'Fixed shipping charge must be 0 or greater.');
      END IF;
    END IF;

    IF NULLIF(trim(COALESCE(p_ship ->> 'free_threshold_paise', '')), '') IS NOT NULL THEN
      v_free_thresh := (p_ship ->> 'free_threshold_paise')::bigint;
      IF v_free_thresh < 0 THEN
        v_errors := array_append(v_errors, 'Free shipping threshold cannot be negative.');
      END IF;
    END IF;

    IF NULLIF(trim(COALESCE(p_ship ->> 'eta_min_days', '')), '') IS NULL
       OR NULLIF(trim(COALESCE(p_ship ->> 'eta_max_days', '')), '') IS NULL THEN
      v_errors := array_append(v_errors, 'Estimated delivery window (eta_min_days / eta_max_days) is missing in shipping_config.');
    ELSE
      v_eta_min := (p_ship ->> 'eta_min_days')::integer;
      v_eta_max := (p_ship ->> 'eta_max_days')::integer;
      IF v_eta_min < 0 OR v_eta_max < v_eta_min OR v_eta_max > 60 THEN
        v_errors := array_append(v_errors, 'Estimated delivery window must satisfy 0 <= eta_min_days <= eta_max_days <= 60.');
      END IF;
    END IF;

    IF v_pickup IS NULL OR length(v_pickup) < 5 THEN
      v_errors := array_append(v_errors, 'Warehouse pickup address (pickup_address) is missing in shipping_config.');
    END IF;

    IF NOT v_cod_enabled AND NOT v_upi_enabled AND NOT v_live_rp THEN
      v_errors := array_append(v_errors, 'At least one checkout payment method (Demo COD or Manual UPI) must be enabled.');
    END IF;

    IF v_demo_mode AND v_live_rp THEN
      v_errors := array_append(v_errors, 'Live Razorpay payments must remain disabled in Academic Demonstration Mode.');
    END IF;
  END IF;

  IF p_ret IS NOT NULL THEN
    v_ret_days := COALESCE(NULLIF(trim(COALESCE(p_ret ->> 'window_days', '')), '')::integer, 0);
    IF v_ret_days < 1 OR v_ret_days > 60 THEN
      v_errors := array_append(v_errors, 'Return window (window_days) must be between 1 and 60 days.');
    END IF;
    IF NOT COALESCE((p_ret ->> 'exclusions_confirmed')::boolean, FALSE) THEN
      v_errors := array_append(v_errors, 'Return policy eligibility/exclusions must be explicitly confirmed.');
    END IF;
  END IF;

  RETURN jsonb_build_object(
    'valid', COALESCE(array_length(v_errors, 1), 0) = 0,
    'errors', to_jsonb(v_errors)
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.app_inspect_checkout_settings()
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_gst RECORD;
  v_ship RECORD;
  v_ret RECORD;
  v_missing_configs TEXT[] := ARRAY[]::TEXT[];
  v_missing_details TEXT[] := ARRAY[]::TEXT[];
  v_validation JSONB;
  v_err TEXT;
  v_gst_ok BOOLEAN := FALSE;
  v_ship_ok BOOLEAN := FALSE;
  v_ret_ok BOOLEAN := FALSE;
BEGIN
  SELECT * INTO v_gst FROM public.settings WHERE key = 'gst_config';
  SELECT * INTO v_ship FROM public.settings WHERE key = 'shipping_config';
  SELECT * INTO v_ret FROM public.settings WHERE key = 'return_policy';

  IF v_gst.key IS NULL THEN
    v_missing_configs := array_append(v_missing_configs, 'gst_config');
    v_missing_details := array_append(v_missing_details, 'gst_config row is missing from public.settings.');
  ELSIF NOT COALESCE(v_gst.is_configured, FALSE) THEN
    v_missing_configs := array_append(v_missing_configs, 'gst_config');
    v_missing_details := array_append(v_missing_details, 'GST configuration (gst_config) has not been confirmed by the Store Owner.');
  END IF;

  IF v_ship.key IS NULL THEN
    v_missing_configs := array_append(v_missing_configs, 'shipping_config');
    v_missing_details := array_append(v_missing_details, 'shipping_config row is missing from public.settings.');
  ELSIF NOT COALESCE(v_ship.is_configured, FALSE) THEN
    v_missing_configs := array_append(v_missing_configs, 'shipping_config');
    v_missing_details := array_append(v_missing_details, 'Shipping configuration (shipping_config) has not been confirmed by the Store Owner.');
  END IF;

  v_validation := public.app_validate_store_settings(v_gst.value_json, v_ship.value_json, NULL);
  FOR v_err IN SELECT value FROM jsonb_array_elements_text(v_validation -> 'errors')
  LOOP
    v_missing_details := array_append(v_missing_details, v_err);
    IF v_err ILIKE '%gst%' OR v_err ILIKE '%origin_state%' THEN
      v_missing_configs := array_append(v_missing_configs, 'gst_config');
    END IF;
    IF v_err ILIKE '%shipping%' OR v_err ILIKE '%pickup%' OR v_err ILIKE '%delivery%' OR v_err ILIKE '%payment%' OR v_err ILIKE '%razorpay%' THEN
      v_missing_configs := array_append(v_missing_configs, 'shipping_config');
    END IF;
  END LOOP;

  SELECT COALESCE(array_agg(DISTINCT x), ARRAY[]::TEXT[]) INTO v_missing_configs FROM unnest(v_missing_configs) AS x;
  SELECT COALESCE(array_agg(DISTINCT x), ARRAY[]::TEXT[]) INTO v_missing_details FROM unnest(v_missing_details) AS x;

  v_gst_ok := COALESCE(v_gst.is_configured, FALSE)
    AND NOT ('gst_config' = ANY(v_missing_configs));
  v_ship_ok := COALESCE(v_ship.is_configured, FALSE)
    AND NOT ('shipping_config' = ANY(v_missing_configs));
  v_ret_ok := COALESCE(v_ret.is_configured, FALSE)
    AND COALESCE((v_ret.value_json ->> 'exclusions_confirmed')::boolean, FALSE);

  RETURN jsonb_build_object(
    'ready', COALESCE(array_length(v_missing_details, 1), 0) = 0 AND v_gst_ok AND v_ship_ok,
    'gst_confirmed', v_gst_ok,
    'shipping_confirmed', v_ship_ok,
    'return_policy_confirmed', v_ret_ok,
    'missing_configs', to_jsonb(v_missing_configs),
    'missing_details', to_jsonb(v_missing_details)
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_confirm_store_settings(p_payload JSONB)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_actor UUID := public.app_require_admin_perm('settings:write', TRUE);
  v_gst JSONB := p_payload -> 'gst_config';
  v_ship JSONB := p_payload -> 'shipping_config';
  v_ret JSONB := p_payload -> 'return_policy';
  v_comm JSONB := p_payload -> 'commercial_rules';
  v_validation JSONB;
  v_first_err TEXT;
  v_comm_bps INTEGER;
BEGIN
  IF NOT public.app_has_role('owner') THEN
    RAISE EXCEPTION 'Only the Store Owner can confirm store settings';
  END IF;

  v_validation := public.app_validate_store_settings(v_gst, v_ship, v_ret);
  IF NOT COALESCE((v_validation ->> 'valid')::boolean, FALSE) THEN
    SELECT value INTO v_first_err FROM jsonb_array_elements_text(v_validation -> 'errors') LIMIT 1;
    RAISE EXCEPTION 'Settings validation failed: %', COALESCE(v_first_err, 'Incomplete configuration');
  END IF;

  INSERT INTO public.settings (key, value_json, is_configured, is_public_safe, description, updated_by, updated_at)
  VALUES (
    'gst_config',
    jsonb_build_object(
      'currency', UPPER(trim(v_gst ->> 'currency')),
      'country', trim(v_gst ->> 'country'),
      'origin_state', trim(v_gst ->> 'origin_state'),
      'is_gst_registered', COALESCE((v_gst ->> 'is_gst_registered')::boolean, FALSE),
      'gstin', CASE WHEN COALESCE((v_gst ->> 'is_gst_registered')::boolean, FALSE) THEN UPPER(trim(v_gst ->> 'gstin')) ELSE NULL END,
      'tax_inclusive', COALESCE((v_gst ->> 'tax_inclusive')::boolean, TRUE),
      'demo_mode', COALESCE((v_gst ->> 'demo_mode')::boolean, TRUE),
      'rounding_mode', COALESCE(NULLIF(v_gst ->> 'rounding_mode', ''), 'half_up'),
      'invoice_prefix', COALESCE(NULLIF(v_gst ->> 'invoice_prefix', ''), CASE WHEN COALESCE((v_gst ->> 'demo_mode')::boolean, TRUE) THEN 'INV-DEMO' ELSE 'INV' END),
      'multi_seller_issuer', COALESCE(NULLIF(v_gst ->> 'multi_seller_issuer', ''), 'platform_demo')
    ),
    TRUE,
    FALSE,
    'Owner-confirmed tax registration & GST configuration',
    v_actor,
    NOW()
  )
  ON CONFLICT (key) DO UPDATE SET
    value_json = EXCLUDED.value_json,
    is_configured = TRUE,
    updated_by = v_actor,
    updated_at = NOW();

  INSERT INTO public.settings (key, value_json, is_configured, is_public_safe, description, updated_by, updated_at)
  VALUES (
    'shipping_config',
    jsonb_build_object(
      'currency', UPPER(trim(COALESCE(v_ship ->> 'currency', 'INR'))),
      'country', trim(COALESCE(v_ship ->> 'country', 'India')),
      'shipping_type', 'fixed',
      'fixed_fee_paise', (v_ship ->> 'fixed_fee_paise')::bigint,
      'free_threshold_paise', NULLIF(trim(COALESCE(v_ship ->> 'free_threshold_paise', '')), '')::bigint,
      'per_order_basis', TRUE,
      'eta_min_days', (v_ship ->> 'eta_min_days')::integer,
      'eta_max_days', (v_ship ->> 'eta_max_days')::integer,
      'pickup_address', trim(v_ship ->> 'pickup_address'),
      'cod_enabled', COALESCE((v_ship ->> 'cod_enabled')::boolean, TRUE),
      'manual_upi_enabled', COALESCE((v_ship ->> 'manual_upi_enabled')::boolean, TRUE),
      'live_razorpay_enabled', COALESCE((v_ship ->> 'live_razorpay_enabled')::boolean, FALSE),
      'demo_mode', COALESCE((v_ship ->> 'demo_mode')::boolean, TRUE)
    ),
    TRUE,
    FALSE,
    'Owner-confirmed shipping, delivery window, payment modes & pickup configuration',
    v_actor,
    NOW()
  )
  ON CONFLICT (key) DO UPDATE SET
    value_json = EXCLUDED.value_json,
    is_configured = TRUE,
    updated_by = v_actor,
    updated_at = NOW();

  IF v_ret IS NOT NULL THEN
    INSERT INTO public.settings (key, value_json, is_configured, is_public_safe, description, updated_by, updated_at)
    VALUES (
      'return_policy',
      jsonb_build_object(
        'window_days', COALESCE((v_ret ->> 'window_days')::integer, 7),
        'unused_with_tags', COALESCE((v_ret ->> 'unused_with_tags')::boolean, TRUE),
        'exclusions_confirmed', COALESCE((v_ret ->> 'exclusions_confirmed')::boolean, TRUE),
        'exchange_supported', COALESCE((v_ret ->> 'exchange_supported')::boolean, TRUE),
        'demo_mode', COALESCE((v_ret ->> 'demo_mode')::boolean, TRUE)
      ),
      TRUE,
      TRUE,
      'Owner-confirmed customer return & exchange policy',
      v_actor,
      NOW()
    )
    ON CONFLICT (key) DO UPDATE SET
      value_json = EXCLUDED.value_json,
      is_configured = TRUE,
      updated_by = v_actor,
      updated_at = NOW();
  END IF;

  IF v_comm IS NOT NULL AND NULLIF(trim(COALESCE(v_comm ->> 'default_seller_commission_bps', '')), '') IS NOT NULL THEN
    v_comm_bps := (v_comm ->> 'default_seller_commission_bps')::integer;
    IF v_comm_bps < 0 OR v_comm_bps > 5000 THEN
      RAISE EXCEPTION 'Seller commission must be between 0 and 5000 bps (0-50%%)';
    END IF;
    INSERT INTO public.settings (key, value_json, is_configured, is_public_safe, description, updated_by, updated_at)
    VALUES (
      'commercial_rules',
      jsonb_build_object(
        'coupon_stacking', COALESCE((v_comm ->> 'coupon_stacking')::boolean, FALSE),
        'default_seller_commission_bps', v_comm_bps,
        'b2b_enabled', COALESCE((v_comm ->> 'b2b_enabled')::boolean, FALSE),
        'cost_method', 'weighted_avg',
        'demo_mode', COALESCE((v_comm ->> 'demo_mode')::boolean, TRUE)
      ),
      TRUE,
      FALSE,
      'Owner-confirmed marketplace commission & B2B rules',
      v_actor,
      NOW()
    )
    ON CONFLICT (key) DO UPDATE SET
      value_json = EXCLUDED.value_json,
      is_configured = TRUE,
      updated_by = v_actor,
      updated_at = NOW();
  END IF;

  INSERT INTO public.audit_logs (actor_id, action, entity_type, entity_id, reason, changes_redacted)
  VALUES (
    v_actor,
    'store_settings_confirmed',
    'settings',
    'gst_config,shipping_config',
    'Owner validated and confirmed store checkout configuration',
    jsonb_build_object(
      'origin_state', trim(v_gst ->> 'origin_state'),
      'is_gst_registered', COALESCE((v_gst ->> 'is_gst_registered')::boolean, FALSE),
      'fixed_fee_paise', (v_ship ->> 'fixed_fee_paise')::bigint,
      'free_threshold_paise', NULLIF(trim(COALESCE(v_ship ->> 'free_threshold_paise', '')), '')::bigint,
      'eta_days', (v_ship ->> 'eta_min_days') || '-' || (v_ship ->> 'eta_max_days'),
      'demo_mode', COALESCE((v_gst ->> 'demo_mode')::boolean, TRUE)
    )
  );

  RETURN public.app_inspect_checkout_settings();
END;
$$;

-- ============================================================================
-- SECTION 5: PUBLIC CATALOGUE, SEARCH, PDP & OFFERS RPCs (NO COST/SUPPLIER LEAKAGE)
-- ============================================================================
CREATE OR REPLACE FUNCTION public.storefront_get_home_payload()
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_banners JSONB;
  v_brands JSONB;
  v_categories JSONB;
  v_activities JSONB;
  v_departments JSONB;
  v_sections JSONB;
  v_settings JSONB;
  v_ship_summary JSONB := '{}'::jsonb;
  v_readiness JSONB := public.app_inspect_checkout_settings();
  v_ship RECORD;
  v_gst RECORD;
  v_new_arrivals JSONB;
  v_bestsellers JSONB;
  v_promos JSONB;
BEGIN
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id', b.id, 'title', b.title, 'subtitle', b.subtitle, 'image_path', b.image_path,
    'alt_text', b.alt_text, 'target_url', b.target_url, 'sort_order', b.sort_order
  ) ORDER BY b.sort_order, b.created_at DESC), '[]'::jsonb)
  INTO v_banners
  FROM public.banners b
  WHERE b.is_active = TRUE
    AND (b.starts_at IS NULL OR b.starts_at <= NOW())
    AND (b.ends_at IS NULL OR b.ends_at > NOW());

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id', br.id, 'name', br.name, 'slug', br.slug, 'is_own_brand', br.is_own_brand,
    'product_count', (SELECT count(*) FROM public.products p WHERE p.brand_id = br.id AND p.listing_status = 'published')
  ) ORDER BY br.name), '[]'::jsonb)
  INTO v_brands
  FROM public.brands br WHERE br.is_active = TRUE;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id', c.id, 'name', c.name, 'slug', c.slug, 'department', c.department, 'parent_id', c.parent_id
  ) ORDER BY c.sort_order, c.name), '[]'::jsonb)
  INTO v_categories
  FROM public.categories c WHERE c.is_active = TRUE;

  SELECT COALESCE(jsonb_agg(jsonb_build_object('id', a.id, 'name', a.name, 'slug', a.slug) ORDER BY a.name), '[]'::jsonb)
  INTO v_activities
  FROM public.activities a WHERE a.is_active = TRUE;

  SELECT COALESCE(jsonb_agg(jsonb_build_object('department', d.department, 'count', d.cnt)), '[]'::jsonb)
  INTO v_departments
  FROM (
    SELECT department, count(*) AS cnt
    FROM public.products WHERE listing_status = 'published'
    GROUP BY department ORDER BY cnt DESC
  ) d;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'section_key', cs.section_key, 'title', cs.title, 'body', cs.body,
    'seo_title', cs.seo_title, 'seo_description', cs.seo_description
  )), '[]'::jsonb)
  INTO v_sections
  FROM public.content_sections cs WHERE cs.is_published = TRUE;

  SELECT COALESCE(jsonb_object_agg(s.key, jsonb_build_object('value', s.value_json, 'is_configured', s.is_configured)), '{}'::jsonb)
  INTO v_settings
  FROM public.settings s WHERE s.is_public_safe = TRUE;

  SELECT * INTO v_ship FROM public.settings WHERE key = 'shipping_config';
  SELECT * INTO v_gst FROM public.settings WHERE key = 'gst_config';
  IF v_ship.key IS NOT NULL THEN
    v_ship_summary := jsonb_build_object(
      'is_configured', COALESCE(v_ship.is_configured, FALSE),
      'shipping_type', COALESCE(v_ship.value_json ->> 'shipping_type', 'fixed'),
      'fixed_fee_paise', (v_ship.value_json ->> 'fixed_fee_paise')::bigint,
      'free_threshold_paise', NULLIF(v_ship.value_json ->> 'free_threshold_paise', '')::bigint,
      'eta_min_days', (v_ship.value_json ->> 'eta_min_days')::integer,
      'eta_max_days', (v_ship.value_json ->> 'eta_max_days')::integer,
      'cod_enabled', COALESCE((v_ship.value_json ->> 'cod_enabled')::boolean, TRUE),
      'manual_upi_enabled', COALESCE((v_ship.value_json ->> 'manual_upi_enabled')::boolean, TRUE),
      'live_razorpay_enabled', COALESCE((v_ship.value_json ->> 'live_razorpay_enabled')::boolean, FALSE),
      'demo_mode', COALESCE((v_gst.value_json ->> 'demo_mode')::boolean, TRUE)
    );
  END IF;

  WITH stock_agg AS (
    SELECT variant_id, GREATEST(0, COALESCE(SUM(on_hand_qty - reserved_qty), 0))::int AS available_qty
    FROM public.inventory_balances GROUP BY variant_id
  ),
  rev_agg AS (
    SELECT product_id, ROUND(AVG(rating)::numeric, 1) AS avg_rating, count(*)::int AS review_count
    FROM public.reviews WHERE moderation_status = 'approved' GROUP BY product_id
  ),
  prod_cards AS (
    SELECT
      p.id, p.slug, p.title, p.subtitle, p.department, p.is_demo_data, p.created_at,
      br.name AS brand_name, br.slug AS brand_slug,
      pt.name AS product_type_name, pt.slug AS product_type_slug,
      MIN(v.selling_price_paise) AS min_price_paise,
      MAX(v.selling_price_paise) AS max_price_paise,
      MAX(v.mrp_paise) AS max_mrp_paise,
      COALESCE(SUM(COALESCE(sa.available_qty, 0)), 0)::int AS total_available_qty,
      (SELECT pm.storage_path FROM public.product_media pm WHERE pm.product_id = p.id ORDER BY pm.is_primary DESC, pm.sort_order ASC LIMIT 1) AS image_path,
      (SELECT pm.alt_text FROM public.product_media pm WHERE pm.product_id = p.id ORDER BY pm.is_primary DESC, pm.sort_order ASC LIMIT 1) AS image_alt,
      COALESCE(ra.avg_rating, 0) AS avg_rating,
      COALESCE(ra.review_count, 0) AS review_count
    FROM public.products p
    JOIN public.brands br ON br.id = p.brand_id
    JOIN public.product_types pt ON pt.id = p.product_type_id
    JOIN public.variants v ON v.product_id = p.id AND v.is_active = TRUE
    LEFT JOIN stock_agg sa ON sa.variant_id = v.id
    LEFT JOIN rev_agg ra ON ra.product_id = p.id
    WHERE p.listing_status = 'published'
    GROUP BY p.id, br.name, br.slug, pt.name, pt.slug, ra.avg_rating, ra.review_count
  )
  SELECT COALESCE(jsonb_agg(row_to_json(t)), '[]'::jsonb)
  INTO v_new_arrivals
  FROM (SELECT * FROM prod_cards ORDER BY created_at DESC, id ASC LIMIT 8) t;

  WITH sales_agg AS (
    SELECT oi.product_id, COALESCE(SUM(oi.qty), 0)::bigint AS sold_qty
    FROM public.order_items oi
    JOIN public.orders o ON o.id = oi.order_id
    WHERE o.order_status <> 'cancelled'
    GROUP BY oi.product_id
  ),
  stock_agg AS (
    SELECT variant_id, GREATEST(0, COALESCE(SUM(on_hand_qty - reserved_qty), 0))::int AS available_qty
    FROM public.inventory_balances GROUP BY variant_id
  ),
  rev_agg AS (
    SELECT product_id, ROUND(AVG(rating)::numeric, 1) AS avg_rating, count(*)::int AS review_count
    FROM public.reviews WHERE moderation_status = 'approved' GROUP BY product_id
  )
  SELECT COALESCE(jsonb_agg(row_to_json(t)), '[]'::jsonb)
  INTO v_bestsellers
  FROM (
    SELECT
      p.id, p.slug, p.title, p.subtitle, p.department, p.is_demo_data,
      br.name AS brand_name, br.slug AS brand_slug,
      pt.name AS product_type_name, pt.slug AS product_type_slug,
      MIN(v.selling_price_paise) AS min_price_paise,
      MAX(v.selling_price_paise) AS max_price_paise,
      MAX(v.mrp_paise) AS max_mrp_paise,
      COALESCE(SUM(COALESCE(sa.available_qty, 0)), 0)::int AS total_available_qty,
      (SELECT pm.storage_path FROM public.product_media pm WHERE pm.product_id = p.id ORDER BY pm.is_primary DESC, pm.sort_order ASC LIMIT 1) AS image_path,
      (SELECT pm.alt_text FROM public.product_media pm WHERE pm.product_id = p.id ORDER BY pm.is_primary DESC, pm.sort_order ASC LIMIT 1) AS image_alt,
      COALESCE(ra.avg_rating, 0) AS avg_rating,
      COALESCE(ra.review_count, 0) AS review_count,
      sal.sold_qty
    FROM sales_agg sal
    JOIN public.products p ON p.id = sal.product_id AND p.listing_status = 'published'
    JOIN public.brands br ON br.id = p.brand_id
    JOIN public.product_types pt ON pt.id = p.product_type_id
    JOIN public.variants v ON v.product_id = p.id AND v.is_active = TRUE
    LEFT JOIN stock_agg sa ON sa.variant_id = v.id
    LEFT JOIN rev_agg ra ON ra.product_id = p.id
    WHERE sal.sold_qty > 0
    GROUP BY p.id, br.name, br.slug, pt.name, pt.slug, ra.avg_rating, ra.review_count, sal.sold_qty
    ORDER BY sal.sold_qty DESC, p.id ASC
    LIMIT 8
  ) t;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id', pr.id, 'name', pr.name, 'promo_type', pr.promo_type,
    'discount_type', pr.discount_type, 'discount_value', pr.discount_value,
    'min_order_paise', pr.min_order_paise, 'max_discount_paise', pr.max_discount_paise,
    'starts_at', pr.starts_at, 'ends_at', pr.ends_at
  ) ORDER BY pr.starts_at DESC), '[]'::jsonb)
  INTO v_promos
  FROM public.promotions pr
  WHERE pr.is_active = TRUE
    AND pr.promo_type IN ('flash_sale', 'seasonal', 'bundle')
    AND pr.starts_at <= NOW()
    AND (pr.ends_at IS NULL OR pr.ends_at > NOW());

  RETURN jsonb_build_object(
    'banners', v_banners,
    'brands', v_brands,
    'categories', v_categories,
    'activities', v_activities,
    'departments', v_departments,
    'content_sections', v_sections,
    'public_settings', v_settings,
    'checkout_readiness', v_readiness,
    'shipping_summary', v_ship_summary,
    'new_arrivals', v_new_arrivals,
    'bestsellers', v_bestsellers,
    'active_promos', v_promos
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.storefront_browse_products(p_params JSONB DEFAULT '{}'::jsonb)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_q TEXT := NULLIF(trim(COALESCE(p_params ->> 'q', '')), '');
  v_dept TEXT := NULLIF(trim(COALESCE(p_params ->> 'department', '')), '');
  v_cat TEXT := NULLIF(trim(COALESCE(p_params ->> 'category', '')), '');
  v_brand TEXT := NULLIF(trim(COALESCE(p_params ->> 'brand', '')), '');
  v_type TEXT := NULLIF(trim(COALESCE(p_params ->> 'product_type', '')), '');
  v_act TEXT := NULLIF(trim(COALESCE(p_params ->> 'activity', '')), '');
  v_size TEXT := NULLIF(trim(COALESCE(p_params ->> 'size', '')), '');
  v_color TEXT := NULLIF(trim(COALESCE(p_params ->> 'color', '')), '');
  v_in_stock BOOLEAN := COALESCE((p_params ->> 'in_stock')::boolean, FALSE);
  v_min_p BIGINT := NULLIF(p_params ->> 'min_price_paise', '')::bigint;
  v_max_p BIGINT := NULLIF(p_params ->> 'max_price_paise', '')::bigint;
  v_sort TEXT := COALESCE(NULLIF(p_params ->> 'sort', ''), 'newest');
  v_page INTEGER := GREATEST(1, COALESCE((p_params ->> 'page')::integer, 1));
  v_page_size INTEGER := LEAST(48, GREATEST(1, COALESCE((p_params ->> 'page_size')::integer, 16)));
  v_offset INTEGER := (v_page - 1) * v_page_size;
  v_total BIGINT;
  v_items JSONB;
  v_facets JSONB;
BEGIN
  WITH stock_agg AS (
    SELECT variant_id, GREATEST(0, COALESCE(SUM(on_hand_qty - reserved_qty), 0))::int AS available_qty
    FROM public.inventory_balances
    GROUP BY variant_id
  ),
  eligible_products AS (
    SELECT
      p.id, p.slug, p.title, p.subtitle, p.department, p.material, p.is_demo_data, p.created_at,
      br.name AS brand_name, br.slug AS brand_slug,
      pt.name AS product_type_name, pt.slug AS product_type_slug, pt.requires_shoe_size,
      MIN(v.selling_price_paise) AS min_price_paise,
      MAX(v.selling_price_paise) AS max_price_paise,
      MAX(v.mrp_paise) AS max_mrp_paise,
      COALESCE(SUM(COALESCE(sa.available_qty, 0)), 0)::int AS total_available_qty,
      (SELECT pm.storage_path FROM public.product_media pm WHERE pm.product_id = p.id ORDER BY pm.is_primary DESC, pm.sort_order ASC LIMIT 1) AS image_path,
      (SELECT pm.alt_text FROM public.product_media pm WHERE pm.product_id = p.id ORDER BY pm.is_primary DESC, pm.sort_order ASC LIMIT 1) AS image_alt,
      COALESCE((SELECT ROUND(AVG(r.rating)::numeric, 1) FROM public.reviews r WHERE r.product_id = p.id AND r.moderation_status = 'approved'), 0) AS avg_rating,
      COALESCE((SELECT count(*)::int FROM public.reviews r WHERE r.product_id = p.id AND r.moderation_status = 'approved'), 0) AS review_count,
      COALESCE((SELECT SUM(oi.qty)::bigint FROM public.order_items oi JOIN public.orders o ON o.id = oi.order_id WHERE oi.product_id = p.id AND o.order_status <> 'cancelled'), 0) AS sold_qty
    FROM public.products p
    JOIN public.brands br ON br.id = p.brand_id
    JOIN public.product_types pt ON pt.id = p.product_type_id
    JOIN public.variants v ON v.product_id = p.id AND v.is_active = TRUE
    LEFT JOIN stock_agg sa ON sa.variant_id = v.id
    WHERE p.listing_status = 'published'
      AND (v_dept IS NULL OR p.department = v_dept OR (v_dept IN ('men', 'women') AND p.department = 'unisex'))
      AND (v_brand IS NULL OR br.slug = v_brand)
      AND (v_type IS NULL OR pt.slug = v_type)
      AND (v_cat IS NULL OR EXISTS (
        SELECT 1 FROM public.product_categories pc JOIN public.categories c ON c.id = pc.category_id
        WHERE pc.product_id = p.id AND c.slug = v_cat
      ))
      AND (v_act IS NULL OR EXISTS (
        SELECT 1 FROM public.product_activities pa JOIN public.activities a ON a.id = pa.activity_id
        WHERE pa.product_id = p.id AND a.slug = v_act
      ))
      AND (v_q IS NULL OR (
        p.title ILIKE '%' || v_q || '%'
        OR COALESCE(p.subtitle, '') ILIKE '%' || v_q || '%'
        OR COALESCE(p.material, '') ILIKE '%' || v_q || '%'
        OR br.name ILIKE '%' || v_q || '%'
        OR pt.name ILIKE '%' || v_q || '%'
      ))
      -- Same purchasable variant predicate for size, color, price range & availability
      AND EXISTS (
        SELECT 1
        FROM public.variants vf
        LEFT JOIN stock_agg sf ON sf.variant_id = vf.id
        WHERE vf.product_id = p.id
          AND vf.is_active = TRUE
          AND (v_size IS NULL OR vf.size_label = v_size)
          AND (v_color IS NULL OR LOWER(vf.color_name) = LOWER(v_color))
          AND (v_min_p IS NULL OR vf.selling_price_paise >= v_min_p)
          AND (v_max_p IS NULL OR vf.selling_price_paise <= v_max_p)
          AND (NOT v_in_stock OR COALESCE(sf.available_qty, 0) > 0)
      )
    GROUP BY p.id, br.name, br.slug, pt.name, pt.slug, pt.requires_shoe_size
  )
  SELECT
    (SELECT count(*) FROM eligible_products),
    COALESCE((
      SELECT jsonb_agg(row_to_json(paged))
      FROM (
        SELECT * FROM eligible_products
        ORDER BY
          CASE WHEN v_sort = 'price_asc' THEN min_price_paise END ASC,
          CASE WHEN v_sort = 'price_desc' THEN min_price_paise END DESC,
          CASE WHEN v_sort = 'popular' THEN sold_qty END DESC,
          created_at DESC,
          id ASC
        LIMIT v_page_size OFFSET v_offset
      ) paged
    ), '[]'::jsonb)
  INTO v_total, v_items;

  SELECT jsonb_build_object(
    'sizes', COALESCE((SELECT jsonb_agg(DISTINCT v.size_label ORDER BY v.size_label) FROM public.variants v JOIN public.products p ON p.id = v.product_id WHERE p.listing_status = 'published' AND v.is_active = TRUE AND v.size_label IS NOT NULL), '[]'::jsonb),
    'colors', COALESCE((SELECT jsonb_agg(DISTINCT jsonb_build_object('name', v.color_name, 'hex', v.color_hex)) FROM public.variants v JOIN public.products p ON p.id = v.product_id WHERE p.listing_status = 'published' AND v.is_active = TRUE), '[]'::jsonb),
    'brands', COALESCE((SELECT jsonb_agg(jsonb_build_object('name', b.name, 'slug', b.slug) ORDER BY b.name) FROM public.brands b WHERE b.is_active = TRUE), '[]'::jsonb),
    'categories', COALESCE((SELECT jsonb_agg(jsonb_build_object('name', c.name, 'slug', c.slug, 'department', c.department) ORDER BY c.sort_order) FROM public.categories c WHERE c.is_active = TRUE), '[]'::jsonb),
    'activities', COALESCE((SELECT jsonb_agg(jsonb_build_object('name', a.name, 'slug', a.slug) ORDER BY a.name) FROM public.activities a WHERE a.is_active = TRUE), '[]'::jsonb),
    'product_types', COALESCE((SELECT jsonb_agg(jsonb_build_object('name', pt.name, 'slug', pt.slug) ORDER BY pt.name) FROM public.product_types pt), '[]'::jsonb)
  ) INTO v_facets;

  RETURN jsonb_build_object(
    'total_count', v_total,
    'page', v_page,
    'page_size', v_page_size,
    'items', v_items,
    'facets', v_facets
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.storefront_get_product_detail(p_slug TEXT)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_prod RECORD;
  v_b2b BOOLEAN := public.app_is_approved_b2b();
  v_media JSONB;
  v_variants JSONB;
  v_tiers JSONB := '[]'::jsonb;
  v_reviews JSONB;
  v_rating JSONB;
  v_related JSONB;
  v_cats JSONB;
  v_acts JSONB;
BEGIN
  SELECT p.*, br.name AS brand_name, br.slug AS brand_slug,
         pt.name AS product_type_name, pt.slug AS product_type_slug, pt.requires_shoe_size,
         sc.name AS size_chart_name, sc.size_system AS size_chart_system, sc.measurements_json AS size_chart_rows,
         tc.hsn_code
  INTO v_prod
  FROM public.products p
  JOIN public.brands br ON br.id = p.brand_id
  JOIN public.product_types pt ON pt.id = p.product_type_id
  LEFT JOIN public.size_charts sc ON sc.id = p.size_chart_id
  LEFT JOIN public.tax_classes tc ON tc.id = p.tax_class_id
  WHERE p.slug = p_slug AND p.listing_status = 'published'
  LIMIT 1;

  IF NOT FOUND THEN
    RETURN NULL;
  END IF;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id', pm.id, 'variant_id', pm.variant_id, 'media_type', pm.media_type,
    'storage_path', pm.storage_path, 'alt_text', pm.alt_text,
    'is_primary', pm.is_primary, 'sort_order', pm.sort_order
  ) ORDER BY pm.is_primary DESC, pm.sort_order ASC), '[]'::jsonb)
  INTO v_media
  FROM public.product_media pm WHERE pm.product_id = v_prod.id;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id', v.id, 'sku', v.sku, 'canonical_option_key', v.canonical_option_key,
    'size_label', v.size_label, 'size_system', v.size_system,
    'color_name', v.color_name, 'color_hex', v.color_hex,
    'mrp_paise', v.mrp_paise, 'selling_price_paise', v.selling_price_paise,
    'available_qty', GREATEST(0, COALESCE((SELECT SUM(ib.on_hand_qty - ib.reserved_qty) FROM public.inventory_balances ib WHERE ib.variant_id = v.id), 0))::int
  ) ORDER BY v.color_name, v.size_label), '[]'::jsonb)
  INTO v_variants
  FROM public.variants v
  WHERE v.product_id = v_prod.id AND v.is_active = TRUE;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id', pt.id, 'variant_id', pt.variant_id, 'min_qty', pt.min_qty, 'max_qty', pt.max_qty,
    'unit_price_paise', pt.unit_price_paise, 'discount_bps', pt.discount_bps
  ) ORDER BY pt.min_qty), '[]'::jsonb)
  INTO v_tiers
  FROM public.price_tiers pt
  WHERE pt.product_id = v_prod.id
    AND pt.is_active = TRUE
    AND pt.effective_from <= NOW()
    AND (pt.effective_to IS NULL OR pt.effective_to > NOW());

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id', r.id, 'rating', r.rating, 'title', r.title, 'body', r.body,
    'is_verified_purchase', r.is_verified_purchase, 'is_demo_review', r.is_demo_review,
    'reviewer_name', COALESCE(c.full_name, 'SEEKIN Shopper'),
    'created_at', r.created_at
  ) ORDER BY r.created_at DESC), '[]'::jsonb)
  INTO v_reviews
  FROM public.reviews r
  LEFT JOIN public.customers c ON c.id = r.customer_id
  WHERE r.product_id = v_prod.id AND r.moderation_status = 'approved';

  SELECT jsonb_build_object(
    'avg_rating', COALESCE(ROUND(AVG(rating)::numeric, 1), 0),
    'review_count', count(*)::int
  ) INTO v_rating
  FROM public.reviews WHERE product_id = v_prod.id AND moderation_status = 'approved';

  SELECT COALESCE(jsonb_agg(jsonb_build_object('name', c.name, 'slug', c.slug)), '[]'::jsonb)
  INTO v_cats
  FROM public.product_categories pc JOIN public.categories c ON c.id = pc.category_id
  WHERE pc.product_id = v_prod.id;

  SELECT COALESCE(jsonb_agg(jsonb_build_object('name', a.name, 'slug', a.slug)), '[]'::jsonb)
  INTO v_acts
  FROM public.product_activities pa JOIN public.activities a ON a.id = pa.activity_id
  WHERE pa.product_id = v_prod.id;

  SELECT COALESCE(jsonb_agg(row_to_json(rel)), '[]'::jsonb)
  INTO v_related
  FROM (
    SELECT p.id, p.slug, p.title, br.name AS brand_name,
      MIN(v.selling_price_paise) AS min_price_paise, MAX(v.mrp_paise) AS max_mrp_paise,
      (SELECT pm.storage_path FROM public.product_media pm WHERE pm.product_id = p.id ORDER BY pm.is_primary DESC, pm.sort_order ASC LIMIT 1) AS image_path
    FROM public.products p
    JOIN public.brands br ON br.id = p.brand_id
    JOIN public.variants v ON v.product_id = p.id AND v.is_active = TRUE
    WHERE p.listing_status = 'published' AND p.id <> v_prod.id
      AND (p.product_type_id = v_prod.product_type_id OR p.department = v_prod.department)
    GROUP BY p.id, br.name
    ORDER BY (p.product_type_id = v_prod.product_type_id) DESC, p.created_at DESC
    LIMIT 6
  ) rel;

  RETURN jsonb_build_object(
    'product', jsonb_build_object(
      'id', v_prod.id, 'slug', v_prod.slug, 'title', v_prod.title, 'subtitle', v_prod.subtitle,
      'description', v_prod.description, 'department', v_prod.department, 'material', v_prod.material,
      'style_code', v_prod.style_code, 'gender_target', v_prod.gender_target,
      'specifications_json', v_prod.specifications_json, 'seo_title', v_prod.seo_title,
      'seo_description', v_prod.seo_description, 'is_demo_data', v_prod.is_demo_data,
      'brand_name', v_prod.brand_name, 'brand_slug', v_prod.brand_slug,
      'product_type_name', v_prod.product_type_name, 'product_type_slug', v_prod.product_type_slug,
      'requires_shoe_size', v_prod.requires_shoe_size, 'hsn_code', v_prod.hsn_code,
      'size_chart', CASE WHEN v_prod.size_chart_name IS NOT NULL THEN jsonb_build_object(
        'name', v_prod.size_chart_name, 'size_system', v_prod.size_chart_system, 'rows', v_prod.size_chart_rows
      ) ELSE NULL END,
      'categories', v_cats, 'activities', v_acts
    ),
    'media', v_media,
    'variants', v_variants,
    'b2b_eligible', v_b2b,
    'b2b_tiers', CASE WHEN v_b2b THEN v_tiers ELSE '[]'::jsonb END,
    'wholesale_tiers', v_tiers,
    'reviews', v_reviews,
    'rating_summary', v_rating,
    'related_products', v_related
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.storefront_check_pincode(p_pincode TEXT)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_row RECORD;
  v_ship RECORD;
  v_cod_enabled BOOLEAN := TRUE;
  v_eta_min INTEGER := 3;
  v_eta_max INTEGER := 7;
BEGIN
  IF p_pincode IS NULL OR p_pincode !~ '^[1-9][0-9]{5}$' THEN
    RETURN jsonb_build_object('valid', FALSE, 'serviceable', FALSE, 'message', 'Enter a valid 6-digit PIN code');
  END IF;

  SELECT * INTO v_ship FROM public.settings WHERE key = 'shipping_config';
  IF v_ship.key IS NOT NULL AND v_ship.is_configured THEN
    v_cod_enabled := COALESCE((v_ship.value_json ->> 'cod_enabled')::boolean, TRUE);
    v_eta_min := COALESCE((v_ship.value_json ->> 'eta_min_days')::integer, 3);
    v_eta_max := COALESCE((v_ship.value_json ->> 'eta_max_days')::integer, 7);
  END IF;

  SELECT * INTO v_row FROM public.serviceable_pincodes WHERE pincode = p_pincode LIMIT 1;
  IF FOUND THEN
    IF NOT v_row.is_serviceable THEN
      RETURN jsonb_build_object('valid', TRUE, 'serviceable', FALSE, 'cod_available', FALSE, 'pincode', p_pincode);
    END IF;
    RETURN jsonb_build_object(
      'valid', TRUE,
      'serviceable', TRUE,
      'pincode', v_row.pincode,
      'city', v_row.city,
      'state', v_row.state,
      'cod_available', (v_row.cod_available AND v_cod_enabled),
      'eta_min_days', COALESCE((v_ship.value_json ->> 'eta_min_days')::integer, v_row.eta_min_days, v_eta_min),
      'eta_max_days', COALESCE((v_ship.value_json ->> 'eta_max_days')::integer, v_row.eta_max_days, v_eta_max)
    );
  END IF;

  -- Pan-India fallback for valid 6-digit PINs not explicitly blocked in serviceable_pincodes
  RETURN jsonb_build_object(
    'valid', TRUE,
    'serviceable', TRUE,
    'pincode', p_pincode,
    'city', '',
    'state', '',
    'cod_available', v_cod_enabled,
    'eta_min_days', v_eta_min,
    'eta_max_days', v_eta_max
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.storefront_resolve_variants(p_variant_ids UUID[])
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_b2b BOOLEAN := public.app_is_approved_b2b();
  v_rows JSONB;
BEGIN
  IF p_variant_ids IS NULL OR array_length(p_variant_ids, 1) IS NULL THEN
    RETURN '[]'::jsonb;
  END IF;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'variant_id', v.id,
    'product_id', p.id,
    'product_slug', p.slug,
    'product_title', p.title,
    'brand_name', br.name,
    'sku', v.sku,
    'size_label', v.size_label,
    'color_name', v.color_name,
    'color_hex', v.color_hex,
    'mrp_paise', v.mrp_paise,
    'selling_price_paise', v.selling_price_paise,
    'is_available', (p.listing_status = 'published' AND v.is_active = TRUE),
    'available_qty', GREATEST(0, COALESCE((SELECT SUM(ib.on_hand_qty - ib.reserved_qty) FROM public.inventory_balances ib WHERE ib.variant_id = v.id), 0))::int,
    'image_path', (SELECT pm.storage_path FROM public.product_media pm WHERE pm.product_id = p.id ORDER BY pm.is_primary DESC, pm.sort_order ASC LIMIT 1),
    'b2b_eligible', v_b2b
  )), '[]'::jsonb)
  INTO v_rows
  FROM public.variants v
  JOIN public.products p ON p.id = v.product_id
  JOIN public.brands br ON br.id = p.brand_id
  WHERE v.id = ANY(p_variant_ids);

  RETURN v_rows;
END;
$$;

-- ============================================================================
-- SECTION 6: PERSISTENT CART & WISHLIST MERGE RPCs
-- ============================================================================
CREATE OR REPLACE FUNCTION public.storefront_sync_cart(p_guest_items JSONB DEFAULT '[]'::jsonb, p_mode TEXT DEFAULT 'merge')
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_cid UUID := public.storefront_ensure_customer_profile();
  v_cart_id UUID;
  v_item JSONB;
  v_vid UUID;
  v_req_qty INTEGER;
  v_avail INTEGER;
  v_final_qty INTEGER;
  v_adjustments JSONB := '[]'::jsonb;
  v_items JSONB;
BEGIN
  INSERT INTO public.carts (customer_id) VALUES (v_cid) ON CONFLICT (customer_id) DO NOTHING;
  SELECT id INTO v_cart_id FROM public.carts WHERE customer_id = v_cid;

  IF p_mode = 'replace' THEN
    DELETE FROM public.cart_items WHERE cart_id = v_cart_id;
  END IF;

  IF p_guest_items IS NOT NULL AND jsonb_typeof(p_guest_items) = 'array' THEN
    FOR v_item IN SELECT value FROM jsonb_array_elements(p_guest_items)
    LOOP
      v_vid := NULLIF(v_item ->> 'variant_id', '')::uuid;
      v_req_qty := GREATEST(0, COALESCE((v_item ->> 'qty')::integer, 0));
      IF v_vid IS NULL OR v_req_qty <= 0 THEN
        CONTINUE;
      END IF;

      SELECT GREATEST(0, COALESCE(SUM(ib.on_hand_qty - ib.reserved_qty), 0))::int
      INTO v_avail
      FROM public.variants v
      JOIN public.products p ON p.id = v.product_id
      LEFT JOIN public.inventory_balances ib ON ib.variant_id = v.id
      WHERE v.id = v_vid AND v.is_active = TRUE AND p.listing_status = 'published';

      IF NOT FOUND OR v_avail <= 0 THEN
        v_adjustments := v_adjustments || jsonb_build_object('variant_id', v_vid, 'action', 'removed_out_of_stock');
        CONTINUE;
      END IF;

      IF p_mode = 'merge' THEN
        SELECT COALESCE(qty, 0) + v_req_qty INTO v_final_qty FROM public.cart_items WHERE cart_id = v_cart_id AND variant_id = v_vid;
        IF NOT FOUND THEN v_final_qty := v_req_qty; END IF;
      ELSE
        v_final_qty := v_req_qty;
      END IF;

      v_final_qty := LEAST(500, LEAST(v_avail, v_final_qty));
      IF v_final_qty < v_req_qty THEN
        v_adjustments := v_adjustments || jsonb_build_object('variant_id', v_vid, 'action', 'clamped_to_stock', 'qty', v_final_qty);
      END IF;

      INSERT INTO public.cart_items (cart_id, variant_id, qty)
      VALUES (v_cart_id, v_vid, v_final_qty)
      ON CONFLICT (cart_id, variant_id) DO UPDATE SET qty = EXCLUDED.qty, updated_at = NOW();
    END LOOP;
  END IF;

  SELECT COALESCE(jsonb_agg(jsonb_build_object('variant_id', ci.variant_id, 'qty', ci.qty) ORDER BY ci.created_at), '[]'::jsonb)
  INTO v_items
  FROM public.cart_items ci WHERE ci.cart_id = v_cart_id;

  RETURN jsonb_build_object('items', v_items, 'adjustments', v_adjustments);
END;
$$;

CREATE OR REPLACE FUNCTION public.storefront_sync_wishlist(p_guest_items JSONB DEFAULT '[]'::jsonb, p_mode TEXT DEFAULT 'merge')
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_cid UUID := public.storefront_ensure_customer_profile();
  v_wl_id UUID;
  v_item JSONB;
  v_pid UUID;
  v_vid UUID;
  v_items JSONB;
BEGIN
  INSERT INTO public.wishlists (customer_id) VALUES (v_cid) ON CONFLICT (customer_id) DO NOTHING;
  SELECT id INTO v_wl_id FROM public.wishlists WHERE customer_id = v_cid;

  IF p_mode = 'replace' THEN
    DELETE FROM public.wishlist_items WHERE wishlist_id = v_wl_id;
  END IF;

  IF p_guest_items IS NOT NULL AND jsonb_typeof(p_guest_items) = 'array' THEN
    FOR v_item IN SELECT value FROM jsonb_array_elements(p_guest_items)
    LOOP
      v_pid := NULLIF(v_item ->> 'product_id', '')::uuid;
      v_vid := NULLIF(v_item ->> 'variant_id', '')::uuid;
      IF v_pid IS NULL THEN CONTINUE; END IF;
      IF NOT EXISTS (SELECT 1 FROM public.products WHERE id = v_pid AND listing_status = 'published') THEN CONTINUE; END IF;

      INSERT INTO public.wishlist_items (wishlist_id, product_id, variant_id)
      VALUES (v_wl_id, v_pid, v_vid)
      ON CONFLICT (wishlist_id, product_id) DO UPDATE SET variant_id = COALESCE(EXCLUDED.variant_id, public.wishlist_items.variant_id);
    END LOOP;
  END IF;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'product_id', wi.product_id,
    'variant_id', wi.variant_id,
    'slug', p.slug,
    'title', p.title,
    'brand_name', br.name,
    'min_price_paise', (SELECT MIN(v.selling_price_paise) FROM public.variants v WHERE v.product_id = p.id AND v.is_active = TRUE),
    'image_path', (SELECT pm.storage_path FROM public.product_media pm WHERE pm.product_id = p.id ORDER BY pm.is_primary DESC, pm.sort_order ASC LIMIT 1)
  ) ORDER BY wi.created_at DESC), '[]'::jsonb)
  INTO v_items
  FROM public.wishlist_items wi
  JOIN public.products p ON p.id = wi.product_id AND p.listing_status = 'published'
  JOIN public.brands br ON br.id = p.brand_id
  WHERE wi.wishlist_id = v_wl_id;

  RETURN jsonb_build_object('items', v_items);
END;
$$;

CREATE OR REPLACE FUNCTION public.storefront_get_public_offers()
RETURNS JSONB
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id', pr.id,
    'name', pr.name,
    'promo_type', pr.promo_type,
    'discount_type', pr.discount_type,
    'discount_value', pr.discount_value,
    'min_order_paise', pr.min_order_paise,
    'max_discount_paise', pr.max_discount_paise,
    'starts_at', pr.starts_at,
    'ends_at', pr.ends_at,
    'scopes', COALESCE((
      SELECT jsonb_agg(jsonb_build_object('scope_type', ps.scope_type, 'target_id', ps.target_id))
      FROM public.promotion_scopes ps WHERE ps.promotion_id = pr.id
    ), '[]'::jsonb)
  ) ORDER BY pr.starts_at DESC), '[]'::jsonb)
  FROM public.promotions pr
  WHERE pr.is_active = TRUE
    AND pr.promo_type IN ('flash_sale', 'seasonal', 'bundle')
    AND pr.starts_at <= NOW()
    AND (pr.ends_at IS NULL OR pr.ends_at > NOW());
$$;

-- ============================================================================
-- SECTION 7: TRUSTED SERVER QUOTE, CHECKOUT & MANUAL UPI SUBMISSION RPCs
-- ============================================================================
CREATE OR REPLACE FUNCTION public.storefront_quote_checkout(p_payload JSONB)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_diag JSONB;
  v_gst RECORD;
  v_ship RECORD;
  v_ret RECORD;
  v_comm RECORD;
  v_checkout_mode TEXT := CASE WHEN LOWER(COALESCE(p_payload ->> 'checkout_mode', 'retail')) = 'wholesale' THEN 'wholesale' ELSE 'retail' END;
  v_pincode TEXT := trim(COALESCE(p_payload ->> 'pincode', ''));
  v_state TEXT := trim(COALESCE(p_payload ->> 'state', ''));
  v_coupon_code TEXT := NULLIF(UPPER(trim(COALESCE(p_payload ->> 'coupon_code', ''))), '');
  v_b2b BOOLEAN := public.app_is_approved_b2b();
  v_pin RECORD;
  v_promo RECORD;
  v_applied_coupon_code TEXT := NULL;
  v_applied_promo_id UUID := NULL;
  v_origin_state TEXT;
  v_is_intra BOOLEAN;
  v_is_gst_registered BOOLEAN := FALSE;
  v_tax_inclusive BOOLEAN := TRUE;
  v_demo_mode BOOLEAN := TRUE;
  v_cod_enabled BOOLEAN := TRUE;
  v_upi_enabled BOOLEAN := TRUE;
  v_live_rp BOOLEAN := FALSE;
  v_eta_min INTEGER;
  v_eta_max INTEGER;
  v_return_days INTEGER := 7;
  v_mrp_total BIGINT := 0;
  v_subtotal BIGINT := 0;
  v_wholesale_savings BIGINT := 0;
  v_discount BIGINT := 0;
  v_shipping BIGINT := 0;
  v_grand BIGINT := 0;
  v_item JSONB;
  v_var RECORD;
  v_avail INTEGER;
  v_qty INTEGER;
  v_max_per_line INTEGER := CASE WHEN LOWER(COALESCE(p_payload ->> 'checkout_mode', 'retail')) = 'wholesale' THEN 500 ELSE 50 END;
  v_total_qty INTEGER := 0;
  v_tier_qty INTEGER;
  v_prod_qty_map JSONB := '{}'::jsonb;
  v_unit_price BIGINT;
  v_tier RECORD;
  v_rate_bps INTEGER;
  v_line_gross BIGINT;
  v_lines JSONB := '[]'::jsonb;
  v_fixed_ship BIGINT := 0;
  v_free_thresh BIGINT := NULL;
  v_net_merchandise BIGINT := 0;
  v_free_remaining BIGINT := NULL;
  v_apply_wholesale BOOLEAN := FALSE;
BEGIN
  PERFORM public.storefront_release_expired_reservations();

  v_diag := public.app_inspect_checkout_settings();
  IF NOT COALESCE((v_diag ->> 'ready')::boolean, FALSE) THEN
    RETURN jsonb_build_object(
      'ready', FALSE,
      'blocker_title', 'Checkout Paused — Store Settings Unconfirmed',
      'blocker', COALESCE(
        (SELECT string_agg(val, ' ') FROM jsonb_array_elements_text(v_diag -> 'missing_details') AS val),
        'Checkout is paused until the Store Owner confirms GST & Shipping configuration in Admin Settings.'
      ),
      'gst_confirmed', COALESCE((v_diag ->> 'gst_confirmed')::boolean, FALSE),
      'shipping_confirmed', COALESCE((v_diag ->> 'shipping_confirmed')::boolean, FALSE),
      'return_policy_confirmed', COALESCE((v_diag ->> 'return_policy_confirmed')::boolean, FALSE),
      'missing_configs', v_diag -> 'missing_configs',
      'missing_details', v_diag -> 'missing_details'
    );
  END IF;

  SELECT * INTO v_gst FROM public.settings WHERE key = 'gst_config';
  SELECT * INTO v_ship FROM public.settings WHERE key = 'shipping_config';
  SELECT * INTO v_ret FROM public.settings WHERE key = 'return_policy';
  SELECT * INTO v_comm FROM public.settings WHERE key = 'commercial_rules';
  IF v_comm.key IS NOT NULL AND COALESCE(v_comm.is_configured, FALSE) THEN
    v_b2b := v_b2b AND COALESCE((v_comm.value_json ->> 'b2b_enabled')::boolean, FALSE);
  END IF;

  v_apply_wholesale := (v_checkout_mode = 'wholesale') OR (v_b2b AND v_checkout_mode <> 'retail');

  IF p_payload -> 'items' IS NULL OR jsonb_array_length(p_payload -> 'items') = 0 THEN
    RAISE EXCEPTION 'Cart is empty';
  END IF;

  IF v_pincode !~ '^[1-9][0-9]{5}

  -- First pass: compute per-product aggregated quantities and total order units
  FOR v_item IN SELECT value FROM jsonb_array_elements(p_payload -> 'items')
  LOOP
    v_qty := COALESCE((v_item ->> 'qty')::integer, 0);
    IF v_qty <= 0 OR v_qty > v_max_per_line THEN
      RAISE EXCEPTION 'Invalid item quantity % (max % per variant)', v_qty, v_max_per_line;
    END IF;
    v_total_qty := v_total_qty + v_qty;

    SELECT p.id AS product_id INTO v_var
    FROM public.variants v
    JOIN public.products p ON p.id = v.product_id
    WHERE v.id = (v_item ->> 'variant_id')::uuid AND v.is_active = TRUE AND p.listing_status = 'published';

    IF FOUND THEN
      v_prod_qty_map := jsonb_set(
        v_prod_qty_map,
        ARRAY[v_var.product_id::text],
        to_jsonb(COALESCE((v_prod_qty_map ->> v_var.product_id::text)::integer, 0) + v_qty),
        TRUE
      );
    END IF;
  END LOOP;

  IF v_checkout_mode = 'wholesale' AND v_total_qty < 20 THEN
    RAISE EXCEPTION 'Wholesale Business checkout requires a minimum total quantity of 20 units (currently % unit(s)).', v_total_qty;
  END IF;

  v_origin_state := COALESCE(NULLIF(trim(v_gst.value_json ->> 'origin_state'), ''), NULLIF(v_pin.state, ''), NULLIF(v_state, ''), 'Karnataka');
  v_is_intra := LOWER(COALESCE(NULLIF(v_state, ''), NULLIF(v_pin.state, ''), v_origin_state)) = LOWER(v_origin_state);
  v_is_gst_registered := COALESCE((v_gst.value_json ->> 'is_gst_registered')::boolean, FALSE);
  v_tax_inclusive := COALESCE((v_gst.value_json ->> 'tax_inclusive')::boolean, TRUE);
  v_demo_mode := COALESCE((v_gst.value_json ->> 'demo_mode')::boolean, COALESCE((v_ship.value_json ->> 'demo_mode')::boolean, TRUE));
  v_cod_enabled := COALESCE((v_ship.value_json ->> 'cod_enabled')::boolean, TRUE);
  v_upi_enabled := COALESCE((v_ship.value_json ->> 'manual_upi_enabled')::boolean, TRUE);
  v_live_rp := COALESCE((v_ship.value_json ->> 'live_razorpay_enabled')::boolean, FALSE);
  v_eta_min := COALESCE((v_ship.value_json ->> 'eta_min_days')::integer, v_pin.eta_min_days, 3);
  v_eta_max := COALESCE((v_ship.value_json ->> 'eta_max_days')::integer, v_pin.eta_max_days, 7);
  IF v_ret.key IS NOT NULL THEN
    v_return_days := COALESCE((v_ret.value_json ->> 'window_days')::integer, 7);
  END IF;

  FOR v_item IN SELECT value FROM jsonb_array_elements(p_payload -> 'items') ORDER BY value ->> 'variant_id'
  LOOP
    v_qty := COALESCE((v_item ->> 'qty')::integer, 0);

    SELECT v.*, p.title AS product_title, p.seller_id, p.tax_class_id, COALESCE(tc.hsn_code, '6404') AS hsn_code
    INTO v_var
    FROM public.variants v
    JOIN public.products p ON p.id = v.product_id
    LEFT JOIN public.tax_classes tc ON tc.id = p.tax_class_id
    WHERE v.id = (v_item ->> 'variant_id')::uuid AND v.is_active = TRUE AND p.listing_status = 'published';

    IF NOT FOUND THEN
      RAISE EXCEPTION 'Selected product variant is unavailable';
    END IF;

    SELECT GREATEST(0, COALESCE(SUM(on_hand_qty - reserved_qty), 0))::int
    INTO v_avail FROM public.inventory_balances WHERE variant_id = v_var.id;

    IF v_avail < v_qty THEN
      RAISE EXCEPTION 'Only % unit(s) available for SKU %', v_avail, v_var.sku;
    END IF;

    v_unit_price := v_var.selling_price_paise;
    IF v_apply_wholesale THEN
      v_tier_qty := GREATEST(v_qty, COALESCE((v_prod_qty_map ->> v_var.product_id::text)::integer, v_qty));
      SELECT * INTO v_tier
      FROM public.price_tiers pt
      WHERE pt.product_id = v_var.product_id
        AND (pt.variant_id IS NULL OR pt.variant_id = v_var.id)
        AND pt.is_active = TRUE
        AND pt.min_qty <= v_tier_qty
        AND (pt.max_qty IS NULL OR pt.max_qty >= v_tier_qty)
        AND pt.effective_from <= NOW()
        AND (pt.effective_to IS NULL OR pt.effective_to > NOW())
      ORDER BY (pt.variant_id IS NOT NULL) DESC, pt.min_qty DESC
      LIMIT 1;
      IF FOUND THEN
        IF v_tier.unit_price_paise IS NOT NULL THEN
          v_unit_price := LEAST(v_var.selling_price_paise, v_tier.unit_price_paise);
        ELSIF v_tier.discount_bps IS NOT NULL THEN
          v_unit_price := v_var.selling_price_paise - ROUND((v_var.selling_price_paise::numeric * v_tier.discount_bps) / 10000)::bigint;
        END IF;
      END IF;
    END IF;

    v_wholesale_savings := v_wholesale_savings + GREATEST(0, (v_var.selling_price_paise - v_unit_price) * v_qty);

    IF v_is_gst_registered THEN
      SELECT tr.rate_bps INTO v_rate_bps
      FROM public.tax_rates tr
      WHERE tr.tax_class_id = v_var.tax_class_id
        AND tr.is_active = TRUE
        AND tr.effective_from <= CURRENT_DATE
        AND (tr.effective_to IS NULL OR tr.effective_to >= CURRENT_DATE)
      ORDER BY tr.effective_from DESC
      LIMIT 1;
      v_rate_bps := COALESCE(v_rate_bps, 0);
    ELSE
      v_rate_bps := 0;
    END IF;

    v_line_gross := v_unit_price * v_qty;
    v_mrp_total := v_mrp_total + (v_var.mrp_paise * v_qty);
    v_subtotal := v_subtotal + v_line_gross;

    v_lines := v_lines || jsonb_build_object(
      'variant_id', v_var.id,
      'product_id', v_var.product_id,
      'seller_id', v_var.seller_id,
      'sku', v_var.sku,
      'product_title', v_var.product_title,
      'variant_label', COALESCE(v_var.size_label || ' / ', '') || v_var.color_name,
      'hsn_code', v_var.hsn_code,
      'qty', v_qty,
      'mrp_paise', v_var.mrp_paise,
      'unit_price_paise', v_unit_price,
      'line_gross_paise', v_line_gross,
      'tax_rate_bps', v_rate_bps
    );
  END LOOP;

  -- Validate coupon server-side
  IF v_coupon_code IS NOT NULL THEN
    SELECT * INTO v_promo
    FROM public.promotions
    WHERE UPPER(code) = v_coupon_code
      AND is_active = TRUE
      AND starts_at <= NOW()
      AND (ends_at IS NULL OR ends_at > NOW())
    LIMIT 1;

    IF NOT FOUND THEN
      RAISE EXCEPTION 'Coupon code "%" is invalid or expired', v_coupon_code;
    END IF;
    IF v_promo.usage_limit IS NOT NULL AND v_promo.used_count >= v_promo.usage_limit THEN
      RAISE EXCEPTION 'Coupon usage limit reached';
    END IF;
    IF v_checkout_mode = 'wholesale' AND NOT v_promo.b2b_eligible THEN
      RAISE EXCEPTION 'Coupon is not eligible on Wholesale Business orders';
    END IF;
    IF v_subtotal < v_promo.min_order_paise THEN
      RAISE EXCEPTION 'Minimum order of % paise required for this coupon', v_promo.min_order_paise;
    END IF;

    IF v_promo.discount_type = 'fixed_paise' THEN
      v_discount := LEAST(v_subtotal, v_promo.discount_value);
    ELSE
      v_discount := ROUND((v_subtotal::numeric * v_promo.discount_value) / 10000)::bigint;
      IF v_promo.max_discount_paise IS NOT NULL THEN
        v_discount := LEAST(v_discount, v_promo.max_discount_paise);
      END IF;
    END IF;
    v_applied_promo_id := v_promo.id;
    v_applied_coupon_code := v_promo.code;
  END IF;

  -- Compute GST across discounted lines deterministically
  DECLARE
    v_ln JSONB;
    v_net BIGINT;
    v_disc_share BIGINT;
    v_rem_disc BIGINT := v_discount;
    v_idx INTEGER := 0;
    v_cnt INTEGER := jsonb_array_length(v_lines);
    v_taxable BIGINT;
    v_ltax BIGINT;
    v_tax_total BIGINT := 0;
    v_cgst BIGINT := 0;
    v_sgst BIGINT := 0;
    v_igst BIGINT := 0;
    v_lcgst BIGINT;
    v_lsgst BIGINT;
    v_ligst BIGINT;
    v_enriched JSONB := '[]'::jsonb;
  BEGIN
    FOR v_ln IN SELECT value FROM jsonb_array_elements(v_lines)
    LOOP
      v_idx := v_idx + 1;
      v_line_gross := (v_ln ->> 'line_gross_paise')::bigint;
      IF v_idx = v_cnt THEN
        v_disc_share := LEAST(v_line_gross, v_rem_disc);
      ELSE
        v_disc_share := CASE WHEN v_subtotal > 0 THEN LEAST(v_line_gross, ROUND((v_discount::numeric * v_line_gross) / v_subtotal)::bigint) ELSE 0 END;
      END IF;
      v_rem_disc := GREATEST(0, v_rem_disc - v_disc_share);
      v_net := GREATEST(0, v_line_gross - v_disc_share);
      v_rate_bps := (v_ln ->> 'tax_rate_bps')::integer;

      IF NOT v_is_gst_registered OR v_rate_bps = 0 THEN
        v_taxable := v_net;
        v_ltax := 0;
      ELSIF v_tax_inclusive THEN
        v_taxable := ROUND((v_net::numeric * 10000) / (10000 + v_rate_bps))::bigint;
        v_ltax := v_net - v_taxable;
      ELSE
        v_taxable := v_net;
        v_ltax := ROUND((v_taxable::numeric * v_rate_bps) / 10000)::bigint;
      END IF;

      IF v_is_intra THEN
        v_lsgst := v_ltax / 2;
        v_lcgst := v_ltax - v_lsgst;
        v_ligst := 0;
      ELSE
        v_lcgst := 0;
        v_lsgst := 0;
        v_ligst := v_ltax;
      END IF;

      v_cgst := v_cgst + v_lcgst;
      v_sgst := v_sgst + v_lsgst;
      v_igst := v_igst + v_ligst;
      v_tax_total := v_tax_total + v_ltax;

      v_enriched := v_enriched || (v_ln || jsonb_build_object(
        'discount_paise', v_disc_share,
        'taxable_paise', v_taxable,
        'tax_paise', v_ltax,
        'cgst_paise', v_lcgst,
        'sgst_paise', v_lsgst,
        'igst_paise', v_ligst,
        'line_total_paise', CASE WHEN v_tax_inclusive OR NOT v_is_gst_registered THEN v_net ELSE v_net + v_ltax END
      ));
    END LOOP;
    v_lines := v_enriched;

    v_fixed_ship := GREATEST(0, COALESCE((v_ship.value_json ->> 'fixed_fee_paise')::bigint, 0));
    v_free_thresh := NULLIF(v_ship.value_json ->> 'free_threshold_paise', '')::bigint;
    v_net_merchandise := GREATEST(0, v_subtotal - v_discount);
    IF v_free_thresh IS NOT NULL AND v_net_merchandise >= v_free_thresh THEN
      v_shipping := 0;
      v_free_remaining := 0;
    ELSE
      v_shipping := v_fixed_ship;
      IF v_free_thresh IS NOT NULL THEN
        v_free_remaining := GREATEST(0, v_free_thresh - v_net_merchandise);
      END IF;
    END IF;

    IF v_tax_inclusive OR NOT v_is_gst_registered THEN
      v_grand := GREATEST(0, v_net_merchandise + v_shipping);
    ELSE
      v_grand := GREATEST(0, v_net_merchandise + v_tax_total + v_shipping);
    END IF;

    RETURN jsonb_build_object(
      'ready', TRUE,
      'quoted_at', NOW(),
      'expires_at', NOW() + INTERVAL '15 minutes',
      'checkout_mode', v_checkout_mode,
      'pricing_mode', CASE WHEN v_checkout_mode = 'wholesale' OR v_apply_wholesale THEN 'b2b' ELSE 'retail' END,
      'total_qty', v_total_qty,
      'wholesale_savings_paise', v_wholesale_savings,
      'currency', UPPER(COALESCE(v_gst.value_json ->> 'currency', 'INR')),
      'country', COALESCE(v_gst.value_json ->> 'country', 'India'),
      'origin_state', v_origin_state,
      'is_gst_registered', v_is_gst_registered,
      'demo_mode', v_demo_mode,
      'is_intra_state', v_is_intra,
      'tax_inclusive', v_tax_inclusive,
      'place_of_supply_city', COALESCE(NULLIF(v_pin.city, ''), NULLIF(trim(COALESCE(p_payload -> 'shipping_address' ->> 'city', '')), ''), ''),
      'place_of_supply_state', COALESCE(NULLIF(v_pin.state, ''), NULLIF(v_state, ''), v_origin_state),
      'shipping_type', COALESCE(v_ship.value_json ->> 'shipping_type', 'fixed'),
      'fixed_fee_paise', v_fixed_ship,
      'free_threshold_paise', v_free_thresh,
      'free_shipping_remaining_paise', v_free_remaining,
      'cod_enabled', v_cod_enabled,
      'cod_available', (COALESCE(v_pin.cod_available, TRUE) AND v_cod_enabled),
      'manual_upi_enabled', v_upi_enabled,
      'live_razorpay_enabled', v_live_rp,
      'eta_min_days', v_eta_min,
      'eta_max_days', v_eta_max,
      'return_window_days', v_return_days,
      'mrp_total_paise', v_mrp_total,
      'subtotal_paise', v_subtotal,
      'discount_paise', v_discount,
      'shipping_paise', v_shipping,
      'tax_paise', v_tax_total,
      'cgst_paise', v_cgst,
      'sgst_paise', v_sgst,
      'igst_paise', v_igst,
      'total_paise', v_grand,
      'coupon_code', v_applied_coupon_code,
      'promotion_id', v_applied_promo_id,
      'lines', v_lines
    );
  END;
END;
$$;

CREATE OR REPLACE FUNCTION public.storefront_place_order(p_payload JSONB)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, extensions
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_idemp TEXT := NULLIF(trim(COALESCE(p_payload ->> 'idempotency_key', '')), '');
  v_checkout_mode TEXT := CASE WHEN LOWER(COALESCE(p_payload ->> 'checkout_mode', 'retail')) = 'wholesale' THEN 'wholesale' ELSE 'retail' END;
  v_existing RECORD;
  v_quote JSONB;
  v_gst RECORD;
  v_method TEXT := COALESCE(p_payload ->> 'payment_method', '');
  v_email TEXT := LOWER(trim(COALESCE(p_payload -> 'contact' ->> 'email', '')));
  v_phone TEXT := trim(COALESCE(p_payload -> 'contact' ->> 'phone', p_payload -> 'shipping_address' ->> 'phone', ''));
  v_full_name TEXT := trim(COALESCE(p_payload -> 'contact' ->> 'full_name', p_payload -> 'shipping_address' ->> 'recipient_name', ''));
  v_billing_gstin TEXT := CASE WHEN LOWER(COALESCE(p_payload ->> 'checkout_mode', 'retail')) = 'wholesale'
    THEN NULLIF(UPPER(trim(COALESCE(p_payload ->> 'billing_gstin', ''))), '')
    ELSE NULL END;
  v_customer_id UUID;
  v_raw_token TEXT := NULL;
  v_token_hash TEXT := NULL;
  v_order_id UUID;
  v_order_number TEXT;
  v_payment_id UUID;
  v_res_exp TIMESTAMPTZ := NULL;
  v_ln JSONB;
  v_qty_needed INTEGER;
  v_bal RECORD;
  v_take INTEGER;
  v_inv_number TEXT;
  v_inv_id UUID;
  v_fg_id UUID;
  v_oi_id UUID;
  v_cost_basis BIGINT;
  v_issuer_name TEXT;
  v_inv_prefix TEXT;
  v_is_demo BOOLEAN := TRUE;
BEGIN
  IF v_idemp IS NOT NULL THEN
    SELECT id, order_number, order_status, payment_status, total_paise, reservation_expires_at
    INTO v_existing
    FROM public.orders WHERE idempotency_key = v_idemp;
    IF FOUND THEN
      RETURN jsonb_build_object(
        'duplicate', TRUE,
        'order_id', v_existing.id,
        'order_number', v_existing.order_number,
        'order_status', v_existing.order_status,
        'payment_status', v_existing.payment_status,
        'total_paise', v_existing.total_paise,
        'reservation_expires_at', v_existing.reservation_expires_at
      );
    END IF;
  END IF;

  IF v_method NOT IN ('cod', 'razorpay_manual_upi') THEN
    RAISE EXCEPTION 'Unsupported payment method %', v_method;
  END IF;

  v_quote := public.storefront_quote_checkout(jsonb_build_object(
    'checkout_mode', v_checkout_mode,
    'items', p_payload -> 'items',
    'pincode', p_payload -> 'shipping_address' ->> 'pincode',
    'state', p_payload -> 'shipping_address' ->> 'state',
    'coupon_code', p_payload ->> 'coupon_code'
  ));

  IF NOT COALESCE((v_quote ->> 'ready')::boolean, FALSE) THEN
    RAISE EXCEPTION '%', COALESCE(v_quote ->> 'blocker', 'Checkout configuration incomplete');
  END IF;

  IF v_method = 'cod' AND NOT COALESCE((v_quote ->> 'cod_available')::boolean, FALSE) THEN
    RAISE EXCEPTION 'Cash on Delivery is unavailable for PIN code % or disabled in store settings', p_payload -> 'shipping_address' ->> 'pincode';
  END IF;

  IF v_method = 'razorpay_manual_upi' AND NOT COALESCE((v_quote ->> 'manual_upi_enabled')::boolean, TRUE) THEN
    RAISE EXCEPTION 'Manual UPI checkout is currently disabled in Store Settings';
  END IF;

  IF trim(COALESCE(p_payload -> 'shipping_address' ->> 'line1', '')) = ''
     OR trim(COALESCE(p_payload -> 'shipping_address' ->> 'city', '')) = ''
     OR trim(COALESCE(p_payload -> 'shipping_address' ->> 'state', '')) = ''
     OR trim(COALESCE(p_payload -> 'shipping_address' ->> 'recipient_name', '')) = ''
     OR v_phone = '' THEN
    RAISE EXCEPTION 'Complete recipient name, phone, address line, city, and state are required';
  END IF;

  SELECT * INTO v_gst FROM public.settings WHERE key = 'gst_config';
  v_is_demo := COALESCE((v_quote ->> 'demo_mode')::boolean, TRUE);
  v_inv_prefix := COALESCE(NULLIF(v_gst.value_json ->> 'invoice_prefix', ''), CASE WHEN v_is_demo THEN 'INV-DEMO' ELSE 'INV' END);
  IF COALESCE((v_gst.value_json ->> 'is_gst_registered')::boolean, FALSE) THEN
    v_issuer_name := 'SEEKIN (GSTIN ' || COALESCE(NULLIF(v_gst.value_json ->> 'gstin', ''), 'UNVERIFIED') || CASE WHEN v_is_demo THEN ' • DEMO' ELSE '' END || ')';
  ELSE
    v_issuer_name := 'SEEKIN (Unregistered Business' || CASE WHEN v_is_demo THEN ' • DEMO Supply Receipt' ELSE ' • Supply Receipt' END || ')';
  END IF;

  IF v_uid IS NOT NULL THEN
    v_customer_id := public.storefront_ensure_customer_profile();
  ELSE
    IF v_email = '' OR position('@' IN v_email) = 0 THEN
      RAISE EXCEPTION 'Valid contact email is required for guest checkout';
    END IF;
    SELECT id INTO v_customer_id FROM public.customers WHERE LOWER(email) = v_email LIMIT 1;
    IF NOT FOUND THEN
      INSERT INTO public.customers (email, phone, full_name, customer_type, marketing_consent, status)
      VALUES (
        v_email,
        v_phone,
        COALESCE(NULLIF(v_full_name, ''), 'Guest Shopper'),
        CASE WHEN v_checkout_mode = 'wholesale' THEN 'b2b' ELSE 'guest' END,
        COALESCE((p_payload ->> 'marketing_consent')::boolean, FALSE),
        'active'
      )
      RETURNING id INTO v_customer_id;
    END IF;
    v_raw_token := encode(extensions.gen_random_bytes(24), 'hex');
    v_token_hash := encode(extensions.digest(convert_to(v_raw_token, 'UTF8'), 'sha256'), 'hex');
  END IF;

  v_order_number := 'SKN-' || to_char(NOW(), 'YYYYMMDD') || '-' || LPAD((floor(random() * 90000) + 10000)::text, 5, '0');
  IF v_method = 'razorpay_manual_upi' THEN
    v_res_exp := NOW() + INTERVAL '30 minutes';
  END IF;

  INSERT INTO public.orders (
    order_number, idempotency_key, customer_id, channel, pricing_mode,
    order_status, payment_status, fulfilment_status, place_of_supply_state,
    is_intra_state, tax_inclusive, subtotal_paise, discount_paise, shipping_paise,
    tax_paise, total_paise, coupon_code, billing_gstin, is_demo_order,
    guest_access_token_hash, reservation_expires_at, notes
  )
  VALUES (
    v_order_number, v_idemp, v_customer_id,
    CASE WHEN v_checkout_mode = 'wholesale' OR (v_quote ->> 'pricing_mode') = 'b2b' THEN 'b2b' ELSE 'website' END,
    v_quote ->> 'pricing_mode',
    CASE WHEN v_method = 'cod' THEN 'confirmed' ELSE 'pending_payment' END,
    CASE WHEN v_method = 'cod' THEN 'cod_pending' ELSE 'pending' END,
    'unfulfilled',
    v_quote ->> 'place_of_supply_state',
    (v_quote ->> 'is_intra_state')::boolean,
    (v_quote ->> 'tax_inclusive')::boolean,
    (v_quote ->> 'subtotal_paise')::bigint,
    (v_quote ->> 'discount_paise')::bigint,
    (v_quote ->> 'shipping_paise')::bigint,
    (v_quote ->> 'tax_paise')::bigint,
    (v_quote ->> 'total_paise')::bigint,
    v_quote ->> 'coupon_code',
    v_billing_gstin,
    v_is_demo,
    v_token_hash,
    v_res_exp,
    NULLIF(trim(COALESCE(p_payload ->> 'notes', '')), '')
  )
  RETURNING id INTO v_order_id;

  INSERT INTO public.order_addresses (order_id, address_type, recipient_name, phone, line1, line2, city, state, pincode)
  VALUES (
    v_order_id, 'shipping',
    trim(p_payload -> 'shipping_address' ->> 'recipient_name'),
    v_phone,
    trim(p_payload -> 'shipping_address' ->> 'line1'),
    NULLIF(trim(COALESCE(p_payload -> 'shipping_address' ->> 'line2', '')), ''),
    trim(p_payload -> 'shipping_address' ->> 'city'),
    trim(p_payload -> 'shipping_address' ->> 'state'),
    trim(p_payload -> 'shipping_address' ->> 'pincode')
  );

  FOR v_ln IN SELECT value FROM jsonb_array_elements(v_quote -> 'lines') ORDER BY value ->> 'variant_id'
  LOOP
    v_qty_needed := (v_ln ->> 'qty')::integer;
    v_cost_basis := NULL;

    FOR v_bal IN
      SELECT id, location_id, on_hand_qty, reserved_qty, avg_cost_paise
      FROM public.inventory_balances
      WHERE variant_id = (v_ln ->> 'variant_id')::uuid AND (on_hand_qty - reserved_qty) > 0
      ORDER BY location_id
      FOR UPDATE
    LOOP
      EXIT WHEN v_qty_needed <= 0;
      v_take := LEAST(v_qty_needed, v_bal.on_hand_qty - v_bal.reserved_qty);
      IF v_cost_basis IS NULL THEN
        v_cost_basis := v_bal.avg_cost_paise;
      END IF;

      IF v_method = 'cod' THEN
        UPDATE public.inventory_balances
        SET on_hand_qty = on_hand_qty - v_take, updated_at = NOW()
        WHERE id = v_bal.id;

        INSERT INTO public.inventory_movements (
          variant_id, location_id, movement_type, qty_delta, unit_cost_paise,
          reference_type, reference_id, reason
        )
        VALUES (
          (v_ln ->> 'variant_id')::uuid, v_bal.location_id, 'sale', -v_take, v_bal.avg_cost_paise,
          'order', v_order_id::text, 'Storefront COD order ' || v_order_number
        );
      ELSE
        UPDATE public.inventory_balances
        SET reserved_qty = reserved_qty + v_take, updated_at = NOW()
        WHERE id = v_bal.id;

        INSERT INTO public.reservations (variant_id, location_id, reference_key, qty, status, expires_at)
        VALUES ((v_ln ->> 'variant_id')::uuid, v_bal.location_id, v_order_id::text, v_take, 'active', v_res_exp);
      END IF;

      v_qty_needed := v_qty_needed - v_take;
    END LOOP;

    IF v_qty_needed > 0 THEN
      RAISE EXCEPTION 'Insufficient concurrent stock for SKU %', v_ln ->> 'sku';
    END IF;

    IF v_cost_basis IS NULL THEN
      SELECT cost_paise INTO v_cost_basis FROM public.variants WHERE id = (v_ln ->> 'variant_id')::uuid;
    END IF;

    INSERT INTO public.fulfilment_groups (order_id, seller_id, ownership_mode, status)
    VALUES (
      v_order_id,
      NULLIF(v_ln ->> 'seller_id', '')::uuid,
      CASE WHEN NULLIF(v_ln ->> 'seller_id', '') IS NOT NULL THEN 'seller_listed' ELSE 'own_brand' END,
      'unfulfilled'
    )
    RETURNING id INTO v_fg_id;

    INSERT INTO public.order_items (
      order_id, fulfilment_group_id, product_id, variant_id, seller_id,
      sku_snapshot, product_title_snapshot, variant_label_snapshot, hsn_snapshot,
      qty, mrp_paise, unit_price_paise, discount_paise, cost_basis_paise, taxable_paise, tax_rate_bps,
      cgst_paise, sgst_paise, igst_paise, line_total_paise
    )
    VALUES (
      v_order_id, v_fg_id, (v_ln ->> 'product_id')::uuid, (v_ln ->> 'variant_id')::uuid,
      NULLIF(v_ln ->> 'seller_id', '')::uuid,
      v_ln ->> 'sku', v_ln ->> 'product_title', v_ln ->> 'variant_label', v_ln ->> 'hsn_code',
      (v_ln ->> 'qty')::integer, (v_ln ->> 'mrp_paise')::bigint, (v_ln ->> 'unit_price_paise')::bigint,
      (v_ln ->> 'discount_paise')::bigint, v_cost_basis, (v_ln ->> 'taxable_paise')::bigint, (v_ln ->> 'tax_rate_bps')::integer,
      (v_ln ->> 'cgst_paise')::bigint, (v_ln ->> 'sgst_paise')::bigint, (v_ln ->> 'igst_paise')::bigint,
      (v_ln ->> 'line_total_paise')::bigint
    )
    RETURNING id INTO v_oi_id;
  END LOOP;

  IF NULLIF(v_quote ->> 'promotion_id', '') IS NOT NULL THEN
    INSERT INTO public.coupon_redemptions (promotion_id, order_id, customer_id, discount_paise)
    VALUES ((v_quote ->> 'promotion_id')::uuid, v_order_id, v_customer_id, (v_quote ->> 'discount_paise')::bigint);

    UPDATE public.promotions
    SET used_count = used_count + 1, updated_at = NOW()
    WHERE id = (v_quote ->> 'promotion_id')::uuid;
  END IF;

  INSERT INTO public.payment_records (order_id, method, amount_paise, status, is_demo)
  VALUES (
    v_order_id,
    v_method,
    (v_quote ->> 'total_paise')::bigint,
    CASE WHEN v_method = 'cod' THEN 'cod_pending' ELSE 'pending' END,
    v_is_demo
  )
  RETURNING id INTO v_payment_id;

  IF v_method = 'cod' THEN
    v_inv_number := v_inv_prefix || '-' || to_char(NOW(), 'YYYY') || '-' || nextval('public.demo_invoice_seq')::text;
    INSERT INTO public.invoices (
      invoice_number, order_id, issuer_name, customer_gstin, place_of_supply_state,
      subtotal_paise, tax_paise, total_paise, is_demo_invoice
    )
    VALUES (
      v_inv_number, v_order_id, v_issuer_name, v_billing_gstin,
      v_quote ->> 'place_of_supply_state',
      GREATEST(0, (v_quote ->> 'subtotal_paise')::bigint - (v_quote ->> 'discount_paise')::bigint - CASE WHEN (v_quote ->> 'tax_inclusive')::boolean AND (v_quote ->> 'is_gst_registered')::boolean THEN (v_quote ->> 'tax_paise')::bigint ELSE 0 END),
      (v_quote ->> 'tax_paise')::bigint,
      (v_quote ->> 'total_paise')::bigint,
      v_is_demo
    )
    RETURNING id INTO v_inv_id;

    INSERT INTO public.invoice_items (
      invoice_id, order_item_id, sku_snapshot, description_snapshot, hsn_snapshot,
      qty, taxable_paise, cgst_paise, sgst_paise, igst_paise, line_total_paise
    )
    SELECT v_inv_id, oi.id, oi.sku_snapshot, oi.product_title_snapshot || ' — ' || oi.variant_label_snapshot,
           oi.hsn_snapshot, oi.qty, oi.taxable_paise, oi.cgst_paise, oi.sgst_paise, oi.igst_paise, oi.line_total_paise
    FROM public.order_items oi WHERE oi.order_id = v_order_id;
  END IF;

  INSERT INTO public.order_status_history (order_id, from_status, to_status, note)
  VALUES (
    v_order_id, NULL,
    CASE WHEN v_method = 'cod' THEN 'confirmed' ELSE 'pending_payment' END,
    CASE WHEN v_method = 'cod' THEN 'Storefront COD order placed' ELSE 'Awaiting manual UPI payment reference' END
  );

  INSERT INTO public.notifications (category, title, message, entity_type, entity_id, dedupe_key, channel, delivery_status)
  VALUES (
    'order',
    'New ' || CASE WHEN v_checkout_mode = 'wholesale' THEN 'Wholesale ' ELSE 'Storefront ' END || 'Order ' || v_order_number,
    'Method: ' || v_method || ' • Total paise: ' || (v_quote ->> 'total_paise'),
    'orders', v_order_id::text, 'sf-order-' || v_order_id::text, 'in_app', 'unread'
  ) ON CONFLICT (dedupe_key) DO NOTHING;

  IF v_uid IS NOT NULL AND COALESCE((p_payload ->> 'clear_cart')::boolean, TRUE) THEN
    DELETE FROM public.cart_items WHERE cart_id IN (SELECT id FROM public.carts WHERE customer_id = v_customer_id);
  END IF;

  RETURN jsonb_build_object(
    'duplicate', FALSE,
    'order_id', v_order_id,
    'order_number', v_order_number,
    'order_status', CASE WHEN v_method = 'cod' THEN 'confirmed' ELSE 'pending_payment' END,
    'payment_status', CASE WHEN v_method = 'cod' THEN 'cod_pending' ELSE 'pending' END,
    'payment_record_id', v_payment_id,
    'total_paise', (v_quote ->> 'total_paise')::bigint,
    'reservation_expires_at', v_res_exp,
    'guest_access_token', v_raw_token
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.storefront_submit_manual_upi_proof(p_payload JSONB)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, extensions
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_order_id UUID := NULLIF(p_payload ->> 'order_id', '')::uuid;
  v_token TEXT := NULLIF(trim(COALESCE(p_payload ->> 'guest_access_token', '')), '');
  v_raw_utr TEXT := trim(COALESCE(p_payload ->> 'submitted_utr', ''));
  v_norm_utr TEXT := UPPER(regexp_replace(v_raw_utr, '[^A-Za-z0-9]', '', 'g'));
  v_evidence TEXT := NULLIF(trim(COALESCE(p_payload ->> 'evidence_storage_path', '')), '');
  v_mode TEXT := COALESCE(NULLIF(p_payload ->> 'mode', ''), 'demo_simulated');
  v_order RECORD;
  v_pay RECORD;
  v_attempt INTEGER;
  v_sub_id UUID;
BEGIN
  PERFORM public.storefront_release_expired_reservations();

  IF v_order_id IS NULL THEN
    RAISE EXCEPTION 'Order ID is required';
  END IF;

  SELECT o.*, c.profile_id AS owner_profile_id
  INTO v_order
  FROM public.orders o
  LEFT JOIN public.customers c ON c.id = o.customer_id
  WHERE o.id = v_order_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Order not found';
  END IF;

  IF NOT (
    (v_uid IS NOT NULL AND v_order.owner_profile_id = v_uid)
    OR (v_token IS NOT NULL AND v_order.guest_access_token_hash = encode(extensions.digest(convert_to(v_token, 'UTF8'), 'sha256'), 'hex'))
  ) THEN
    RAISE EXCEPTION 'Forbidden: order does not belong to current customer or token';
  END IF;

  IF v_order.order_status <> 'pending_payment' THEN
    RAISE EXCEPTION 'Order % is not awaiting manual payment submission (status: %)', v_order.order_number, v_order.order_status;
  END IF;

  IF v_order.reservation_expires_at IS NOT NULL AND v_order.reservation_expires_at < NOW() THEN
    RAISE EXCEPTION 'Payment reservation window for order % has expired', v_order.order_number;
  END IF;

  IF length(v_norm_utr) < 8 OR length(v_norm_utr) > 40 THEN
    RAISE EXCEPTION 'Transaction / UTR reference must be 8–40 alphanumeric characters';
  END IF;

  IF v_evidence IS NOT NULL THEN
    IF v_uid IS NULL OR v_evidence NOT LIKE ('payment-proofs/' || v_uid::text || '/%') THEN
      RAISE EXCEPTION 'Payment proof uploads require a signed-in account and owner-scoped private path';
    END IF;
  END IF;

  IF v_mode NOT IN ('demo_simulated', 'manual_upi_live') THEN
    RAISE EXCEPTION 'Invalid submission mode';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.manual_payment_submissions m
    WHERE m.normalized_utr = v_norm_utr AND m.status IN ('pending_verification', 'verified')
  ) THEN
    RAISE EXCEPTION 'This transaction reference has already been submitted or verified';
  END IF;

  SELECT * INTO v_pay
  FROM public.payment_records
  WHERE order_id = v_order_id AND method = 'razorpay_manual_upi'
  ORDER BY recorded_at DESC
  LIMIT 1
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Manual UPI payment record missing for order %', v_order.order_number;
  END IF;

  SELECT COALESCE(MAX(attempt_number), 0) + 1 INTO v_attempt
  FROM public.manual_payment_submissions WHERE order_id = v_order_id;

  UPDATE public.payment_records
  SET status = 'pending_verification',
      provider_ref = v_norm_utr
  WHERE id = v_pay.id;

  UPDATE public.orders
  SET payment_status = 'pending',
      updated_at = NOW()
  WHERE id = v_order_id;

  INSERT INTO public.manual_payment_submissions (
    order_id, payment_record_id, customer_id, attempt_number, mode,
    expected_amount_paise, currency, submitted_utr, normalized_utr,
    evidence_storage_path, status, is_demo, expires_at
  )
  VALUES (
    v_order_id, v_pay.id, v_order.customer_id, v_attempt, v_mode,
    v_order.total_paise, 'INR', v_raw_utr, v_norm_utr,
    v_evidence, 'pending_verification', (v_mode = 'demo_simulated'), v_order.reservation_expires_at
  )
  RETURNING id INTO v_sub_id;

  INSERT INTO public.audit_logs (actor_id, action, entity_type, entity_id, reason, changes_redacted)
  VALUES (
    v_uid, 'manual_upi_proof_submitted', 'manual_payment_submissions', v_sub_id::text,
    'Customer submitted reference for verification',
    jsonb_build_object('order_id', v_order_id, 'attempt', v_attempt, 'mode', v_mode)
  );

  RETURN jsonb_build_object(
    'submission_id', v_sub_id,
    'status', 'pending_verification',
    'attempt_number', v_attempt
  );
END;
$$;

-- Admin Verification & Reconciliation RPC (§6A — requires orders:write + MFA aal2)
CREATE OR REPLACE FUNCTION public.admin_verify_manual_payment(
  p_submission_id UUID,
  p_decision TEXT,
  p_provider_tx_id TEXT DEFAULT NULL,
  p_reason TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_actor UUID := public.app_require_admin_perm('orders:write', TRUE);
  v_sub RECORD;
  v_order RECORD;
  v_pay RECORD;
  v_res RECORD;
  v_oi RECORD;
  v_bal RECORD;
  v_needed INTEGER;
  v_take INTEGER;
  v_tx TEXT := NULLIF(UPPER(regexp_replace(trim(COALESCE(p_provider_tx_id, '')), '[^A-Za-z0-9_-]', '', 'g')), '');
  v_inv_number TEXT;
  v_inv_id UUID;
BEGIN
  IF p_decision NOT IN ('approve', 'reject') THEN
    RAISE EXCEPTION 'Decision must be approve or reject';
  END IF;

  SELECT * INTO v_sub FROM public.manual_payment_submissions WHERE id = p_submission_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Manual payment submission % not found', p_submission_id;
  END IF;

  IF v_sub.status <> 'pending_verification' THEN
    RAISE EXCEPTION 'Submission % has already been processed (status: %)', p_submission_id, v_sub.status;
  END IF;

  SELECT * INTO v_order FROM public.orders WHERE id = v_sub.order_id FOR UPDATE;
  SELECT * INTO v_pay FROM public.payment_records WHERE id = v_sub.payment_record_id FOR UPDATE;

  IF p_decision = 'reject' THEN
    IF trim(COALESCE(p_reason, '')) = '' THEN
      RAISE EXCEPTION 'Rejection reason is required';
    END IF;

    UPDATE public.manual_payment_submissions
    SET status = 'rejected', reviewed_by = v_actor, reviewed_at = NOW(), review_reason = trim(p_reason)
    WHERE id = p_submission_id;

    UPDATE public.payment_records SET status = 'rejected' WHERE id = v_pay.id;
    UPDATE public.orders SET payment_status = 'failed', updated_at = NOW() WHERE id = v_order.id;

    INSERT INTO public.reconciliation_records (
      source_type, reference_id, expected_paise, settled_paise, status, notes, reconciled_by
    )
    VALUES (
      CASE WHEN v_sub.is_demo THEN 'demo_payment' ELSE 'bank_transfer' END,
      v_order.order_number || ':' || v_sub.normalized_utr,
      v_sub.expected_amount_paise, 0, 'discrepancy', trim(p_reason), v_actor
    );

    INSERT INTO public.audit_logs (actor_id, action, entity_type, entity_id, reason, changes_redacted)
    VALUES (v_actor, 'manual_payment_rejected', 'manual_payment_submissions', p_submission_id::text, trim(p_reason), jsonb_build_object('order_id', v_order.id));

    RETURN jsonb_build_object('status', 'rejected', 'order_id', v_order.id);
  END IF;

  -- Approve branch
  IF v_tx IS NULL THEN
    RAISE EXCEPTION 'Independent Razorpay transaction / UTR ID is required to approve';
  END IF;

  -- Commit active reservations OR allocate available stock safely if expired
  IF EXISTS (SELECT 1 FROM public.reservations WHERE reference_key = v_order.id::text AND status = 'active') THEN
    FOR v_res IN
      SELECT * FROM public.reservations
      WHERE reference_key = v_order.id::text AND status = 'active'
      ORDER BY variant_id, location_id
      FOR UPDATE
    LOOP
      SELECT id, on_hand_qty, reserved_qty, avg_cost_paise INTO v_bal
      FROM public.inventory_balances
      WHERE variant_id = v_res.variant_id AND location_id = v_res.location_id
      FOR UPDATE;

      UPDATE public.inventory_balances
      SET reserved_qty = GREATEST(0, reserved_qty - v_res.qty),
          on_hand_qty = on_hand_qty - v_res.qty,
          updated_at = NOW()
      WHERE id = v_bal.id;

      UPDATE public.reservations SET status = 'committed', updated_at = NOW() WHERE id = v_res.id;

      INSERT INTO public.inventory_movements (
        variant_id, location_id, movement_type, qty_delta, unit_cost_paise,
        reference_type, reference_id, reason, actor_id
      )
      VALUES (
        v_res.variant_id, v_res.location_id, 'sale', -v_res.qty, v_bal.avg_cost_paise,
        'order', v_order.id::text, 'Verified manual UPI order ' || v_order.order_number, v_actor
      );
    END LOOP;
  ELSE
    FOR v_oi IN
      SELECT variant_id, qty, sku_snapshot FROM public.order_items WHERE order_id = v_order.id ORDER BY variant_id
    LOOP
      v_needed := v_oi.qty;
      FOR v_bal IN
        SELECT id, location_id, on_hand_qty, reserved_qty, avg_cost_paise
        FROM public.inventory_balances
        WHERE variant_id = v_oi.variant_id AND (on_hand_qty - reserved_qty) > 0
        ORDER BY location_id
        FOR UPDATE
      LOOP
        EXIT WHEN v_needed <= 0;
        v_take := LEAST(v_needed, v_bal.on_hand_qty - v_bal.reserved_qty);

        UPDATE public.inventory_balances SET on_hand_qty = on_hand_qty - v_take, updated_at = NOW() WHERE id = v_bal.id;
        INSERT INTO public.inventory_movements (
          variant_id, location_id, movement_type, qty_delta, unit_cost_paise,
          reference_type, reference_id, reason, actor_id
        )
        VALUES (
          v_oi.variant_id, v_bal.location_id, 'sale', -v_take, v_bal.avg_cost_paise,
          'order', v_order.id::text, 'Verified late manual UPI order ' || v_order.order_number, v_actor
        );
        v_needed := v_needed - v_take;
      END LOOP;

      IF v_needed > 0 THEN
        RAISE EXCEPTION 'Insufficient stock on late verification for SKU % — handle as discrepancy/refund', v_oi.sku_snapshot;
      END IF;
    END LOOP;
  END IF;

  UPDATE public.manual_payment_submissions
  SET status = 'verified', provider_tx_id = v_tx, reviewed_by = v_actor, reviewed_at = NOW(),
      review_reason = COALESCE(NULLIF(trim(p_reason), ''), 'Verified by Admin')
  WHERE id = p_submission_id;

  UPDATE public.payment_records
  SET status = 'captured', provider_ref = v_tx, recorded_by = v_actor, recorded_at = NOW()
  WHERE id = v_pay.id;

  UPDATE public.orders
  SET payment_status = 'captured', order_status = 'confirmed', updated_at = NOW()
  WHERE id = v_order.id;

  IF NOT EXISTS (SELECT 1 FROM public.invoices WHERE order_id = v_order.id) THEN
    v_inv_number := 'INV-DEMO-' || to_char(NOW(), 'YYYY') || '-' || nextval('public.demo_invoice_seq')::text;
    INSERT INTO public.invoices (
      invoice_number, order_id, issuer_name, customer_gstin, place_of_supply_state,
      subtotal_paise, tax_paise, total_paise, is_demo_invoice
    )
    VALUES (
      v_inv_number, v_order.id, 'SEEKIN (DEMO Platform)', v_order.billing_gstin, v_order.place_of_supply_state,
      GREATEST(0, v_order.subtotal_paise - v_order.discount_paise - CASE WHEN v_order.tax_inclusive THEN v_order.tax_paise ELSE 0 END),
      v_order.tax_paise, v_order.total_paise, TRUE
    )
    RETURNING id INTO v_inv_id;

    INSERT INTO public.invoice_items (
      invoice_id, order_item_id, sku_snapshot, description_snapshot, hsn_snapshot,
      qty, taxable_paise, cgst_paise, sgst_paise, igst_paise, line_total_paise
    )
    SELECT v_inv_id, oi.id, oi.sku_snapshot, oi.product_title_snapshot || ' — ' || oi.variant_label_snapshot,
           oi.hsn_snapshot, oi.qty, oi.taxable_paise, oi.cgst_paise, oi.sgst_paise, oi.igst_paise, oi.line_total_paise
    FROM public.order_items oi WHERE oi.order_id = v_order.id;
  END IF;

  INSERT INTO public.order_status_history (order_id, from_status, to_status, note, actor_id)
  VALUES (v_order.id, v_order.order_status, 'confirmed', 'Manual UPI verified (' || v_tx || ')', v_actor);

  INSERT INTO public.reconciliation_records (
    source_type, reference_id, expected_paise, settled_paise, status, notes, reconciled_by
  )
  VALUES (
    CASE WHEN v_sub.is_demo THEN 'demo_payment' ELSE 'bank_transfer' END,
    v_tx, v_sub.expected_amount_paise, v_sub.expected_amount_paise, 'matched',
    'Verified for order ' || v_order.order_number, v_actor
  );

  INSERT INTO public.audit_logs (actor_id, action, entity_type, entity_id, reason, changes_redacted)
  VALUES (v_actor, 'manual_payment_verified', 'manual_payment_submissions', p_submission_id::text, v_tx, jsonb_build_object('order_id', v_order.id, 'amount_paise', v_sub.expected_amount_paise));

  RETURN jsonb_build_object('status', 'verified', 'order_id', v_order.id, 'provider_tx_id', v_tx);
END;
$$;

-- ============================================================================
-- SECTION 8: GUEST ORDER LOOKUP, SELF-CANCEL, 7-DAY RETURNS & REVIEW SUBMIT
-- ============================================================================
CREATE OR REPLACE FUNCTION public.storefront_lookup_guest_order(p_order_number TEXT, p_access_token TEXT)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_order RECORD;
  v_hash TEXT;
BEGIN
  IF NULLIF(trim(COALESCE(p_order_number, '')), '') IS NULL
     OR NULLIF(trim(COALESCE(p_access_token, '')), '') IS NULL THEN
    RETURN NULL;
  END IF;

  v_hash := encode(extensions.digest(convert_to(trim(p_access_token), 'UTF8'), 'sha256'), 'hex');
  SELECT * INTO v_order
  FROM public.orders
  WHERE order_number = trim(p_order_number)
    AND guest_access_token_hash = v_hash
  LIMIT 1;

  IF NOT FOUND THEN
    RETURN NULL;
  END IF;

  RETURN jsonb_build_object(
    'order', jsonb_build_object(
      'id', v_order.id, 'order_number', v_order.order_number, 'order_status', v_order.order_status,
      'payment_status', v_order.payment_status, 'fulfilment_status', v_order.fulfilment_status,
      'subtotal_paise', v_order.subtotal_paise, 'discount_paise', v_order.discount_paise,
      'shipping_paise', v_order.shipping_paise, 'tax_paise', v_order.tax_paise, 'total_paise', v_order.total_paise,
      'place_of_supply_state', v_order.place_of_supply_state, 'tax_inclusive', v_order.tax_inclusive,
      'reservation_expires_at', v_order.reservation_expires_at, 'is_demo_order', v_order.is_demo_order,
      'created_at', v_order.created_at
    ),
    'items', COALESCE((SELECT jsonb_agg(row_to_json(oi)) FROM public.order_items oi WHERE oi.order_id = v_order.id), '[]'::jsonb),
    'shipping_address', (SELECT row_to_json(oa) FROM public.order_addresses oa WHERE oa.order_id = v_order.id AND oa.address_type = 'shipping' LIMIT 1),
    'payments', COALESCE((SELECT jsonb_agg(jsonb_build_object('id', pr.id, 'method', pr.method, 'status', pr.status, 'amount_paise', pr.amount_paise, 'provider_ref', pr.provider_ref, 'is_demo', pr.is_demo, 'recorded_at', pr.recorded_at)) FROM public.payment_records pr WHERE pr.order_id = v_order.id), '[]'::jsonb),
    'manual_submissions', COALESCE((SELECT jsonb_agg(jsonb_build_object('id', ms.id, 'attempt_number', ms.attempt_number, 'submitted_utr', ms.submitted_utr, 'status', ms.status, 'review_reason', ms.review_reason, 'submitted_at', ms.submitted_at) ORDER BY ms.attempt_number DESC) FROM public.manual_payment_submissions ms WHERE ms.order_id = v_order.id), '[]'::jsonb),
    'history', COALESCE((SELECT jsonb_agg(jsonb_build_object('from_status', oh.from_status, 'to_status', oh.to_status, 'note', oh.note, 'created_at', oh.created_at) ORDER BY oh.created_at ASC) FROM public.order_status_history oh WHERE oh.order_id = v_order.id), '[]'::jsonb),
    'shipments', COALESCE((SELECT jsonb_agg(row_to_json(s)) FROM public.shipments s WHERE s.order_id = v_order.id), '[]'::jsonb),
    'invoices', COALESCE((SELECT jsonb_agg(jsonb_build_object('id', inv.id, 'invoice_number', inv.invoice_number, 'issuer_name', inv.issuer_name, 'place_of_supply_state', inv.place_of_supply_state, 'subtotal_paise', inv.subtotal_paise, 'tax_paise', inv.tax_paise, 'total_paise', inv.total_paise, 'is_demo_invoice', inv.is_demo_invoice, 'issued_at', inv.issued_at)) FROM public.invoices inv WHERE inv.order_id = v_order.id), '[]'::jsonb)
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.storefront_cancel_order(
  p_order_id UUID,
  p_reason TEXT,
  p_guest_access_token TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, extensions
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_order RECORD;
  v_res RECORD;
  v_mov RECORD;
BEGIN
  SELECT o.*, c.profile_id AS owner_profile_id
  INTO v_order
  FROM public.orders o
  LEFT JOIN public.customers c ON c.id = o.customer_id
  WHERE o.id = p_order_id
  FOR UPDATE;

  IF NOT FOUND THEN RAISE EXCEPTION 'Order not found'; END IF;

  IF NOT (
    (v_uid IS NOT NULL AND v_order.owner_profile_id = v_uid)
    OR (p_guest_access_token IS NOT NULL AND v_order.guest_access_token_hash = encode(extensions.digest(convert_to(trim(p_guest_access_token), 'UTF8'), 'sha256'), 'hex'))
  ) THEN
    RAISE EXCEPTION 'Forbidden';
  END IF;

  IF v_order.order_status NOT IN ('pending_payment', 'confirmed') THEN
    RAISE EXCEPTION 'Order cannot be cancelled at status %', v_order.order_status;
  END IF;

  -- Release active reservations if any
  FOR v_res IN
    SELECT * FROM public.reservations WHERE reference_key = p_order_id::text AND status = 'active' FOR UPDATE
  LOOP
    UPDATE public.inventory_balances
    SET reserved_qty = GREATEST(0, reserved_qty - v_res.qty), updated_at = NOW()
    WHERE variant_id = v_res.variant_id AND location_id = v_res.location_id;

    UPDATE public.reservations SET status = 'released', updated_at = NOW() WHERE id = v_res.id;
  END LOOP;

  -- Reverse deducted sale movements if order had already deducted on_hand_qty (e.g. COD confirmed)
  FOR v_mov IN
    SELECT variant_id, location_id, ABS(qty_delta)::int AS qty, unit_cost_paise
    FROM public.inventory_movements
    WHERE reference_type = 'order' AND reference_id = p_order_id::text AND movement_type = 'sale'
  LOOP
    UPDATE public.inventory_balances
    SET on_hand_qty = on_hand_qty + v_mov.qty, updated_at = NOW()
    WHERE variant_id = v_mov.variant_id AND location_id = v_mov.location_id;

    INSERT INTO public.inventory_movements (
      variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, reference_id, reason, actor_id
    )
    VALUES (
      v_mov.variant_id, v_mov.location_id, 'return_restock', v_mov.qty, v_mov.unit_cost_paise,
      'order_cancel', p_order_id::text, 'Customer cancellation restock: ' || COALESCE(NULLIF(trim(p_reason), ''), 'User request'), v_uid
    );
  END LOOP;

  UPDATE public.orders
  SET order_status = 'cancelled',
      fulfilment_status = 'cancelled',
      payment_status = CASE WHEN payment_status IN ('pending', 'cod_pending') THEN 'failed' ELSE payment_status END,
      updated_at = NOW()
  WHERE id = p_order_id;

  UPDATE public.payment_records
  SET status = 'failed'
  WHERE order_id = p_order_id AND status IN ('pending', 'pending_verification', 'cod_pending');

  UPDATE public.manual_payment_submissions
  SET status = 'expired', review_reason = 'Order cancelled by customer'
  WHERE order_id = p_order_id AND status = 'pending_verification';

  INSERT INTO public.order_status_history (order_id, from_status, to_status, note, actor_id)
  VALUES (p_order_id, v_order.order_status, 'cancelled', COALESCE(NULLIF(trim(p_reason), ''), 'Cancelled by customer'), v_uid);

  RETURN jsonb_build_object('order_id', p_order_id, 'order_status', 'cancelled');
END;
$$;

CREATE OR REPLACE FUNCTION public.storefront_request_return(
  p_order_id UUID,
  p_return_type TEXT,
  p_reason TEXT,
  p_items JSONB,
  p_guest_access_token TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, extensions
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_order RECORD;
  v_ret_id UUID;
  v_item JSONB;
  v_oi RECORD;
  v_req_qty INTEGER;
BEGIN
  IF p_return_type NOT IN ('return_refund', 'size_exchange', 'exchange') THEN
    RAISE EXCEPTION 'Invalid return type';
  END IF;
  IF trim(COALESCE(p_reason, '')) = '' THEN
    RAISE EXCEPTION 'Return reason is required';
  END IF;

  SELECT o.*, c.profile_id AS owner_profile_id
  INTO v_order
  FROM public.orders o
  LEFT JOIN public.customers c ON c.id = o.customer_id
  WHERE o.id = p_order_id
  FOR UPDATE;

  IF NOT FOUND THEN RAISE EXCEPTION 'Order not found'; END IF;
  IF NOT (
    (v_uid IS NOT NULL AND v_order.owner_profile_id = v_uid)
    OR (p_guest_access_token IS NOT NULL AND v_order.guest_access_token_hash = encode(extensions.digest(convert_to(trim(p_guest_access_token), 'UTF8'), 'sha256'), 'hex'))
  ) THEN
    RAISE EXCEPTION 'Forbidden';
  END IF;

  IF v_order.order_status <> 'delivered' THEN
    RAISE EXCEPTION 'Returns can only be requested for delivered orders';
  END IF;

  IF NOW() > v_order.updated_at + INTERVAL '7 days' THEN
    RAISE EXCEPTION '7-day return/exchange window has elapsed';
  END IF;

  INSERT INTO public.returns (order_id, customer_id, return_type, status, reason)
  VALUES (p_order_id, v_order.customer_id, p_return_type, 'requested', trim(p_reason))
  RETURNING id INTO v_ret_id;

  FOR v_item IN SELECT value FROM jsonb_array_elements(p_items)
  LOOP
    v_req_qty := COALESCE((v_item ->> 'qty')::integer, 0);
    SELECT * INTO v_oi FROM public.order_items WHERE id = (v_item ->> 'order_item_id')::uuid AND order_id = p_order_id;
    IF NOT FOUND OR v_req_qty <= 0 OR v_req_qty > v_oi.qty THEN
      RAISE EXCEPTION 'Invalid return item quantity';
    END IF;
    INSERT INTO public.return_items (return_id, order_item_id, qty, inspection_outcome)
    VALUES (v_ret_id, v_oi.id, v_req_qty, 'pending');
  END LOOP;

  UPDATE public.orders SET order_status = 'return_requested', updated_at = NOW() WHERE id = p_order_id;

  INSERT INTO public.notifications (category, title, message, entity_type, entity_id, dedupe_key)
  VALUES ('return', 'Return Requested: ' || v_order.order_number, trim(p_reason), 'returns', v_ret_id::text, 'ret-req-' || v_ret_id::text)
  ON CONFLICT (dedupe_key) DO NOTHING;

  RETURN v_ret_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.storefront_submit_review(
  p_product_id UUID,
  p_rating INTEGER,
  p_title TEXT,
  p_body TEXT
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_cid UUID := public.storefront_ensure_customer_profile();
  v_verified BOOLEAN;
  v_rev_id UUID;
BEGIN
  IF p_rating < 1 OR p_rating > 5 THEN
    RAISE EXCEPTION 'Rating must be between 1 and 5';
  END IF;
  IF length(trim(COALESCE(p_body, ''))) < 10 THEN
    RAISE EXCEPTION 'Review body must be at least 10 characters';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.reviews
    WHERE product_id = p_product_id AND customer_id = v_cid AND is_demo_review = FALSE
  ) THEN
    RAISE EXCEPTION 'You have already submitted a review for this product';
  END IF;

  SELECT EXISTS (
    SELECT 1 FROM public.order_items oi
    JOIN public.orders o ON o.id = oi.order_id
    WHERE o.customer_id = v_cid AND oi.product_id = p_product_id AND o.order_status IN ('delivered', 'return_requested', 'returned')
  ) INTO v_verified;

  INSERT INTO public.reviews (
    product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status
  )
  VALUES (
    p_product_id, v_cid, p_rating, NULLIF(trim(COALESCE(p_title, '')), ''), trim(p_body), v_verified, FALSE, 'pending'
  )
  RETURNING id INTO v_rev_id;

  RETURN v_rev_id;
END;
$$;

-- ============================================================================
-- SECTION 9: GRANTS, RLS POLICIES & STORAGE SCOPING
-- ============================================================================
GRANT USAGE ON SCHEMA public TO anon, authenticated;

-- Least-privilege table SELECT grants for non-sensitive public tables
GRANT SELECT ON public.brands, public.categories, public.product_types, public.activities,
  public.size_charts, public.option_types, public.option_values, public.product_media,
  public.banners, public.content_sections, public.settings TO anon;

-- Explicit authenticated privileges on new Phase 2 tables (strictly gated by RLS)
GRANT SELECT, INSERT, UPDATE, DELETE ON public.carts, public.cart_items, public.wishlists, public.wishlist_items TO authenticated;
GRANT SELECT ON public.manual_payment_submissions TO authenticated;

-- Note: variants & inventory_balances intentionally remain admin-only on direct table queries
-- to protect cost_paise and avg_cost_paise; storefront reads via SECURITY DEFINER RPCs above.

REVOKE ALL ON FUNCTION public.app_validate_store_settings(JSONB, JSONB, JSONB) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.app_inspect_checkout_settings() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.admin_confirm_store_settings(JSONB) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.storefront_get_home_payload() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.storefront_browse_products(JSONB) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.storefront_get_product_detail(TEXT) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.storefront_check_pincode(TEXT) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.storefront_resolve_variants(UUID[]) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.storefront_quote_checkout(JSONB) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.storefront_place_order(JSONB) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.storefront_submit_manual_upi_proof(JSONB) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.storefront_lookup_guest_order(TEXT, TEXT) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.storefront_cancel_order(UUID, TEXT, TEXT) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.storefront_request_return(UUID, TEXT, TEXT, JSONB, TEXT) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.storefront_ensure_customer_profile() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.storefront_sync_cart(JSONB, TEXT) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.storefront_sync_wishlist(JSONB, TEXT) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.storefront_get_public_offers() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.storefront_submit_review(UUID, INTEGER, TEXT, TEXT) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.admin_verify_manual_payment(UUID, TEXT, TEXT, TEXT) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.app_current_customer_id() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.app_is_approved_b2b() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.storefront_release_expired_reservations() FROM PUBLIC;

GRANT EXECUTE ON FUNCTION public.app_inspect_checkout_settings() TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.storefront_get_home_payload() TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.storefront_browse_products(JSONB) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.storefront_get_product_detail(TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.storefront_check_pincode(TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.storefront_resolve_variants(UUID[]) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.storefront_quote_checkout(JSONB) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.storefront_place_order(JSONB) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.storefront_submit_manual_upi_proof(JSONB) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.storefront_lookup_guest_order(TEXT, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.storefront_cancel_order(UUID, TEXT, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.storefront_request_return(UUID, TEXT, TEXT, JSONB, TEXT) TO anon, authenticated;

GRANT EXECUTE ON FUNCTION public.storefront_get_public_offers() TO anon, authenticated;

GRANT EXECUTE ON FUNCTION public.admin_confirm_store_settings(JSONB) TO authenticated;
GRANT EXECUTE ON FUNCTION public.storefront_ensure_customer_profile() TO authenticated;
GRANT EXECUTE ON FUNCTION public.storefront_sync_cart(JSONB, TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.storefront_sync_wishlist(JSONB, TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.storefront_submit_review(UUID, INTEGER, TEXT, TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_verify_manual_payment(UUID, TEXT, TEXT, TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.app_current_customer_id() TO authenticated;
GRANT EXECUTE ON FUNCTION public.app_is_approved_b2b() TO authenticated;

-- Enable RLS on new Phase 2 tables
ALTER TABLE public.carts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.cart_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.wishlists ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.wishlist_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.manual_payment_submissions ENABLE ROW LEVEL SECURITY;

-- Public read policies on non-sensitive storefront metadata
DROP POLICY IF EXISTS brands_public_select ON public.brands;
CREATE POLICY brands_public_select ON public.brands FOR SELECT TO anon, authenticated USING (is_active = TRUE);

DROP POLICY IF EXISTS categories_public_select ON public.categories;
CREATE POLICY categories_public_select ON public.categories FOR SELECT TO anon, authenticated USING (is_active = TRUE);

DROP POLICY IF EXISTS product_types_public_select ON public.product_types;
CREATE POLICY product_types_public_select ON public.product_types FOR SELECT TO anon, authenticated USING (TRUE);

DROP POLICY IF EXISTS activities_public_select ON public.activities;
CREATE POLICY activities_public_select ON public.activities FOR SELECT TO anon, authenticated USING (is_active = TRUE);

DROP POLICY IF EXISTS banners_public_select ON public.banners;
CREATE POLICY banners_public_select ON public.banners FOR SELECT TO anon, authenticated
  USING (is_active = TRUE AND (starts_at IS NULL OR starts_at <= NOW()) AND (ends_at IS NULL OR ends_at > NOW()));

DROP POLICY IF EXISTS content_sections_public_select ON public.content_sections;
CREATE POLICY content_sections_public_select ON public.content_sections FOR SELECT TO anon, authenticated USING (is_published = TRUE);

DROP POLICY IF EXISTS settings_public_select ON public.settings;
CREATE POLICY settings_public_select ON public.settings FOR SELECT TO anon, authenticated USING (is_public_safe = TRUE);

-- Customer ownership policies
DROP POLICY IF EXISTS customers_self_select ON public.customers;
CREATE POLICY customers_self_select ON public.customers FOR SELECT TO authenticated
  USING (profile_id = auth.uid());

DROP POLICY IF EXISTS customers_self_update ON public.customers;
CREATE POLICY customers_self_update ON public.customers FOR UPDATE TO authenticated
  USING (profile_id = auth.uid())
  WITH CHECK (profile_id = auth.uid());

DROP POLICY IF EXISTS addresses_self_all ON public.addresses;
CREATE POLICY addresses_self_all ON public.addresses FOR ALL TO authenticated
  USING (customer_id = public.app_current_customer_id())
  WITH CHECK (customer_id = public.app_current_customer_id());

DROP POLICY IF EXISTS business_accounts_self_select ON public.business_accounts;
CREATE POLICY business_accounts_self_select ON public.business_accounts FOR SELECT TO authenticated
  USING (customer_id = public.app_current_customer_id());

DROP POLICY IF EXISTS carts_self_all ON public.carts;
CREATE POLICY carts_self_all ON public.carts FOR ALL TO authenticated
  USING (customer_id = public.app_current_customer_id())
  WITH CHECK (customer_id = public.app_current_customer_id());

DROP POLICY IF EXISTS cart_items_self_all ON public.cart_items;
CREATE POLICY cart_items_self_all ON public.cart_items FOR ALL TO authenticated
  USING (cart_id IN (SELECT id FROM public.carts WHERE customer_id = public.app_current_customer_id()))
  WITH CHECK (cart_id IN (SELECT id FROM public.carts WHERE customer_id = public.app_current_customer_id()));

DROP POLICY IF EXISTS wishlists_self_all ON public.wishlists;
CREATE POLICY wishlists_self_all ON public.wishlists FOR ALL TO authenticated
  USING (customer_id = public.app_current_customer_id())
  WITH CHECK (customer_id = public.app_current_customer_id());

DROP POLICY IF EXISTS wishlist_items_self_all ON public.wishlist_items;
CREATE POLICY wishlist_items_self_all ON public.wishlist_items FOR ALL TO authenticated
  USING (wishlist_id IN (SELECT id FROM public.wishlists WHERE customer_id = public.app_current_customer_id()))
  WITH CHECK (wishlist_id IN (SELECT id FROM public.wishlists WHERE customer_id = public.app_current_customer_id()));

DROP POLICY IF EXISTS orders_self_select ON public.orders;
CREATE POLICY orders_self_select ON public.orders FOR SELECT TO authenticated
  USING (customer_id = public.app_current_customer_id());

DROP POLICY IF EXISTS order_items_self_select ON public.order_items;
CREATE POLICY order_items_self_select ON public.order_items FOR SELECT TO authenticated
  USING (order_id IN (SELECT id FROM public.orders WHERE customer_id = public.app_current_customer_id()));

DROP POLICY IF EXISTS order_addresses_self_select ON public.order_addresses;
CREATE POLICY order_addresses_self_select ON public.order_addresses FOR SELECT TO authenticated
  USING (order_id IN (SELECT id FROM public.orders WHERE customer_id = public.app_current_customer_id()));

DROP POLICY IF EXISTS order_history_self_select ON public.order_status_history;
CREATE POLICY order_history_self_select ON public.order_status_history FOR SELECT TO authenticated
  USING (order_id IN (SELECT id FROM public.orders WHERE customer_id = public.app_current_customer_id()));

DROP POLICY IF EXISTS payment_records_self_select ON public.payment_records;
CREATE POLICY payment_records_self_select ON public.payment_records FOR SELECT TO authenticated
  USING (order_id IN (SELECT id FROM public.orders WHERE customer_id = public.app_current_customer_id()));

DROP POLICY IF EXISTS shipments_self_select ON public.shipments;
CREATE POLICY shipments_self_select ON public.shipments FOR SELECT TO authenticated
  USING (order_id IN (SELECT id FROM public.orders WHERE customer_id = public.app_current_customer_id()));

DROP POLICY IF EXISTS tracking_events_self_select ON public.tracking_events;
CREATE POLICY tracking_events_self_select ON public.tracking_events FOR SELECT TO authenticated
  USING (shipment_id IN (SELECT s.id FROM public.shipments s JOIN public.orders o ON o.id = s.order_id WHERE o.customer_id = public.app_current_customer_id()));

DROP POLICY IF EXISTS invoices_self_select ON public.invoices;
CREATE POLICY invoices_self_select ON public.invoices FOR SELECT TO authenticated
  USING (order_id IN (SELECT id FROM public.orders WHERE customer_id = public.app_current_customer_id()));

DROP POLICY IF EXISTS invoice_items_self_select ON public.invoice_items;
CREATE POLICY invoice_items_self_select ON public.invoice_items FOR SELECT TO authenticated
  USING (invoice_id IN (SELECT i.id FROM public.invoices i JOIN public.orders o ON o.id = i.order_id WHERE o.customer_id = public.app_current_customer_id()));

DROP POLICY IF EXISTS returns_self_select ON public.returns;
CREATE POLICY returns_self_select ON public.returns FOR SELECT TO authenticated
  USING (customer_id = public.app_current_customer_id());

DROP POLICY IF EXISTS return_items_self_select ON public.return_items;
CREATE POLICY return_items_self_select ON public.return_items FOR SELECT TO authenticated
  USING (return_id IN (SELECT id FROM public.returns WHERE customer_id = public.app_current_customer_id()));

DROP POLICY IF EXISTS manual_pay_sub_self_or_admin_select ON public.manual_payment_submissions;
CREATE POLICY manual_pay_sub_self_or_admin_select ON public.manual_payment_submissions FOR SELECT TO authenticated
  USING (customer_id = public.app_current_customer_id() OR public.app_has_permission('orders:read'));

-- Owner-scoped customer upload/read in private-documents storage bucket for manual UPI proofs
DROP POLICY IF EXISTS seekin_private_docs_customer_proof_insert ON storage.objects;
CREATE POLICY seekin_private_docs_customer_proof_insert
  ON storage.objects FOR INSERT TO authenticated
  WITH CHECK (
    bucket_id = 'private-documents'
    AND (storage.foldername(name))[1] = 'payment-proofs'
    AND (storage.foldername(name))[2] = auth.uid()::text
  );

DROP POLICY IF EXISTS seekin_private_docs_customer_proof_select ON storage.objects;
CREATE POLICY seekin_private_docs_customer_proof_select
  ON storage.objects FOR SELECT TO authenticated
  USING (
    bucket_id = 'private-documents'
    AND (
      public.app_has_permission('orders:read')
      OR public.app_has_permission('sellers:read')
      OR (
        (storage.foldername(name))[1] = 'payment-proofs'
        AND (storage.foldername(name))[2] = auth.uid()::text
      )
    )
  );

-- Record Phase 2 schema version cleanly
INSERT INTO public.schema_versions (version, description)
VALUES ('2.0.0-phase2', 'Phase 2 Customer Storefront, Cart/Wishlist, Guest Lookup, Trusted Checkout & Manual Razorpay UPI Verification')
ON CONFLICT (version) DO UPDATE SET description = EXCLUDED.description, applied_at = NOW();

COMMIT;

-- ============================================================================
-- SECTION 10: READ-ONLY VERIFICATION QUERIES (RUN AFTER COMMIT & PASTE OUTPUT)
-- ============================================================================
-- 10.1 Verify schema versions:
-- SELECT * FROM public.schema_versions ORDER BY applied_at;
--
-- 10.2 Verify RLS is enabled on all public tables (expect 72 tables, all rowsecurity = true):
-- SELECT count(*) AS total_tables, count(*) FILTER (WHERE rowsecurity) AS rls_enabled
-- FROM pg_tables WHERE schemaname = 'public';
--
-- 10.3 Verify public storefront RPCs exist:
-- SELECT routine_name FROM information_schema.routines
-- WHERE routine_schema = 'public' AND (routine_name LIKE 'storefront_%' OR routine_name = 'admin_verify_manual_payment')
-- ORDER BY routine_name;
 THEN
    RAISE EXCEPTION 'Valid 6-digit delivery PIN code is required';
  END IF;

  SELECT * INTO v_pin FROM public.serviceable_pincodes WHERE pincode = v_pincode LIMIT 1;
  IF FOUND AND NOT v_pin.is_serviceable THEN
    RAISE EXCEPTION 'Delivery is currently unavailable for PIN code %', v_pincode;
  END IF;

  -- First pass: compute per-product aggregated quantities and total order units
  FOR v_item IN SELECT value FROM jsonb_array_elements(p_payload -> 'items')
  LOOP
    v_qty := COALESCE((v_item ->> 'qty')::integer, 0);
    IF v_qty <= 0 OR v_qty > v_max_per_line THEN
      RAISE EXCEPTION 'Invalid item quantity % (max % per variant)', v_qty, v_max_per_line;
    END IF;
    v_total_qty := v_total_qty + v_qty;

    SELECT p.id AS product_id INTO v_var
    FROM public.variants v
    JOIN public.products p ON p.id = v.product_id
    WHERE v.id = (v_item ->> 'variant_id')::uuid AND v.is_active = TRUE AND p.listing_status = 'published';

    IF FOUND THEN
      v_prod_qty_map := jsonb_set(
        v_prod_qty_map,
        ARRAY[v_var.product_id::text],
        to_jsonb(COALESCE((v_prod_qty_map ->> v_var.product_id::text)::integer, 0) + v_qty),
        TRUE
      );
    END IF;
  END LOOP;

  IF v_checkout_mode = 'wholesale' AND v_total_qty < 20 THEN
    RAISE EXCEPTION 'Wholesale Business checkout requires a minimum total quantity of 20 units (currently % unit(s)).', v_total_qty;
  END IF;

  v_origin_state := COALESCE(NULLIF(trim(v_gst.value_json ->> 'origin_state'), ''), v_pin.state);
  v_is_intra := LOWER(COALESCE(NULLIF(v_state, ''), v_pin.state)) = LOWER(v_origin_state);
  v_is_gst_registered := COALESCE((v_gst.value_json ->> 'is_gst_registered')::boolean, FALSE);
  v_tax_inclusive := COALESCE((v_gst.value_json ->> 'tax_inclusive')::boolean, TRUE);
  v_demo_mode := COALESCE((v_gst.value_json ->> 'demo_mode')::boolean, COALESCE((v_ship.value_json ->> 'demo_mode')::boolean, TRUE));
  v_cod_enabled := COALESCE((v_ship.value_json ->> 'cod_enabled')::boolean, TRUE);
  v_upi_enabled := COALESCE((v_ship.value_json ->> 'manual_upi_enabled')::boolean, TRUE);
  v_live_rp := COALESCE((v_ship.value_json ->> 'live_razorpay_enabled')::boolean, FALSE);
  v_eta_min := COALESCE((v_ship.value_json ->> 'eta_min_days')::integer, v_pin.eta_min_days);
  v_eta_max := COALESCE((v_ship.value_json ->> 'eta_max_days')::integer, v_pin.eta_max_days);
  IF v_ret.key IS NOT NULL THEN
    v_return_days := COALESCE((v_ret.value_json ->> 'window_days')::integer, 7);
  END IF;

  FOR v_item IN SELECT value FROM jsonb_array_elements(p_payload -> 'items') ORDER BY value ->> 'variant_id'
  LOOP
    v_qty := COALESCE((v_item ->> 'qty')::integer, 0);

    SELECT v.*, p.title AS product_title, p.seller_id, p.tax_class_id, COALESCE(tc.hsn_code, '6404') AS hsn_code
    INTO v_var
    FROM public.variants v
    JOIN public.products p ON p.id = v.product_id
    LEFT JOIN public.tax_classes tc ON tc.id = p.tax_class_id
    WHERE v.id = (v_item ->> 'variant_id')::uuid AND v.is_active = TRUE AND p.listing_status = 'published';

    IF NOT FOUND THEN
      RAISE EXCEPTION 'Selected product variant is unavailable';
    END IF;

    SELECT GREATEST(0, COALESCE(SUM(on_hand_qty - reserved_qty), 0))::int
    INTO v_avail FROM public.inventory_balances WHERE variant_id = v_var.id;

    IF v_avail < v_qty THEN
      RAISE EXCEPTION 'Only % unit(s) available for SKU %', v_avail, v_var.sku;
    END IF;

    v_unit_price := v_var.selling_price_paise;
    IF v_apply_wholesale THEN
      v_tier_qty := GREATEST(v_qty, COALESCE((v_prod_qty_map ->> v_var.product_id::text)::integer, v_qty));
      SELECT * INTO v_tier
      FROM public.price_tiers pt
      WHERE pt.product_id = v_var.product_id
        AND (pt.variant_id IS NULL OR pt.variant_id = v_var.id)
        AND pt.is_active = TRUE
        AND pt.min_qty <= v_tier_qty
        AND (pt.max_qty IS NULL OR pt.max_qty >= v_tier_qty)
        AND pt.effective_from <= NOW()
        AND (pt.effective_to IS NULL OR pt.effective_to > NOW())
      ORDER BY (pt.variant_id IS NOT NULL) DESC, pt.min_qty DESC
      LIMIT 1;
      IF FOUND THEN
        IF v_tier.unit_price_paise IS NOT NULL THEN
          v_unit_price := LEAST(v_var.selling_price_paise, v_tier.unit_price_paise);
        ELSIF v_tier.discount_bps IS NOT NULL THEN
          v_unit_price := v_var.selling_price_paise - ROUND((v_var.selling_price_paise::numeric * v_tier.discount_bps) / 10000)::bigint;
        END IF;
      END IF;
    END IF;

    v_wholesale_savings := v_wholesale_savings + GREATEST(0, (v_var.selling_price_paise - v_unit_price) * v_qty);

    IF v_is_gst_registered THEN
      SELECT tr.rate_bps INTO v_rate_bps
      FROM public.tax_rates tr
      WHERE tr.tax_class_id = v_var.tax_class_id
        AND tr.is_active = TRUE
        AND tr.effective_from <= CURRENT_DATE
        AND (tr.effective_to IS NULL OR tr.effective_to >= CURRENT_DATE)
      ORDER BY tr.effective_from DESC
      LIMIT 1;
      v_rate_bps := COALESCE(v_rate_bps, 0);
    ELSE
      v_rate_bps := 0;
    END IF;

    v_line_gross := v_unit_price * v_qty;
    v_mrp_total := v_mrp_total + (v_var.mrp_paise * v_qty);
    v_subtotal := v_subtotal + v_line_gross;

    v_lines := v_lines || jsonb_build_object(
      'variant_id', v_var.id,
      'product_id', v_var.product_id,
      'seller_id', v_var.seller_id,
      'sku', v_var.sku,
      'product_title', v_var.product_title,
      'variant_label', COALESCE(v_var.size_label || ' / ', '') || v_var.color_name,
      'hsn_code', v_var.hsn_code,
      'qty', v_qty,
      'mrp_paise', v_var.mrp_paise,
      'unit_price_paise', v_unit_price,
      'line_gross_paise', v_line_gross,
      'tax_rate_bps', v_rate_bps
    );
  END LOOP;

  -- Validate coupon server-side
  IF v_coupon_code IS NOT NULL THEN
    SELECT * INTO v_promo
    FROM public.promotions
    WHERE UPPER(code) = v_coupon_code
      AND is_active = TRUE
      AND starts_at <= NOW()
      AND (ends_at IS NULL OR ends_at > NOW())
    LIMIT 1;

    IF NOT FOUND THEN
      RAISE EXCEPTION 'Coupon code "%" is invalid or expired', v_coupon_code;
    END IF;
    IF v_promo.usage_limit IS NOT NULL AND v_promo.used_count >= v_promo.usage_limit THEN
      RAISE EXCEPTION 'Coupon usage limit reached';
    END IF;
    IF v_checkout_mode = 'wholesale' AND NOT v_promo.b2b_eligible THEN
      RAISE EXCEPTION 'Coupon is not eligible on Wholesale Business orders';
    END IF;
    IF v_subtotal < v_promo.min_order_paise THEN
      RAISE EXCEPTION 'Minimum order of % paise required for this coupon', v_promo.min_order_paise;
    END IF;

    IF v_promo.discount_type = 'fixed_paise' THEN
      v_discount := LEAST(v_subtotal, v_promo.discount_value);
    ELSE
      v_discount := ROUND((v_subtotal::numeric * v_promo.discount_value) / 10000)::bigint;
      IF v_promo.max_discount_paise IS NOT NULL THEN
        v_discount := LEAST(v_discount, v_promo.max_discount_paise);
      END IF;
    END IF;
    v_applied_promo_id := v_promo.id;
    v_applied_coupon_code := v_promo.code;
  END IF;

  -- Compute GST across discounted lines deterministically
  DECLARE
    v_ln JSONB;
    v_net BIGINT;
    v_disc_share BIGINT;
    v_rem_disc BIGINT := v_discount;
    v_idx INTEGER := 0;
    v_cnt INTEGER := jsonb_array_length(v_lines);
    v_taxable BIGINT;
    v_ltax BIGINT;
    v_tax_total BIGINT := 0;
    v_cgst BIGINT := 0;
    v_sgst BIGINT := 0;
    v_igst BIGINT := 0;
    v_lcgst BIGINT;
    v_lsgst BIGINT;
    v_ligst BIGINT;
    v_enriched JSONB := '[]'::jsonb;
  BEGIN
    FOR v_ln IN SELECT value FROM jsonb_array_elements(v_lines)
    LOOP
      v_idx := v_idx + 1;
      v_line_gross := (v_ln ->> 'line_gross_paise')::bigint;
      IF v_idx = v_cnt THEN
        v_disc_share := LEAST(v_line_gross, v_rem_disc);
      ELSE
        v_disc_share := CASE WHEN v_subtotal > 0 THEN LEAST(v_line_gross, ROUND((v_discount::numeric * v_line_gross) / v_subtotal)::bigint) ELSE 0 END;
      END IF;
      v_rem_disc := GREATEST(0, v_rem_disc - v_disc_share);
      v_net := GREATEST(0, v_line_gross - v_disc_share);
      v_rate_bps := (v_ln ->> 'tax_rate_bps')::integer;

      IF NOT v_is_gst_registered OR v_rate_bps = 0 THEN
        v_taxable := v_net;
        v_ltax := 0;
      ELSIF v_tax_inclusive THEN
        v_taxable := ROUND((v_net::numeric * 10000) / (10000 + v_rate_bps))::bigint;
        v_ltax := v_net - v_taxable;
      ELSE
        v_taxable := v_net;
        v_ltax := ROUND((v_taxable::numeric * v_rate_bps) / 10000)::bigint;
      END IF;

      IF v_is_intra THEN
        v_lsgst := v_ltax / 2;
        v_lcgst := v_ltax - v_lsgst;
        v_ligst := 0;
      ELSE
        v_lcgst := 0;
        v_lsgst := 0;
        v_ligst := v_ltax;
      END IF;

      v_cgst := v_cgst + v_lcgst;
      v_sgst := v_sgst + v_lsgst;
      v_igst := v_igst + v_ligst;
      v_tax_total := v_tax_total + v_ltax;

      v_enriched := v_enriched || (v_ln || jsonb_build_object(
        'discount_paise', v_disc_share,
        'taxable_paise', v_taxable,
        'tax_paise', v_ltax,
        'cgst_paise', v_lcgst,
        'sgst_paise', v_lsgst,
        'igst_paise', v_ligst,
        'line_total_paise', CASE WHEN v_tax_inclusive OR NOT v_is_gst_registered THEN v_net ELSE v_net + v_ltax END
      ));
    END LOOP;
    v_lines := v_enriched;

    v_fixed_ship := GREATEST(0, COALESCE((v_ship.value_json ->> 'fixed_fee_paise')::bigint, 0));
    v_free_thresh := NULLIF(v_ship.value_json ->> 'free_threshold_paise', '')::bigint;
    v_net_merchandise := GREATEST(0, v_subtotal - v_discount);
    IF v_free_thresh IS NOT NULL AND v_net_merchandise >= v_free_thresh THEN
      v_shipping := 0;
      v_free_remaining := 0;
    ELSE
      v_shipping := v_fixed_ship;
      IF v_free_thresh IS NOT NULL THEN
        v_free_remaining := GREATEST(0, v_free_thresh - v_net_merchandise);
      END IF;
    END IF;

    IF v_tax_inclusive OR NOT v_is_gst_registered THEN
      v_grand := GREATEST(0, v_net_merchandise + v_shipping);
    ELSE
      v_grand := GREATEST(0, v_net_merchandise + v_tax_total + v_shipping);
    END IF;

    RETURN jsonb_build_object(
      'ready', TRUE,
      'quoted_at', NOW(),
      'expires_at', NOW() + INTERVAL '15 minutes',
      'checkout_mode', v_checkout_mode,
      'pricing_mode', CASE WHEN v_checkout_mode = 'wholesale' OR v_apply_wholesale THEN 'b2b' ELSE 'retail' END,
      'total_qty', v_total_qty,
      'wholesale_savings_paise', v_wholesale_savings,
      'currency', UPPER(COALESCE(v_gst.value_json ->> 'currency', 'INR')),
      'country', COALESCE(v_gst.value_json ->> 'country', 'India'),
      'origin_state', v_origin_state,
      'is_gst_registered', v_is_gst_registered,
      'demo_mode', v_demo_mode,
      'is_intra_state', v_is_intra,
      'tax_inclusive', v_tax_inclusive,
      'place_of_supply_city', v_pin.city,
      'place_of_supply_state', v_pin.state,
      'shipping_type', COALESCE(v_ship.value_json ->> 'shipping_type', 'fixed'),
      'fixed_fee_paise', v_fixed_ship,
      'free_threshold_paise', v_free_thresh,
      'free_shipping_remaining_paise', v_free_remaining,
      'cod_enabled', v_cod_enabled,
      'cod_available', (v_pin.cod_available AND v_cod_enabled),
      'manual_upi_enabled', v_upi_enabled,
      'live_razorpay_enabled', v_live_rp,
      'eta_min_days', v_eta_min,
      'eta_max_days', v_eta_max,
      'return_window_days', v_return_days,
      'mrp_total_paise', v_mrp_total,
      'subtotal_paise', v_subtotal,
      'discount_paise', v_discount,
      'shipping_paise', v_shipping,
      'tax_paise', v_tax_total,
      'cgst_paise', v_cgst,
      'sgst_paise', v_sgst,
      'igst_paise', v_igst,
      'total_paise', v_grand,
      'coupon_code', v_applied_coupon_code,
      'promotion_id', v_applied_promo_id,
      'lines', v_lines
    );
  END;
END;
$$;

CREATE OR REPLACE FUNCTION public.storefront_place_order(p_payload JSONB)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, extensions
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_idemp TEXT := NULLIF(trim(COALESCE(p_payload ->> 'idempotency_key', '')), '');
  v_checkout_mode TEXT := CASE WHEN LOWER(COALESCE(p_payload ->> 'checkout_mode', 'retail')) = 'wholesale' THEN 'wholesale' ELSE 'retail' END;
  v_existing RECORD;
  v_quote JSONB;
  v_gst RECORD;
  v_method TEXT := COALESCE(p_payload ->> 'payment_method', '');
  v_email TEXT := LOWER(trim(COALESCE(p_payload -> 'contact' ->> 'email', '')));
  v_phone TEXT := trim(COALESCE(p_payload -> 'contact' ->> 'phone', p_payload -> 'shipping_address' ->> 'phone', ''));
  v_full_name TEXT := trim(COALESCE(p_payload -> 'contact' ->> 'full_name', p_payload -> 'shipping_address' ->> 'recipient_name', ''));
  v_billing_gstin TEXT := CASE WHEN LOWER(COALESCE(p_payload ->> 'checkout_mode', 'retail')) = 'wholesale'
    THEN NULLIF(UPPER(trim(COALESCE(p_payload ->> 'billing_gstin', ''))), '')
    ELSE NULL END;
  v_customer_id UUID;
  v_raw_token TEXT := NULL;
  v_token_hash TEXT := NULL;
  v_order_id UUID;
  v_order_number TEXT;
  v_payment_id UUID;
  v_res_exp TIMESTAMPTZ := NULL;
  v_ln JSONB;
  v_qty_needed INTEGER;
  v_bal RECORD;
  v_take INTEGER;
  v_inv_number TEXT;
  v_inv_id UUID;
  v_fg_id UUID;
  v_oi_id UUID;
  v_cost_basis BIGINT;
  v_issuer_name TEXT;
  v_inv_prefix TEXT;
  v_is_demo BOOLEAN := TRUE;
BEGIN
  IF v_idemp IS NOT NULL THEN
    SELECT id, order_number, order_status, payment_status, total_paise, reservation_expires_at
    INTO v_existing
    FROM public.orders WHERE idempotency_key = v_idemp;
    IF FOUND THEN
      RETURN jsonb_build_object(
        'duplicate', TRUE,
        'order_id', v_existing.id,
        'order_number', v_existing.order_number,
        'order_status', v_existing.order_status,
        'payment_status', v_existing.payment_status,
        'total_paise', v_existing.total_paise,
        'reservation_expires_at', v_existing.reservation_expires_at
      );
    END IF;
  END IF;

  IF v_method NOT IN ('cod', 'razorpay_manual_upi') THEN
    RAISE EXCEPTION 'Unsupported payment method %', v_method;
  END IF;

  v_quote := public.storefront_quote_checkout(jsonb_build_object(
    'checkout_mode', v_checkout_mode,
    'items', p_payload -> 'items',
    'pincode', p_payload -> 'shipping_address' ->> 'pincode',
    'state', p_payload -> 'shipping_address' ->> 'state',
    'coupon_code', p_payload ->> 'coupon_code'
  ));

  IF NOT COALESCE((v_quote ->> 'ready')::boolean, FALSE) THEN
    RAISE EXCEPTION '%', COALESCE(v_quote ->> 'blocker', 'Checkout configuration incomplete');
  END IF;

  IF v_method = 'cod' AND NOT COALESCE((v_quote ->> 'cod_available')::boolean, FALSE) THEN
    RAISE EXCEPTION 'Cash on Delivery is unavailable for PIN code % or disabled in store settings', p_payload -> 'shipping_address' ->> 'pincode';
  END IF;

  IF v_method = 'razorpay_manual_upi' AND NOT COALESCE((v_quote ->> 'manual_upi_enabled')::boolean, TRUE) THEN
    RAISE EXCEPTION 'Manual UPI checkout is currently disabled in Store Settings';
  END IF;

  IF trim(COALESCE(p_payload -> 'shipping_address' ->> 'line1', '')) = ''
     OR trim(COALESCE(p_payload -> 'shipping_address' ->> 'city', '')) = ''
     OR trim(COALESCE(p_payload -> 'shipping_address' ->> 'state', '')) = ''
     OR trim(COALESCE(p_payload -> 'shipping_address' ->> 'recipient_name', '')) = ''
     OR v_phone = '' THEN
    RAISE EXCEPTION 'Complete recipient name, phone, address line, city, and state are required';
  END IF;

  SELECT * INTO v_gst FROM public.settings WHERE key = 'gst_config';
  v_is_demo := COALESCE((v_quote ->> 'demo_mode')::boolean, TRUE);
  v_inv_prefix := COALESCE(NULLIF(v_gst.value_json ->> 'invoice_prefix', ''), CASE WHEN v_is_demo THEN 'INV-DEMO' ELSE 'INV' END);
  IF COALESCE((v_gst.value_json ->> 'is_gst_registered')::boolean, FALSE) THEN
    v_issuer_name := 'SEEKIN (GSTIN ' || COALESCE(NULLIF(v_gst.value_json ->> 'gstin', ''), 'UNVERIFIED') || CASE WHEN v_is_demo THEN ' • DEMO' ELSE '' END || ')';
  ELSE
    v_issuer_name := 'SEEKIN (Unregistered Business' || CASE WHEN v_is_demo THEN ' • DEMO Supply Receipt' ELSE ' • Supply Receipt' END || ')';
  END IF;

  IF v_uid IS NOT NULL THEN
    v_customer_id := public.storefront_ensure_customer_profile();
  ELSE
    IF v_email = '' OR position('@' IN v_email) = 0 THEN
      RAISE EXCEPTION 'Valid contact email is required for guest checkout';
    END IF;
    SELECT id INTO v_customer_id FROM public.customers WHERE LOWER(email) = v_email LIMIT 1;
    IF NOT FOUND THEN
      INSERT INTO public.customers (email, phone, full_name, customer_type, marketing_consent, status)
      VALUES (
        v_email,
        v_phone,
        COALESCE(NULLIF(v_full_name, ''), 'Guest Shopper'),
        CASE WHEN v_checkout_mode = 'wholesale' THEN 'b2b' ELSE 'guest' END,
        COALESCE((p_payload ->> 'marketing_consent')::boolean, FALSE),
        'active'
      )
      RETURNING id INTO v_customer_id;
    END IF;
    v_raw_token := encode(extensions.gen_random_bytes(24), 'hex');
    v_token_hash := encode(extensions.digest(convert_to(v_raw_token, 'UTF8'), 'sha256'), 'hex');
  END IF;

  v_order_number := 'SKN-' || to_char(NOW(), 'YYYYMMDD') || '-' || LPAD((floor(random() * 90000) + 10000)::text, 5, '0');
  IF v_method = 'razorpay_manual_upi' THEN
    v_res_exp := NOW() + INTERVAL '30 minutes';
  END IF;

  INSERT INTO public.orders (
    order_number, idempotency_key, customer_id, channel, pricing_mode,
    order_status, payment_status, fulfilment_status, place_of_supply_state,
    is_intra_state, tax_inclusive, subtotal_paise, discount_paise, shipping_paise,
    tax_paise, total_paise, coupon_code, billing_gstin, is_demo_order,
    guest_access_token_hash, reservation_expires_at, notes
  )
  VALUES (
    v_order_number, v_idemp, v_customer_id,
    CASE WHEN v_checkout_mode = 'wholesale' OR (v_quote ->> 'pricing_mode') = 'b2b' THEN 'b2b' ELSE 'website' END,
    v_quote ->> 'pricing_mode',
    CASE WHEN v_method = 'cod' THEN 'confirmed' ELSE 'pending_payment' END,
    CASE WHEN v_method = 'cod' THEN 'cod_pending' ELSE 'pending' END,
    'unfulfilled',
    v_quote ->> 'place_of_supply_state',
    (v_quote ->> 'is_intra_state')::boolean,
    (v_quote ->> 'tax_inclusive')::boolean,
    (v_quote ->> 'subtotal_paise')::bigint,
    (v_quote ->> 'discount_paise')::bigint,
    (v_quote ->> 'shipping_paise')::bigint,
    (v_quote ->> 'tax_paise')::bigint,
    (v_quote ->> 'total_paise')::bigint,
    v_quote ->> 'coupon_code',
    v_billing_gstin,
    v_is_demo,
    v_token_hash,
    v_res_exp,
    NULLIF(trim(COALESCE(p_payload ->> 'notes', '')), '')
  )
  RETURNING id INTO v_order_id;

  INSERT INTO public.order_addresses (order_id, address_type, recipient_name, phone, line1, line2, city, state, pincode)
  VALUES (
    v_order_id, 'shipping',
    trim(p_payload -> 'shipping_address' ->> 'recipient_name'),
    v_phone,
    trim(p_payload -> 'shipping_address' ->> 'line1'),
    NULLIF(trim(COALESCE(p_payload -> 'shipping_address' ->> 'line2', '')), ''),
    trim(p_payload -> 'shipping_address' ->> 'city'),
    trim(p_payload -> 'shipping_address' ->> 'state'),
    trim(p_payload -> 'shipping_address' ->> 'pincode')
  );

  FOR v_ln IN SELECT value FROM jsonb_array_elements(v_quote -> 'lines') ORDER BY value ->> 'variant_id'
  LOOP
    v_qty_needed := (v_ln ->> 'qty')::integer;
    v_cost_basis := NULL;

    FOR v_bal IN
      SELECT id, location_id, on_hand_qty, reserved_qty, avg_cost_paise
      FROM public.inventory_balances
      WHERE variant_id = (v_ln ->> 'variant_id')::uuid AND (on_hand_qty - reserved_qty) > 0
      ORDER BY location_id
      FOR UPDATE
    LOOP
      EXIT WHEN v_qty_needed <= 0;
      v_take := LEAST(v_qty_needed, v_bal.on_hand_qty - v_bal.reserved_qty);
      IF v_cost_basis IS NULL THEN
        v_cost_basis := v_bal.avg_cost_paise;
      END IF;

      IF v_method = 'cod' THEN
        UPDATE public.inventory_balances
        SET on_hand_qty = on_hand_qty - v_take, updated_at = NOW()
        WHERE id = v_bal.id;

        INSERT INTO public.inventory_movements (
          variant_id, location_id, movement_type, qty_delta, unit_cost_paise,
          reference_type, reference_id, reason
        )
        VALUES (
          (v_ln ->> 'variant_id')::uuid, v_bal.location_id, 'sale', -v_take, v_bal.avg_cost_paise,
          'order', v_order_id::text, 'Storefront COD order ' || v_order_number
        );
      ELSE
        UPDATE public.inventory_balances
        SET reserved_qty = reserved_qty + v_take, updated_at = NOW()
        WHERE id = v_bal.id;

        INSERT INTO public.reservations (variant_id, location_id, reference_key, qty, status, expires_at)
        VALUES ((v_ln ->> 'variant_id')::uuid, v_bal.location_id, v_order_id::text, v_take, 'active', v_res_exp);
      END IF;

      v_qty_needed := v_qty_needed - v_take;
    END LOOP;

    IF v_qty_needed > 0 THEN
      RAISE EXCEPTION 'Insufficient concurrent stock for SKU %', v_ln ->> 'sku';
    END IF;

    IF v_cost_basis IS NULL THEN
      SELECT cost_paise INTO v_cost_basis FROM public.variants WHERE id = (v_ln ->> 'variant_id')::uuid;
    END IF;

    INSERT INTO public.fulfilment_groups (order_id, seller_id, ownership_mode, status)
    VALUES (
      v_order_id,
      NULLIF(v_ln ->> 'seller_id', '')::uuid,
      CASE WHEN NULLIF(v_ln ->> 'seller_id', '') IS NOT NULL THEN 'seller_listed' ELSE 'own_brand' END,
      'unfulfilled'
    )
    RETURNING id INTO v_fg_id;

    INSERT INTO public.order_items (
      order_id, fulfilment_group_id, product_id, variant_id, seller_id,
      sku_snapshot, product_title_snapshot, variant_label_snapshot, hsn_snapshot,
      qty, mrp_paise, unit_price_paise, discount_paise, cost_basis_paise, taxable_paise, tax_rate_bps,
      cgst_paise, sgst_paise, igst_paise, line_total_paise
    )
    VALUES (
      v_order_id, v_fg_id, (v_ln ->> 'product_id')::uuid, (v_ln ->> 'variant_id')::uuid,
      NULLIF(v_ln ->> 'seller_id', '')::uuid,
      v_ln ->> 'sku', v_ln ->> 'product_title', v_ln ->> 'variant_label', v_ln ->> 'hsn_code',
      (v_ln ->> 'qty')::integer, (v_ln ->> 'mrp_paise')::bigint, (v_ln ->> 'unit_price_paise')::bigint,
      (v_ln ->> 'discount_paise')::bigint, v_cost_basis, (v_ln ->> 'taxable_paise')::bigint, (v_ln ->> 'tax_rate_bps')::integer,
      (v_ln ->> 'cgst_paise')::bigint, (v_ln ->> 'sgst_paise')::bigint, (v_ln ->> 'igst_paise')::bigint,
      (v_ln ->> 'line_total_paise')::bigint
    )
    RETURNING id INTO v_oi_id;
  END LOOP;

  IF NULLIF(v_quote ->> 'promotion_id', '') IS NOT NULL THEN
    INSERT INTO public.coupon_redemptions (promotion_id, order_id, customer_id, discount_paise)
    VALUES ((v_quote ->> 'promotion_id')::uuid, v_order_id, v_customer_id, (v_quote ->> 'discount_paise')::bigint);

    UPDATE public.promotions
    SET used_count = used_count + 1, updated_at = NOW()
    WHERE id = (v_quote ->> 'promotion_id')::uuid;
  END IF;

  INSERT INTO public.payment_records (order_id, method, amount_paise, status, is_demo)
  VALUES (
    v_order_id,
    v_method,
    (v_quote ->> 'total_paise')::bigint,
    CASE WHEN v_method = 'cod' THEN 'cod_pending' ELSE 'pending' END,
    v_is_demo
  )
  RETURNING id INTO v_payment_id;

  IF v_method = 'cod' THEN
    v_inv_number := v_inv_prefix || '-' || to_char(NOW(), 'YYYY') || '-' || nextval('public.demo_invoice_seq')::text;
    INSERT INTO public.invoices (
      invoice_number, order_id, issuer_name, customer_gstin, place_of_supply_state,
      subtotal_paise, tax_paise, total_paise, is_demo_invoice
    )
    VALUES (
      v_inv_number, v_order_id, v_issuer_name, v_billing_gstin,
      v_quote ->> 'place_of_supply_state',
      GREATEST(0, (v_quote ->> 'subtotal_paise')::bigint - (v_quote ->> 'discount_paise')::bigint - CASE WHEN (v_quote ->> 'tax_inclusive')::boolean AND (v_quote ->> 'is_gst_registered')::boolean THEN (v_quote ->> 'tax_paise')::bigint ELSE 0 END),
      (v_quote ->> 'tax_paise')::bigint,
      (v_quote ->> 'total_paise')::bigint,
      v_is_demo
    )
    RETURNING id INTO v_inv_id;

    INSERT INTO public.invoice_items (
      invoice_id, order_item_id, sku_snapshot, description_snapshot, hsn_snapshot,
      qty, taxable_paise, cgst_paise, sgst_paise, igst_paise, line_total_paise
    )
    SELECT v_inv_id, oi.id, oi.sku_snapshot, oi.product_title_snapshot || ' — ' || oi.variant_label_snapshot,
           oi.hsn_snapshot, oi.qty, oi.taxable_paise, oi.cgst_paise, oi.sgst_paise, oi.igst_paise, oi.line_total_paise
    FROM public.order_items oi WHERE oi.order_id = v_order_id;
  END IF;

  INSERT INTO public.order_status_history (order_id, from_status, to_status, note)
  VALUES (
    v_order_id, NULL,
    CASE WHEN v_method = 'cod' THEN 'confirmed' ELSE 'pending_payment' END,
    CASE WHEN v_method = 'cod' THEN 'Storefront COD order placed' ELSE 'Awaiting manual UPI payment reference' END
  );

  INSERT INTO public.notifications (category, title, message, entity_type, entity_id, dedupe_key, channel, delivery_status)
  VALUES (
    'order',
    'New ' || CASE WHEN v_checkout_mode = 'wholesale' THEN 'Wholesale ' ELSE 'Storefront ' END || 'Order ' || v_order_number,
    'Method: ' || v_method || ' • Total paise: ' || (v_quote ->> 'total_paise'),
    'orders', v_order_id::text, 'sf-order-' || v_order_id::text, 'in_app', 'unread'
  ) ON CONFLICT (dedupe_key) DO NOTHING;

  IF v_uid IS NOT NULL AND COALESCE((p_payload ->> 'clear_cart')::boolean, TRUE) THEN
    DELETE FROM public.cart_items WHERE cart_id IN (SELECT id FROM public.carts WHERE customer_id = v_customer_id);
  END IF;

  RETURN jsonb_build_object(
    'duplicate', FALSE,
    'order_id', v_order_id,
    'order_number', v_order_number,
    'order_status', CASE WHEN v_method = 'cod' THEN 'confirmed' ELSE 'pending_payment' END,
    'payment_status', CASE WHEN v_method = 'cod' THEN 'cod_pending' ELSE 'pending' END,
    'payment_record_id', v_payment_id,
    'total_paise', (v_quote ->> 'total_paise')::bigint,
    'reservation_expires_at', v_res_exp,
    'guest_access_token', v_raw_token
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.storefront_submit_manual_upi_proof(p_payload JSONB)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, extensions
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_order_id UUID := NULLIF(p_payload ->> 'order_id', '')::uuid;
  v_token TEXT := NULLIF(trim(COALESCE(p_payload ->> 'guest_access_token', '')), '');
  v_raw_utr TEXT := trim(COALESCE(p_payload ->> 'submitted_utr', ''));
  v_norm_utr TEXT := UPPER(regexp_replace(v_raw_utr, '[^A-Za-z0-9]', '', 'g'));
  v_evidence TEXT := NULLIF(trim(COALESCE(p_payload ->> 'evidence_storage_path', '')), '');
  v_mode TEXT := COALESCE(NULLIF(p_payload ->> 'mode', ''), 'demo_simulated');
  v_order RECORD;
  v_pay RECORD;
  v_attempt INTEGER;
  v_sub_id UUID;
BEGIN
  PERFORM public.storefront_release_expired_reservations();

  IF v_order_id IS NULL THEN
    RAISE EXCEPTION 'Order ID is required';
  END IF;

  SELECT o.*, c.profile_id AS owner_profile_id
  INTO v_order
  FROM public.orders o
  LEFT JOIN public.customers c ON c.id = o.customer_id
  WHERE o.id = v_order_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Order not found';
  END IF;

  IF NOT (
    (v_uid IS NOT NULL AND v_order.owner_profile_id = v_uid)
    OR (v_token IS NOT NULL AND v_order.guest_access_token_hash = encode(extensions.digest(convert_to(v_token, 'UTF8'), 'sha256'), 'hex'))
  ) THEN
    RAISE EXCEPTION 'Forbidden: order does not belong to current customer or token';
  END IF;

  IF v_order.order_status <> 'pending_payment' THEN
    RAISE EXCEPTION 'Order % is not awaiting manual payment submission (status: %)', v_order.order_number, v_order.order_status;
  END IF;

  IF v_order.reservation_expires_at IS NOT NULL AND v_order.reservation_expires_at < NOW() THEN
    RAISE EXCEPTION 'Payment reservation window for order % has expired', v_order.order_number;
  END IF;

  IF length(v_norm_utr) < 8 OR length(v_norm_utr) > 40 THEN
    RAISE EXCEPTION 'Transaction / UTR reference must be 8–40 alphanumeric characters';
  END IF;

  IF v_evidence IS NOT NULL THEN
    IF v_uid IS NULL OR v_evidence NOT LIKE ('payment-proofs/' || v_uid::text || '/%') THEN
      RAISE EXCEPTION 'Payment proof uploads require a signed-in account and owner-scoped private path';
    END IF;
  END IF;

  IF v_mode NOT IN ('demo_simulated', 'manual_upi_live') THEN
    RAISE EXCEPTION 'Invalid submission mode';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.manual_payment_submissions m
    WHERE m.normalized_utr = v_norm_utr AND m.status IN ('pending_verification', 'verified')
  ) THEN
    RAISE EXCEPTION 'This transaction reference has already been submitted or verified';
  END IF;

  SELECT * INTO v_pay
  FROM public.payment_records
  WHERE order_id = v_order_id AND method = 'razorpay_manual_upi'
  ORDER BY recorded_at DESC
  LIMIT 1
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Manual UPI payment record missing for order %', v_order.order_number;
  END IF;

  SELECT COALESCE(MAX(attempt_number), 0) + 1 INTO v_attempt
  FROM public.manual_payment_submissions WHERE order_id = v_order_id;

  UPDATE public.payment_records
  SET status = 'pending_verification',
      provider_ref = v_norm_utr
  WHERE id = v_pay.id;

  UPDATE public.orders
  SET payment_status = 'pending',
      updated_at = NOW()
  WHERE id = v_order_id;

  INSERT INTO public.manual_payment_submissions (
    order_id, payment_record_id, customer_id, attempt_number, mode,
    expected_amount_paise, currency, submitted_utr, normalized_utr,
    evidence_storage_path, status, is_demo, expires_at
  )
  VALUES (
    v_order_id, v_pay.id, v_order.customer_id, v_attempt, v_mode,
    v_order.total_paise, 'INR', v_raw_utr, v_norm_utr,
    v_evidence, 'pending_verification', (v_mode = 'demo_simulated'), v_order.reservation_expires_at
  )
  RETURNING id INTO v_sub_id;

  INSERT INTO public.audit_logs (actor_id, action, entity_type, entity_id, reason, changes_redacted)
  VALUES (
    v_uid, 'manual_upi_proof_submitted', 'manual_payment_submissions', v_sub_id::text,
    'Customer submitted reference for verification',
    jsonb_build_object('order_id', v_order_id, 'attempt', v_attempt, 'mode', v_mode)
  );

  RETURN jsonb_build_object(
    'submission_id', v_sub_id,
    'status', 'pending_verification',
    'attempt_number', v_attempt
  );
END;
$$;

-- Admin Verification & Reconciliation RPC (§6A — requires orders:write + MFA aal2)
CREATE OR REPLACE FUNCTION public.admin_verify_manual_payment(
  p_submission_id UUID,
  p_decision TEXT,
  p_provider_tx_id TEXT DEFAULT NULL,
  p_reason TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_actor UUID := public.app_require_admin_perm('orders:write', TRUE);
  v_sub RECORD;
  v_order RECORD;
  v_pay RECORD;
  v_res RECORD;
  v_oi RECORD;
  v_bal RECORD;
  v_needed INTEGER;
  v_take INTEGER;
  v_tx TEXT := NULLIF(UPPER(regexp_replace(trim(COALESCE(p_provider_tx_id, '')), '[^A-Za-z0-9_-]', '', 'g')), '');
  v_inv_number TEXT;
  v_inv_id UUID;
BEGIN
  IF p_decision NOT IN ('approve', 'reject') THEN
    RAISE EXCEPTION 'Decision must be approve or reject';
  END IF;

  SELECT * INTO v_sub FROM public.manual_payment_submissions WHERE id = p_submission_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Manual payment submission % not found', p_submission_id;
  END IF;

  IF v_sub.status <> 'pending_verification' THEN
    RAISE EXCEPTION 'Submission % has already been processed (status: %)', p_submission_id, v_sub.status;
  END IF;

  SELECT * INTO v_order FROM public.orders WHERE id = v_sub.order_id FOR UPDATE;
  SELECT * INTO v_pay FROM public.payment_records WHERE id = v_sub.payment_record_id FOR UPDATE;

  IF p_decision = 'reject' THEN
    IF trim(COALESCE(p_reason, '')) = '' THEN
      RAISE EXCEPTION 'Rejection reason is required';
    END IF;

    UPDATE public.manual_payment_submissions
    SET status = 'rejected', reviewed_by = v_actor, reviewed_at = NOW(), review_reason = trim(p_reason)
    WHERE id = p_submission_id;

    UPDATE public.payment_records SET status = 'rejected' WHERE id = v_pay.id;
    UPDATE public.orders SET payment_status = 'failed', updated_at = NOW() WHERE id = v_order.id;

    INSERT INTO public.reconciliation_records (
      source_type, reference_id, expected_paise, settled_paise, status, notes, reconciled_by
    )
    VALUES (
      CASE WHEN v_sub.is_demo THEN 'demo_payment' ELSE 'bank_transfer' END,
      v_order.order_number || ':' || v_sub.normalized_utr,
      v_sub.expected_amount_paise, 0, 'discrepancy', trim(p_reason), v_actor
    );

    INSERT INTO public.audit_logs (actor_id, action, entity_type, entity_id, reason, changes_redacted)
    VALUES (v_actor, 'manual_payment_rejected', 'manual_payment_submissions', p_submission_id::text, trim(p_reason), jsonb_build_object('order_id', v_order.id));

    RETURN jsonb_build_object('status', 'rejected', 'order_id', v_order.id);
  END IF;

  -- Approve branch
  IF v_tx IS NULL THEN
    RAISE EXCEPTION 'Independent Razorpay transaction / UTR ID is required to approve';
  END IF;

  -- Commit active reservations OR allocate available stock safely if expired
  IF EXISTS (SELECT 1 FROM public.reservations WHERE reference_key = v_order.id::text AND status = 'active') THEN
    FOR v_res IN
      SELECT * FROM public.reservations
      WHERE reference_key = v_order.id::text AND status = 'active'
      ORDER BY variant_id, location_id
      FOR UPDATE
    LOOP
      SELECT id, on_hand_qty, reserved_qty, avg_cost_paise INTO v_bal
      FROM public.inventory_balances
      WHERE variant_id = v_res.variant_id AND location_id = v_res.location_id
      FOR UPDATE;

      UPDATE public.inventory_balances
      SET reserved_qty = GREATEST(0, reserved_qty - v_res.qty),
          on_hand_qty = on_hand_qty - v_res.qty,
          updated_at = NOW()
      WHERE id = v_bal.id;

      UPDATE public.reservations SET status = 'committed', updated_at = NOW() WHERE id = v_res.id;

      INSERT INTO public.inventory_movements (
        variant_id, location_id, movement_type, qty_delta, unit_cost_paise,
        reference_type, reference_id, reason, actor_id
      )
      VALUES (
        v_res.variant_id, v_res.location_id, 'sale', -v_res.qty, v_bal.avg_cost_paise,
        'order', v_order.id::text, 'Verified manual UPI order ' || v_order.order_number, v_actor
      );
    END LOOP;
  ELSE
    FOR v_oi IN
      SELECT variant_id, qty, sku_snapshot FROM public.order_items WHERE order_id = v_order.id ORDER BY variant_id
    LOOP
      v_needed := v_oi.qty;
      FOR v_bal IN
        SELECT id, location_id, on_hand_qty, reserved_qty, avg_cost_paise
        FROM public.inventory_balances
        WHERE variant_id = v_oi.variant_id AND (on_hand_qty - reserved_qty) > 0
        ORDER BY location_id
        FOR UPDATE
      LOOP
        EXIT WHEN v_needed <= 0;
        v_take := LEAST(v_needed, v_bal.on_hand_qty - v_bal.reserved_qty);

        UPDATE public.inventory_balances SET on_hand_qty = on_hand_qty - v_take, updated_at = NOW() WHERE id = v_bal.id;
        INSERT INTO public.inventory_movements (
          variant_id, location_id, movement_type, qty_delta, unit_cost_paise,
          reference_type, reference_id, reason, actor_id
        )
        VALUES (
          v_oi.variant_id, v_bal.location_id, 'sale', -v_take, v_bal.avg_cost_paise,
          'order', v_order.id::text, 'Verified late manual UPI order ' || v_order.order_number, v_actor
        );
        v_needed := v_needed - v_take;
      END LOOP;

      IF v_needed > 0 THEN
        RAISE EXCEPTION 'Insufficient stock on late verification for SKU % — handle as discrepancy/refund', v_oi.sku_snapshot;
      END IF;
    END LOOP;
  END IF;

  UPDATE public.manual_payment_submissions
  SET status = 'verified', provider_tx_id = v_tx, reviewed_by = v_actor, reviewed_at = NOW(),
      review_reason = COALESCE(NULLIF(trim(p_reason), ''), 'Verified by Admin')
  WHERE id = p_submission_id;

  UPDATE public.payment_records
  SET status = 'captured', provider_ref = v_tx, recorded_by = v_actor, recorded_at = NOW()
  WHERE id = v_pay.id;

  UPDATE public.orders
  SET payment_status = 'captured', order_status = 'confirmed', updated_at = NOW()
  WHERE id = v_order.id;

  IF NOT EXISTS (SELECT 1 FROM public.invoices WHERE order_id = v_order.id) THEN
    v_inv_number := 'INV-DEMO-' || to_char(NOW(), 'YYYY') || '-' || nextval('public.demo_invoice_seq')::text;
    INSERT INTO public.invoices (
      invoice_number, order_id, issuer_name, customer_gstin, place_of_supply_state,
      subtotal_paise, tax_paise, total_paise, is_demo_invoice
    )
    VALUES (
      v_inv_number, v_order.id, 'SEEKIN (DEMO Platform)', v_order.billing_gstin, v_order.place_of_supply_state,
      GREATEST(0, v_order.subtotal_paise - v_order.discount_paise - CASE WHEN v_order.tax_inclusive THEN v_order.tax_paise ELSE 0 END),
      v_order.tax_paise, v_order.total_paise, TRUE
    )
    RETURNING id INTO v_inv_id;

    INSERT INTO public.invoice_items (
      invoice_id, order_item_id, sku_snapshot, description_snapshot, hsn_snapshot,
      qty, taxable_paise, cgst_paise, sgst_paise, igst_paise, line_total_paise
    )
    SELECT v_inv_id, oi.id, oi.sku_snapshot, oi.product_title_snapshot || ' — ' || oi.variant_label_snapshot,
           oi.hsn_snapshot, oi.qty, oi.taxable_paise, oi.cgst_paise, oi.sgst_paise, oi.igst_paise, oi.line_total_paise
    FROM public.order_items oi WHERE oi.order_id = v_order.id;
  END IF;

  INSERT INTO public.order_status_history (order_id, from_status, to_status, note, actor_id)
  VALUES (v_order.id, v_order.order_status, 'confirmed', 'Manual UPI verified (' || v_tx || ')', v_actor);

  INSERT INTO public.reconciliation_records (
    source_type, reference_id, expected_paise, settled_paise, status, notes, reconciled_by
  )
  VALUES (
    CASE WHEN v_sub.is_demo THEN 'demo_payment' ELSE 'bank_transfer' END,
    v_tx, v_sub.expected_amount_paise, v_sub.expected_amount_paise, 'matched',
    'Verified for order ' || v_order.order_number, v_actor
  );

  INSERT INTO public.audit_logs (actor_id, action, entity_type, entity_id, reason, changes_redacted)
  VALUES (v_actor, 'manual_payment_verified', 'manual_payment_submissions', p_submission_id::text, v_tx, jsonb_build_object('order_id', v_order.id, 'amount_paise', v_sub.expected_amount_paise));

  RETURN jsonb_build_object('status', 'verified', 'order_id', v_order.id, 'provider_tx_id', v_tx);
END;
$$;

-- ============================================================================
-- SECTION 8: GUEST ORDER LOOKUP, SELF-CANCEL, 7-DAY RETURNS & REVIEW SUBMIT
-- ============================================================================
CREATE OR REPLACE FUNCTION public.storefront_lookup_guest_order(p_order_number TEXT, p_access_token TEXT)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_order RECORD;
  v_hash TEXT;
BEGIN
  IF NULLIF(trim(COALESCE(p_order_number, '')), '') IS NULL
     OR NULLIF(trim(COALESCE(p_access_token, '')), '') IS NULL THEN
    RETURN NULL;
  END IF;

  v_hash := encode(extensions.digest(convert_to(trim(p_access_token), 'UTF8'), 'sha256'), 'hex');
  SELECT * INTO v_order
  FROM public.orders
  WHERE order_number = trim(p_order_number)
    AND guest_access_token_hash = v_hash
  LIMIT 1;

  IF NOT FOUND THEN
    RETURN NULL;
  END IF;

  RETURN jsonb_build_object(
    'order', jsonb_build_object(
      'id', v_order.id, 'order_number', v_order.order_number, 'order_status', v_order.order_status,
      'payment_status', v_order.payment_status, 'fulfilment_status', v_order.fulfilment_status,
      'subtotal_paise', v_order.subtotal_paise, 'discount_paise', v_order.discount_paise,
      'shipping_paise', v_order.shipping_paise, 'tax_paise', v_order.tax_paise, 'total_paise', v_order.total_paise,
      'place_of_supply_state', v_order.place_of_supply_state, 'tax_inclusive', v_order.tax_inclusive,
      'reservation_expires_at', v_order.reservation_expires_at, 'is_demo_order', v_order.is_demo_order,
      'created_at', v_order.created_at
    ),
    'items', COALESCE((SELECT jsonb_agg(row_to_json(oi)) FROM public.order_items oi WHERE oi.order_id = v_order.id), '[]'::jsonb),
    'shipping_address', (SELECT row_to_json(oa) FROM public.order_addresses oa WHERE oa.order_id = v_order.id AND oa.address_type = 'shipping' LIMIT 1),
    'payments', COALESCE((SELECT jsonb_agg(jsonb_build_object('id', pr.id, 'method', pr.method, 'status', pr.status, 'amount_paise', pr.amount_paise, 'provider_ref', pr.provider_ref, 'is_demo', pr.is_demo, 'recorded_at', pr.recorded_at)) FROM public.payment_records pr WHERE pr.order_id = v_order.id), '[]'::jsonb),
    'manual_submissions', COALESCE((SELECT jsonb_agg(jsonb_build_object('id', ms.id, 'attempt_number', ms.attempt_number, 'submitted_utr', ms.submitted_utr, 'status', ms.status, 'review_reason', ms.review_reason, 'submitted_at', ms.submitted_at) ORDER BY ms.attempt_number DESC) FROM public.manual_payment_submissions ms WHERE ms.order_id = v_order.id), '[]'::jsonb),
    'history', COALESCE((SELECT jsonb_agg(jsonb_build_object('from_status', oh.from_status, 'to_status', oh.to_status, 'note', oh.note, 'created_at', oh.created_at) ORDER BY oh.created_at ASC) FROM public.order_status_history oh WHERE oh.order_id = v_order.id), '[]'::jsonb),
    'shipments', COALESCE((SELECT jsonb_agg(row_to_json(s)) FROM public.shipments s WHERE s.order_id = v_order.id), '[]'::jsonb),
    'invoices', COALESCE((SELECT jsonb_agg(jsonb_build_object('id', inv.id, 'invoice_number', inv.invoice_number, 'issuer_name', inv.issuer_name, 'place_of_supply_state', inv.place_of_supply_state, 'subtotal_paise', inv.subtotal_paise, 'tax_paise', inv.tax_paise, 'total_paise', inv.total_paise, 'is_demo_invoice', inv.is_demo_invoice, 'issued_at', inv.issued_at)) FROM public.invoices inv WHERE inv.order_id = v_order.id), '[]'::jsonb)
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.storefront_cancel_order(
  p_order_id UUID,
  p_reason TEXT,
  p_guest_access_token TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, extensions
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_order RECORD;
  v_res RECORD;
  v_mov RECORD;
BEGIN
  SELECT o.*, c.profile_id AS owner_profile_id
  INTO v_order
  FROM public.orders o
  LEFT JOIN public.customers c ON c.id = o.customer_id
  WHERE o.id = p_order_id
  FOR UPDATE;

  IF NOT FOUND THEN RAISE EXCEPTION 'Order not found'; END IF;

  IF NOT (
    (v_uid IS NOT NULL AND v_order.owner_profile_id = v_uid)
    OR (p_guest_access_token IS NOT NULL AND v_order.guest_access_token_hash = encode(extensions.digest(convert_to(trim(p_guest_access_token), 'UTF8'), 'sha256'), 'hex'))
  ) THEN
    RAISE EXCEPTION 'Forbidden';
  END IF;

  IF v_order.order_status NOT IN ('pending_payment', 'confirmed') THEN
    RAISE EXCEPTION 'Order cannot be cancelled at status %', v_order.order_status;
  END IF;

  -- Release active reservations if any
  FOR v_res IN
    SELECT * FROM public.reservations WHERE reference_key = p_order_id::text AND status = 'active' FOR UPDATE
  LOOP
    UPDATE public.inventory_balances
    SET reserved_qty = GREATEST(0, reserved_qty - v_res.qty), updated_at = NOW()
    WHERE variant_id = v_res.variant_id AND location_id = v_res.location_id;

    UPDATE public.reservations SET status = 'released', updated_at = NOW() WHERE id = v_res.id;
  END LOOP;

  -- Reverse deducted sale movements if order had already deducted on_hand_qty (e.g. COD confirmed)
  FOR v_mov IN
    SELECT variant_id, location_id, ABS(qty_delta)::int AS qty, unit_cost_paise
    FROM public.inventory_movements
    WHERE reference_type = 'order' AND reference_id = p_order_id::text AND movement_type = 'sale'
  LOOP
    UPDATE public.inventory_balances
    SET on_hand_qty = on_hand_qty + v_mov.qty, updated_at = NOW()
    WHERE variant_id = v_mov.variant_id AND location_id = v_mov.location_id;

    INSERT INTO public.inventory_movements (
      variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, reference_id, reason, actor_id
    )
    VALUES (
      v_mov.variant_id, v_mov.location_id, 'return_restock', v_mov.qty, v_mov.unit_cost_paise,
      'order_cancel', p_order_id::text, 'Customer cancellation restock: ' || COALESCE(NULLIF(trim(p_reason), ''), 'User request'), v_uid
    );
  END LOOP;

  UPDATE public.orders
  SET order_status = 'cancelled',
      fulfilment_status = 'cancelled',
      payment_status = CASE WHEN payment_status IN ('pending', 'cod_pending') THEN 'failed' ELSE payment_status END,
      updated_at = NOW()
  WHERE id = p_order_id;

  UPDATE public.payment_records
  SET status = 'failed'
  WHERE order_id = p_order_id AND status IN ('pending', 'pending_verification', 'cod_pending');

  UPDATE public.manual_payment_submissions
  SET status = 'expired', review_reason = 'Order cancelled by customer'
  WHERE order_id = p_order_id AND status = 'pending_verification';

  INSERT INTO public.order_status_history (order_id, from_status, to_status, note, actor_id)
  VALUES (p_order_id, v_order.order_status, 'cancelled', COALESCE(NULLIF(trim(p_reason), ''), 'Cancelled by customer'), v_uid);

  RETURN jsonb_build_object('order_id', p_order_id, 'order_status', 'cancelled');
END;
$$;

CREATE OR REPLACE FUNCTION public.storefront_request_return(
  p_order_id UUID,
  p_return_type TEXT,
  p_reason TEXT,
  p_items JSONB,
  p_guest_access_token TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, extensions
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_order RECORD;
  v_ret_id UUID;
  v_item JSONB;
  v_oi RECORD;
  v_req_qty INTEGER;
BEGIN
  IF p_return_type NOT IN ('return_refund', 'size_exchange', 'exchange') THEN
    RAISE EXCEPTION 'Invalid return type';
  END IF;
  IF trim(COALESCE(p_reason, '')) = '' THEN
    RAISE EXCEPTION 'Return reason is required';
  END IF;

  SELECT o.*, c.profile_id AS owner_profile_id
  INTO v_order
  FROM public.orders o
  LEFT JOIN public.customers c ON c.id = o.customer_id
  WHERE o.id = p_order_id
  FOR UPDATE;

  IF NOT FOUND THEN RAISE EXCEPTION 'Order not found'; END IF;
  IF NOT (
    (v_uid IS NOT NULL AND v_order.owner_profile_id = v_uid)
    OR (p_guest_access_token IS NOT NULL AND v_order.guest_access_token_hash = encode(extensions.digest(convert_to(trim(p_guest_access_token), 'UTF8'), 'sha256'), 'hex'))
  ) THEN
    RAISE EXCEPTION 'Forbidden';
  END IF;

  IF v_order.order_status <> 'delivered' THEN
    RAISE EXCEPTION 'Returns can only be requested for delivered orders';
  END IF;

  IF NOW() > v_order.updated_at + INTERVAL '7 days' THEN
    RAISE EXCEPTION '7-day return/exchange window has elapsed';
  END IF;

  INSERT INTO public.returns (order_id, customer_id, return_type, status, reason)
  VALUES (p_order_id, v_order.customer_id, p_return_type, 'requested', trim(p_reason))
  RETURNING id INTO v_ret_id;

  FOR v_item IN SELECT value FROM jsonb_array_elements(p_items)
  LOOP
    v_req_qty := COALESCE((v_item ->> 'qty')::integer, 0);
    SELECT * INTO v_oi FROM public.order_items WHERE id = (v_item ->> 'order_item_id')::uuid AND order_id = p_order_id;
    IF NOT FOUND OR v_req_qty <= 0 OR v_req_qty > v_oi.qty THEN
      RAISE EXCEPTION 'Invalid return item quantity';
    END IF;
    INSERT INTO public.return_items (return_id, order_item_id, qty, inspection_outcome)
    VALUES (v_ret_id, v_oi.id, v_req_qty, 'pending');
  END LOOP;

  UPDATE public.orders SET order_status = 'return_requested', updated_at = NOW() WHERE id = p_order_id;

  INSERT INTO public.notifications (category, title, message, entity_type, entity_id, dedupe_key)
  VALUES ('return', 'Return Requested: ' || v_order.order_number, trim(p_reason), 'returns', v_ret_id::text, 'ret-req-' || v_ret_id::text)
  ON CONFLICT (dedupe_key) DO NOTHING;

  RETURN v_ret_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.storefront_submit_review(
  p_product_id UUID,
  p_rating INTEGER,
  p_title TEXT,
  p_body TEXT
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_cid UUID := public.storefront_ensure_customer_profile();
  v_verified BOOLEAN;
  v_rev_id UUID;
BEGIN
  IF p_rating < 1 OR p_rating > 5 THEN
    RAISE EXCEPTION 'Rating must be between 1 and 5';
  END IF;
  IF length(trim(COALESCE(p_body, ''))) < 10 THEN
    RAISE EXCEPTION 'Review body must be at least 10 characters';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.reviews
    WHERE product_id = p_product_id AND customer_id = v_cid AND is_demo_review = FALSE
  ) THEN
    RAISE EXCEPTION 'You have already submitted a review for this product';
  END IF;

  SELECT EXISTS (
    SELECT 1 FROM public.order_items oi
    JOIN public.orders o ON o.id = oi.order_id
    WHERE o.customer_id = v_cid AND oi.product_id = p_product_id AND o.order_status IN ('delivered', 'return_requested', 'returned')
  ) INTO v_verified;

  INSERT INTO public.reviews (
    product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status
  )
  VALUES (
    p_product_id, v_cid, p_rating, NULLIF(trim(COALESCE(p_title, '')), ''), trim(p_body), v_verified, FALSE, 'pending'
  )
  RETURNING id INTO v_rev_id;

  RETURN v_rev_id;
END;
$$;

-- ============================================================================
-- SECTION 9: GRANTS, RLS POLICIES & STORAGE SCOPING
-- ============================================================================
GRANT USAGE ON SCHEMA public TO anon, authenticated;

-- Least-privilege table SELECT grants for non-sensitive public tables
GRANT SELECT ON public.brands, public.categories, public.product_types, public.activities,
  public.size_charts, public.option_types, public.option_values, public.product_media,
  public.banners, public.content_sections, public.settings TO anon;

-- Explicit authenticated privileges on new Phase 2 tables (strictly gated by RLS)
GRANT SELECT, INSERT, UPDATE, DELETE ON public.carts, public.cart_items, public.wishlists, public.wishlist_items TO authenticated;
GRANT SELECT ON public.manual_payment_submissions TO authenticated;

-- Note: variants & inventory_balances intentionally remain admin-only on direct table queries
-- to protect cost_paise and avg_cost_paise; storefront reads via SECURITY DEFINER RPCs above.

REVOKE ALL ON FUNCTION public.app_validate_store_settings(JSONB, JSONB, JSONB) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.app_inspect_checkout_settings() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.admin_confirm_store_settings(JSONB) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.storefront_get_home_payload() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.storefront_browse_products(JSONB) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.storefront_get_product_detail(TEXT) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.storefront_check_pincode(TEXT) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.storefront_resolve_variants(UUID[]) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.storefront_quote_checkout(JSONB) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.storefront_place_order(JSONB) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.storefront_submit_manual_upi_proof(JSONB) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.storefront_lookup_guest_order(TEXT, TEXT) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.storefront_cancel_order(UUID, TEXT, TEXT) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.storefront_request_return(UUID, TEXT, TEXT, JSONB, TEXT) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.storefront_ensure_customer_profile() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.storefront_sync_cart(JSONB, TEXT) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.storefront_sync_wishlist(JSONB, TEXT) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.storefront_get_public_offers() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.storefront_submit_review(UUID, INTEGER, TEXT, TEXT) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.admin_verify_manual_payment(UUID, TEXT, TEXT, TEXT) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.app_current_customer_id() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.app_is_approved_b2b() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.storefront_release_expired_reservations() FROM PUBLIC;

GRANT EXECUTE ON FUNCTION public.app_inspect_checkout_settings() TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.storefront_get_home_payload() TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.storefront_browse_products(JSONB) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.storefront_get_product_detail(TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.storefront_check_pincode(TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.storefront_resolve_variants(UUID[]) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.storefront_quote_checkout(JSONB) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.storefront_place_order(JSONB) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.storefront_submit_manual_upi_proof(JSONB) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.storefront_lookup_guest_order(TEXT, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.storefront_cancel_order(UUID, TEXT, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.storefront_request_return(UUID, TEXT, TEXT, JSONB, TEXT) TO anon, authenticated;

GRANT EXECUTE ON FUNCTION public.storefront_get_public_offers() TO anon, authenticated;

GRANT EXECUTE ON FUNCTION public.admin_confirm_store_settings(JSONB) TO authenticated;
GRANT EXECUTE ON FUNCTION public.storefront_ensure_customer_profile() TO authenticated;
GRANT EXECUTE ON FUNCTION public.storefront_sync_cart(JSONB, TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.storefront_sync_wishlist(JSONB, TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.storefront_submit_review(UUID, INTEGER, TEXT, TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_verify_manual_payment(UUID, TEXT, TEXT, TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.app_current_customer_id() TO authenticated;
GRANT EXECUTE ON FUNCTION public.app_is_approved_b2b() TO authenticated;

-- Enable RLS on new Phase 2 tables
ALTER TABLE public.carts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.cart_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.wishlists ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.wishlist_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.manual_payment_submissions ENABLE ROW LEVEL SECURITY;

-- Public read policies on non-sensitive storefront metadata
DROP POLICY IF EXISTS brands_public_select ON public.brands;
CREATE POLICY brands_public_select ON public.brands FOR SELECT TO anon, authenticated USING (is_active = TRUE);

DROP POLICY IF EXISTS categories_public_select ON public.categories;
CREATE POLICY categories_public_select ON public.categories FOR SELECT TO anon, authenticated USING (is_active = TRUE);

DROP POLICY IF EXISTS product_types_public_select ON public.product_types;
CREATE POLICY product_types_public_select ON public.product_types FOR SELECT TO anon, authenticated USING (TRUE);

DROP POLICY IF EXISTS activities_public_select ON public.activities;
CREATE POLICY activities_public_select ON public.activities FOR SELECT TO anon, authenticated USING (is_active = TRUE);

DROP POLICY IF EXISTS banners_public_select ON public.banners;
CREATE POLICY banners_public_select ON public.banners FOR SELECT TO anon, authenticated
  USING (is_active = TRUE AND (starts_at IS NULL OR starts_at <= NOW()) AND (ends_at IS NULL OR ends_at > NOW()));

DROP POLICY IF EXISTS content_sections_public_select ON public.content_sections;
CREATE POLICY content_sections_public_select ON public.content_sections FOR SELECT TO anon, authenticated USING (is_published = TRUE);

DROP POLICY IF EXISTS settings_public_select ON public.settings;
CREATE POLICY settings_public_select ON public.settings FOR SELECT TO anon, authenticated USING (is_public_safe = TRUE);

-- Customer ownership policies
DROP POLICY IF EXISTS customers_self_select ON public.customers;
CREATE POLICY customers_self_select ON public.customers FOR SELECT TO authenticated
  USING (profile_id = auth.uid());

DROP POLICY IF EXISTS customers_self_update ON public.customers;
CREATE POLICY customers_self_update ON public.customers FOR UPDATE TO authenticated
  USING (profile_id = auth.uid())
  WITH CHECK (profile_id = auth.uid());

DROP POLICY IF EXISTS addresses_self_all ON public.addresses;
CREATE POLICY addresses_self_all ON public.addresses FOR ALL TO authenticated
  USING (customer_id = public.app_current_customer_id())
  WITH CHECK (customer_id = public.app_current_customer_id());

DROP POLICY IF EXISTS business_accounts_self_select ON public.business_accounts;
CREATE POLICY business_accounts_self_select ON public.business_accounts FOR SELECT TO authenticated
  USING (customer_id = public.app_current_customer_id());

DROP POLICY IF EXISTS carts_self_all ON public.carts;
CREATE POLICY carts_self_all ON public.carts FOR ALL TO authenticated
  USING (customer_id = public.app_current_customer_id())
  WITH CHECK (customer_id = public.app_current_customer_id());

DROP POLICY IF EXISTS cart_items_self_all ON public.cart_items;
CREATE POLICY cart_items_self_all ON public.cart_items FOR ALL TO authenticated
  USING (cart_id IN (SELECT id FROM public.carts WHERE customer_id = public.app_current_customer_id()))
  WITH CHECK (cart_id IN (SELECT id FROM public.carts WHERE customer_id = public.app_current_customer_id()));

DROP POLICY IF EXISTS wishlists_self_all ON public.wishlists;
CREATE POLICY wishlists_self_all ON public.wishlists FOR ALL TO authenticated
  USING (customer_id = public.app_current_customer_id())
  WITH CHECK (customer_id = public.app_current_customer_id());

DROP POLICY IF EXISTS wishlist_items_self_all ON public.wishlist_items;
CREATE POLICY wishlist_items_self_all ON public.wishlist_items FOR ALL TO authenticated
  USING (wishlist_id IN (SELECT id FROM public.wishlists WHERE customer_id = public.app_current_customer_id()))
  WITH CHECK (wishlist_id IN (SELECT id FROM public.wishlists WHERE customer_id = public.app_current_customer_id()));

DROP POLICY IF EXISTS orders_self_select ON public.orders;
CREATE POLICY orders_self_select ON public.orders FOR SELECT TO authenticated
  USING (customer_id = public.app_current_customer_id());

DROP POLICY IF EXISTS order_items_self_select ON public.order_items;
CREATE POLICY order_items_self_select ON public.order_items FOR SELECT TO authenticated
  USING (order_id IN (SELECT id FROM public.orders WHERE customer_id = public.app_current_customer_id()));

DROP POLICY IF EXISTS order_addresses_self_select ON public.order_addresses;
CREATE POLICY order_addresses_self_select ON public.order_addresses FOR SELECT TO authenticated
  USING (order_id IN (SELECT id FROM public.orders WHERE customer_id = public.app_current_customer_id()));

DROP POLICY IF EXISTS order_history_self_select ON public.order_status_history;
CREATE POLICY order_history_self_select ON public.order_status_history FOR SELECT TO authenticated
  USING (order_id IN (SELECT id FROM public.orders WHERE customer_id = public.app_current_customer_id()));

DROP POLICY IF EXISTS payment_records_self_select ON public.payment_records;
CREATE POLICY payment_records_self_select ON public.payment_records FOR SELECT TO authenticated
  USING (order_id IN (SELECT id FROM public.orders WHERE customer_id = public.app_current_customer_id()));

DROP POLICY IF EXISTS shipments_self_select ON public.shipments;
CREATE POLICY shipments_self_select ON public.shipments FOR SELECT TO authenticated
  USING (order_id IN (SELECT id FROM public.orders WHERE customer_id = public.app_current_customer_id()));

DROP POLICY IF EXISTS tracking_events_self_select ON public.tracking_events;
CREATE POLICY tracking_events_self_select ON public.tracking_events FOR SELECT TO authenticated
  USING (shipment_id IN (SELECT s.id FROM public.shipments s JOIN public.orders o ON o.id = s.order_id WHERE o.customer_id = public.app_current_customer_id()));

DROP POLICY IF EXISTS invoices_self_select ON public.invoices;
CREATE POLICY invoices_self_select ON public.invoices FOR SELECT TO authenticated
  USING (order_id IN (SELECT id FROM public.orders WHERE customer_id = public.app_current_customer_id()));

DROP POLICY IF EXISTS invoice_items_self_select ON public.invoice_items;
CREATE POLICY invoice_items_self_select ON public.invoice_items FOR SELECT TO authenticated
  USING (invoice_id IN (SELECT i.id FROM public.invoices i JOIN public.orders o ON o.id = i.order_id WHERE o.customer_id = public.app_current_customer_id()));

DROP POLICY IF EXISTS returns_self_select ON public.returns;
CREATE POLICY returns_self_select ON public.returns FOR SELECT TO authenticated
  USING (customer_id = public.app_current_customer_id());

DROP POLICY IF EXISTS return_items_self_select ON public.return_items;
CREATE POLICY return_items_self_select ON public.return_items FOR SELECT TO authenticated
  USING (return_id IN (SELECT id FROM public.returns WHERE customer_id = public.app_current_customer_id()));

DROP POLICY IF EXISTS manual_pay_sub_self_or_admin_select ON public.manual_payment_submissions;
CREATE POLICY manual_pay_sub_self_or_admin_select ON public.manual_payment_submissions FOR SELECT TO authenticated
  USING (customer_id = public.app_current_customer_id() OR public.app_has_permission('orders:read'));

-- Owner-scoped customer upload/read in private-documents storage bucket for manual UPI proofs
DROP POLICY IF EXISTS seekin_private_docs_customer_proof_insert ON storage.objects;
CREATE POLICY seekin_private_docs_customer_proof_insert
  ON storage.objects FOR INSERT TO authenticated
  WITH CHECK (
    bucket_id = 'private-documents'
    AND (storage.foldername(name))[1] = 'payment-proofs'
    AND (storage.foldername(name))[2] = auth.uid()::text
  );

DROP POLICY IF EXISTS seekin_private_docs_customer_proof_select ON storage.objects;
CREATE POLICY seekin_private_docs_customer_proof_select
  ON storage.objects FOR SELECT TO authenticated
  USING (
    bucket_id = 'private-documents'
    AND (
      public.app_has_permission('orders:read')
      OR public.app_has_permission('sellers:read')
      OR (
        (storage.foldername(name))[1] = 'payment-proofs'
        AND (storage.foldername(name))[2] = auth.uid()::text
      )
    )
  );

-- Record Phase 2 schema version cleanly
INSERT INTO public.schema_versions (version, description)
VALUES ('2.0.0-phase2', 'Phase 2 Customer Storefront, Cart/Wishlist, Guest Lookup, Trusted Checkout & Manual Razorpay UPI Verification')
ON CONFLICT (version) DO UPDATE SET description = EXCLUDED.description, applied_at = NOW();

COMMIT;

-- ============================================================================
-- SECTION 10: READ-ONLY VERIFICATION QUERIES (RUN AFTER COMMIT & PASTE OUTPUT)
-- ============================================================================
-- 10.1 Verify schema versions:
-- SELECT * FROM public.schema_versions ORDER BY applied_at;
--
-- 10.2 Verify RLS is enabled on all public tables (expect 72 tables, all rowsecurity = true):
-- SELECT count(*) AS total_tables, count(*) FILTER (WHERE rowsecurity) AS rls_enabled
-- FROM pg_tables WHERE schemaname = 'public';
--
-- 10.3 Verify public storefront RPCs exist:
-- SELECT routine_name FROM information_schema.routines
-- WHERE routine_schema = 'public' AND (routine_name LIKE 'storefront_%' OR routine_name = 'admin_verify_manual_payment')
-- ORDER BY routine_name;
