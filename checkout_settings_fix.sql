-- ============================================================================
-- SEEKIN — Consolidated Store Settings, GST, Shipping & Checkout Fix
-- File: checkout_settings_fix.sql
-- Version: 2.1.0-checkout-settings
-- Target DB: Existing Supabase project with database_setup.sql + database_phase2_storefront.sql
-- Guarantee: Non-destructive, idempotent, preserves all existing products, orders,
--            customers, inventory, and administrator accounts. Does NOT reset DB
--            or drop tables, and NEVER blindly forces is_configured = TRUE.
-- ============================================================================

BEGIN;

-- ============================================================================
-- 1. SCHEMA GUARD: Ensure canonical settings rows exist without overwriting
--    any Owner-confirmed configuration already saved in public.settings.
-- ============================================================================
INSERT INTO public.settings (key, value_json, is_configured, is_public_safe, description) VALUES
  (
    'store_identity',
    '{"brand":"SEEKIN","tagline":"Best or Nothing","currency":"INR","country":"India","locale":"en-IN","timezone":"Asia/Kolkata"}'::jsonb,
    TRUE,
    TRUE,
    'Core brand identity'
  ),
  (
    'gst_config',
    '{"currency":"INR","country":"India","is_gst_registered":false,"gstin":null,"origin_state":null,"tax_inclusive":true,"demo_mode":true,"rounding_mode":"half_up","invoice_prefix":"INV-DEMO","multi_seller_issuer":"platform_demo"}'::jsonb,
    FALSE,
    FALSE,
    'Requires owner confirmation before tax/invoice issuance'
  ),
  (
    'shipping_config',
    '{"currency":"INR","country":"India","shipping_type":"fixed","fixed_fee_paise":null,"per_order_basis":true,"free_threshold_paise":null,"eta_min_days":null,"eta_max_days":null,"pickup_address":null,"cod_enabled":true,"manual_upi_enabled":true,"live_razorpay_enabled":false,"demo_mode":true}'::jsonb,
    FALSE,
    FALSE,
    'Requires fixed fee, delivery window, payment modes & pickup confirmation before checkout'
  ),
  (
    'return_policy',
    '{"window_days":7,"unused_with_tags":true,"exclusions_confirmed":false,"exchange_supported":true,"demo_mode":true}'::jsonb,
    FALSE,
    TRUE,
    '7-day base policy; exclusions require owner confirmation'
  ),
  (
    'commercial_rules',
    '{"coupon_stacking":false,"default_seller_commission_bps":null,"b2b_enabled":false,"cost_method":"weighted_avg","demo_mode":true}'::jsonb,
    FALSE,
    FALSE,
    'Commission & B2B rules require owner confirmation'
  )
ON CONFLICT (key) DO NOTHING;

-- ============================================================================
-- 2. SETTINGS VALIDATION & DIAGNOSTIC FUNCTIONS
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

  -- Deduplicate arrays deterministically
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

