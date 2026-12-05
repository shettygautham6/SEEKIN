-- ============================================================================
-- SEEKIN — Wholesale Business Checkout (Min Qty 20) & Demo Residency Cleanup
-- File: wholesale_checkout_and_address_fix.sql
-- Version: 2.2.0-wholesale-and-clean-addresses
-- Target DB: Existing Supabase project with checkout_settings_fix.sql applied
-- Guarantee: Non-destructive, idempotent; preserves all products, orders,
--            order_addresses, customers, inventory, settings, and admins.
-- ============================================================================

BEGIN;

-- ============================================================================
-- 1. REMOVE SYNTHETIC "PRIMARY: DEMO RESIDENCY" ADDRESSES FROM SAVED ADDRESSES
--    (Does NOT alter historical order_addresses snapshots on existing orders)
-- ============================================================================
DELETE FROM public.addresses
WHERE line1 ILIKE '%Demo Residency%'
   OR line2 ILIKE '%Demo Residency%';

-- ============================================================================
-- 2. SUPPORT BULK WHOLESALE QUANTITIES (20..500) IN PERSISTENT CART
-- ============================================================================
ALTER TABLE public.cart_items
  DROP CONSTRAINT IF EXISTS cart_items_qty_check;
ALTER TABLE public.cart_items
  ADD CONSTRAINT cart_items_qty_check CHECK (qty > 0 AND qty <= 500);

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

-- ============================================================================
-- 3. INCLUDE ACTIVE WHOLESALE TIERS IN PRODUCT DETAIL FOR BUSINESS MODE (/b2b)
-- ============================================================================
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

-- ============================================================================
-- 4. SEPARATE CONSUMER CHECKOUT (retail) VS WHOLESALE BUSINESS CHECKOUT (min 20)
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

  IF v_pincode !~ '^[1-9][0-9]{5}$' THEN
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

COMMIT;

-- Verification query:
-- SELECT COUNT(*) AS remaining_demo_residency_addresses FROM public.addresses WHERE line1 ILIKE '%Demo Residency%';


-- ---------------------------------------------------------------------------
-- 6. Pan-India valid 6-digit PIN availability check (respects explicit blocks)
-- ---------------------------------------------------------------------------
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