-- ============================================================================
-- 3. OWNER-ONLY VALIDATED SAVE & CONFIRM RPC
-- ============================================================================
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

  -- Persist normalized gst_config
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

  -- Persist normalized shipping_config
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

  -- Persist return_policy if provided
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

  -- Persist commercial_rules if provided with valid commission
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
-- 4. UPGRADE STOREFRONT CHECKOUT QUOTE, ORDER PLACEMENT, PIN & HOME RPCs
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
    'id', c.id, 'name', c.name, 'slug', c.slug, 'department', c.department, 'sort_order', c.sort_order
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
      COALESCE(MAX(ra.avg_rating), 0)::numeric(3,1) AS avg_rating,
      COALESCE(MAX(ra.review_count), 0)::int AS review_count,
      (SELECT pm.storage_path FROM public.product_media pm WHERE pm.product_id = p.id ORDER BY pm.is_primary DESC, pm.sort_order ASC LIMIT 1) AS image_path,
      (SELECT COALESCE(jsonb_agg(DISTINCT jsonb_build_object('color_name', v2.color_name, 'color_hex', v2.color_hex)), '[]'::jsonb)
       FROM public.variants v2 WHERE v2.product_id = p.id AND v2.is_active = TRUE) AS color_swatches
    FROM public.products p
    JOIN public.brands br ON br.id = p.brand_id
    JOIN public.product_types pt ON pt.id = p.product_type_id
    JOIN public.variants v ON v.product_id = p.id AND v.is_active = TRUE
    LEFT JOIN stock_agg sa ON sa.variant_id = v.id
    LEFT JOIN rev_agg ra ON ra.product_id = p.id
    WHERE p.listing_status = 'published'
    GROUP BY p.id, br.id, pt.id
  )
  SELECT
    COALESCE((SELECT jsonb_agg(pc ORDER BY pc.created_at DESC) FROM (SELECT * FROM prod_cards ORDER BY created_at DESC LIMIT 8) pc), '[]'::jsonb),
    COALESCE((SELECT jsonb_agg(pc ORDER BY pc.review_count DESC, pc.created_at DESC) FROM (SELECT * FROM prod_cards ORDER BY review_count DESC, avg_rating DESC, created_at DESC LIMIT 8) pc), '[]'::jsonb)
  INTO v_new_arrivals, v_bestsellers;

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
  v_eta_min INTEGER;
  v_eta_max INTEGER;
BEGIN
  IF p_pincode IS NULL OR p_pincode !~ '^[0-9]{6}$' THEN
    RETURN jsonb_build_object('valid', FALSE, 'serviceable', FALSE, 'message', 'Enter a valid 6-digit PIN code');
  END IF;

  SELECT * INTO v_row FROM public.serviceable_pincodes WHERE pincode = p_pincode LIMIT 1;
  IF NOT FOUND OR NOT v_row.is_serviceable THEN
    RETURN jsonb_build_object('valid', TRUE, 'serviceable', FALSE, 'cod_available', FALSE, 'pincode', p_pincode);
  END IF;

  SELECT * INTO v_ship FROM public.settings WHERE key = 'shipping_config';
  IF v_ship.key IS NOT NULL AND v_ship.is_configured THEN
    v_cod_enabled := COALESCE((v_ship.value_json ->> 'cod_enabled')::boolean, TRUE);
    v_eta_min := COALESCE((v_ship.value_json ->> 'eta_min_days')::integer, v_row.eta_min_days);
    v_eta_max := COALESCE((v_ship.value_json ->> 'eta_max_days')::integer, v_row.eta_max_days);
  ELSE
    v_eta_min := v_row.eta_min_days;
    v_eta_max := v_row.eta_max_days;
  END IF;

  RETURN jsonb_build_object(
    'valid', TRUE,
    'serviceable', TRUE,
    'pincode', v_row.pincode,
    'city', v_row.city,
    'state', v_row.state,
    'cod_available', (v_row.cod_available AND v_cod_enabled),
    'eta_min_days', v_eta_min,
    'eta_max_days', v_eta_max
  );
END;
$$;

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
  v_discount BIGINT := 0;
  v_shipping BIGINT := 0;
  v_grand BIGINT := 0;
  v_item JSONB;
  v_var RECORD;
  v_avail INTEGER;
  v_qty INTEGER;
  v_unit_price BIGINT;
  v_tier RECORD;
  v_rate_bps INTEGER;
  v_line_gross BIGINT;
  v_lines JSONB := '[]'::jsonb;
  v_fixed_ship BIGINT := 0;
  v_free_thresh BIGINT := NULL;
  v_net_merchandise BIGINT := 0;
  v_free_remaining BIGINT := NULL;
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

  IF p_payload -> 'items' IS NULL OR jsonb_array_length(p_payload -> 'items') = 0 THEN
    RAISE EXCEPTION 'Cart is empty';
  END IF;

  IF v_pincode !~ '^[0-9]{6}$' THEN
    RAISE EXCEPTION 'Valid 6-digit delivery PIN code is required';
  END IF;

  SELECT * INTO v_pin FROM public.serviceable_pincodes WHERE pincode = v_pincode AND is_serviceable = TRUE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Delivery is currently unavailable for PIN code %', v_pincode;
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
    IF v_qty <= 0 OR v_qty > 50 THEN
      RAISE EXCEPTION 'Invalid item quantity %', v_qty;
    END IF;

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
    IF v_b2b THEN
      SELECT * INTO v_tier
      FROM public.price_tiers pt
      WHERE pt.product_id = v_var.product_id
        AND (pt.variant_id IS NULL OR pt.variant_id = v_var.id)
        AND pt.is_active = TRUE
        AND pt.min_qty <= v_qty
        AND (pt.max_qty IS NULL OR pt.max_qty >= v_qty)
        AND pt.effective_from <= NOW()
        AND (pt.effective_to IS NULL OR pt.effective_to > NOW())
      ORDER BY (pt.variant_id IS NOT NULL) DESC, pt.min_qty DESC
      LIMIT 1;
      IF FOUND THEN
        IF v_tier.unit_price_paise IS NOT NULL THEN
          v_unit_price := v_tier.unit_price_paise;
        ELSIF v_tier.discount_bps IS NOT NULL THEN
          v_unit_price := v_var.selling_price_paise - ROUND((v_var.selling_price_paise::numeric * v_tier.discount_bps) / 10000)::bigint;
        END IF;
      END IF;
    END IF;

    -- Unregistered businesses cannot levy GST (0 bps); registered stores use DB tax_rates by HSN/tax class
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
    IF v_b2b AND NOT v_promo.b2b_eligible THEN
      RAISE EXCEPTION 'Coupon is not eligible on B2B orders';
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
      'currency', UPPER(COALESCE(v_gst.value_json ->> 'currency', 'INR')),
      'country', COALESCE(v_gst.value_json ->> 'country', 'India'),
      'origin_state', v_origin_state,
      'is_gst_registered', v_is_gst_registered,
      'demo_mode', v_demo_mode,
      'pricing_mode', CASE WHEN v_b2b THEN 'b2b' ELSE 'retail' END,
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
  v_existing RECORD;
  v_quote JSONB;
  v_gst RECORD;
  v_method TEXT := COALESCE(p_payload ->> 'payment_method', '');
  v_email TEXT := LOWER(trim(COALESCE(p_payload -> 'contact' ->> 'email', '')));
  v_phone TEXT := trim(COALESCE(p_payload -> 'contact' ->> 'phone', p_payload -> 'shipping_address' ->> 'phone', ''));
  v_full_name TEXT := trim(COALESCE(p_payload -> 'contact' ->> 'full_name', p_payload -> 'shipping_address' ->> 'recipient_name', ''));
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
      VALUES (v_email, v_phone, COALESCE(NULLIF(v_full_name, ''), 'Guest Shopper'), 'guest', COALESCE((p_payload ->> 'marketing_consent')::boolean, FALSE), 'active')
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
    CASE WHEN (v_quote ->> 'pricing_mode') = 'b2b' THEN 'b2b' ELSE 'website' END,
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
    NULLIF(trim(COALESCE(p_payload ->> 'billing_gstin', '')), ''),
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

  -- Lock balances deterministically and either deduct (COD) or reserve (Manual UPI)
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
      v_inv_number, v_order_id, v_issuer_name, NULLIF(trim(COALESCE(p_payload ->> 'billing_gstin', '')), ''),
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
    'New Storefront Order ' || v_order_number,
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

REVOKE ALL ON FUNCTION public.app_validate_store_settings(JSONB, JSONB, JSONB) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.app_inspect_checkout_settings() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.admin_confirm_store_settings(JSONB) FROM PUBLIC;

GRANT EXECUTE ON FUNCTION public.app_inspect_checkout_settings() TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.admin_confirm_store_settings(JSONB) TO authenticated;
GRANT EXECUTE ON FUNCTION public.storefront_get_home_payload() TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.storefront_check_pincode(TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.storefront_quote_checkout(JSONB) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.storefront_place_order(JSONB) TO anon, authenticated;

-- ============================================================================
-- 5. OWNER-APPROVED CONFIGURATION TEMPLATE (GATED — OFF BY DEFAULT)
--    IMPORTANT: Only set v_owner_approved := TRUE after Owner approval,
--    AND verify v_is_gst_registered / v_owner_gstin match Owner's real status.
--    Preferred workflow: Leave FALSE here and confirm directly inside the
--    Admin Settings UI (/admin/settings) after signing in with MFA (aal2).
-- ============================================================================
DO $$
DECLARE
  v_owner_approved BOOLEAN := FALSE; -- Change to TRUE only after explicit Owner approval
  v_is_gst_registered BOOLEAN := FALSE; -- Owner's actual GST status (FALSE = Unregistered)
  v_owner_gstin TEXT := NULL; -- Leave NULL when unregistered; never fabricate a GSTIN
  v_gst_json JSONB;
  v_ship_json JSONB;
  v_ret_json JSONB;
  v_validation JSONB;
  v_first_err TEXT;
BEGIN
  IF NOT v_owner_approved THEN
    RAISE NOTICE 'Section 5 skipped (v_owner_approved = FALSE). Use Admin Settings UI (/admin/settings) to confirm configuration as Store Owner.';
    RETURN;
  END IF;

  v_gst_json := jsonb_build_object(
    'currency', 'INR',
    'country', 'India',
    'origin_state', 'Karnataka',
    'is_gst_registered', v_is_gst_registered,
    'gstin', CASE WHEN v_is_gst_registered THEN UPPER(trim(COALESCE(v_owner_gstin, ''))) ELSE NULL END,
    'tax_inclusive', TRUE,
    'demo_mode', TRUE,
    'rounding_mode', 'half_up',
    'invoice_prefix', 'INV-DEMO',
    'multi_seller_issuer', 'platform_demo'
  );

  v_ship_json := jsonb_build_object(
    'currency', 'INR',
    'country', 'India',
    'shipping_type', 'fixed',
    'fixed_fee_paise', 4900,
    'free_threshold_paise', 199900,
    'per_order_basis', TRUE,
    'eta_min_days', 3,
    'eta_max_days', 7,
    'pickup_address', 'SEEKIN Demo Fulfillment Hub, Bengaluru, Karnataka',
    'cod_enabled', TRUE,
    'manual_upi_enabled', TRUE,
    'live_razorpay_enabled', FALSE,
    'demo_mode', TRUE
  );

  v_ret_json := jsonb_build_object(
    'window_days', 7,
    'unused_with_tags', TRUE,
    'exclusions_confirmed', TRUE,
    'exchange_supported', TRUE,
    'demo_mode', TRUE
  );

  v_validation := public.app_validate_store_settings(v_gst_json, v_ship_json, v_ret_json);
  IF NOT COALESCE((v_validation ->> 'valid')::boolean, FALSE) THEN
    SELECT value INTO v_first_err FROM jsonb_array_elements_text(v_validation -> 'errors') LIMIT 1;
    RAISE EXCEPTION 'Cannot confirm owner-approved defaults: %', v_first_err;
  END IF;

  UPDATE public.settings
  SET value_json = v_gst_json, is_configured = TRUE, updated_at = NOW()
  WHERE key = 'gst_config';

  UPDATE public.settings
  SET value_json = v_ship_json, is_configured = TRUE, updated_at = NOW()
  WHERE key = 'shipping_config';

  UPDATE public.settings
  SET value_json = v_ret_json, is_configured = TRUE, updated_at = NOW()
  WHERE key = 'return_policy';
END $$;

COMMIT;

-- ============================================================================
-- VERIFICATION QUERIES (Run read-only after applying checkout_settings_fix.sql)
-- ============================================================================
-- 1. Inspect current store settings flags and JSON keys:
--    SELECT key, is_configured, is_public_safe, value_json FROM public.settings ORDER BY key;
-- 2. Inspect granular checkout diagnostics:
--    SELECT public.app_inspect_checkout_settings();
