-- ============================================================================
-- SNEAKIN — Hybrid Product Photography & Gallery Upgrade (Additive Migration)
-- File: hybrid_product_photography_upgrade.sql
-- Version: 4.1.0-hybrid-product-photography
-- Safe to run on an existing Supabase project. NEVER resets tables or orders.
-- ============================================================================

-- 1. Extend product_media with explicit asset provenance & view metadata
ALTER TABLE public.product_media
  ADD COLUMN IF NOT EXISTS asset_classification TEXT NOT NULL DEFAULT 'demo_placeholder';

ALTER TABLE public.product_media DROP CONSTRAINT IF EXISTS product_media_asset_classification_check;
ALTER TABLE public.product_media
  ADD CONSTRAINT product_media_asset_classification_check
  CHECK (asset_classification IN ('genuine_licensed', 'ai_demonstration', 'demo_placeholder', 'unverified'));

ALTER TABLE public.product_media
  ADD COLUMN IF NOT EXISTS angle TEXT,
  ADD COLUMN IF NOT EXISTS source_url TEXT,
  ADD COLUMN IF NOT EXISTS license_status TEXT,
  ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW();

-- 2. Admin-only product model verification & licensing audit table
CREATE TABLE IF NOT EXISTS public.product_asset_audit (
  product_id UUID PRIMARY KEY REFERENCES public.products(id) ON DELETE CASCADE,
  verified_model TEXT,
  manufacturer_style_code TEXT,
  official_product_url TEXT,
  asset_method TEXT NOT NULL DEFAULT 'pending',
  permission_status TEXT NOT NULL DEFAULT 'pending',
  notes TEXT,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.product_asset_audit ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS product_asset_audit_admin_select ON public.product_asset_audit;
CREATE POLICY product_asset_audit_admin_select ON public.product_asset_audit
  FOR SELECT TO authenticated
  USING (public.app_has_permission('catalogue:read'));

DROP POLICY IF EXISTS product_asset_audit_admin_write ON public.product_asset_audit;
CREATE POLICY product_asset_audit_admin_write ON public.product_asset_audit
  FOR ALL TO authenticated
  USING (public.app_has_permission('catalogue:write') AND public.app_is_mfa_verified())
  WITH CHECK (public.app_has_permission('catalogue:write') AND public.app_is_mfa_verified());

-- 3. Upgrade storefront_get_home_payload() with hover_image_path, media_count & classification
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
      (SELECT pm.storage_path FROM public.product_media pm WHERE pm.product_id = p.id AND pm.media_type = 'image' ORDER BY pm.is_primary DESC, pm.sort_order ASC LIMIT 1) AS image_path,
      (SELECT pm.alt_text FROM public.product_media pm WHERE pm.product_id = p.id AND pm.media_type = 'image' ORDER BY pm.is_primary DESC, pm.sort_order ASC LIMIT 1) AS image_alt,
      (SELECT pm.asset_classification FROM public.product_media pm WHERE pm.product_id = p.id AND pm.media_type = 'image' ORDER BY pm.is_primary DESC, pm.sort_order ASC LIMIT 1) AS image_classification,
      (SELECT pm.storage_path FROM public.product_media pm WHERE pm.product_id = p.id AND pm.media_type = 'image' ORDER BY pm.is_primary DESC, pm.sort_order ASC OFFSET 1 LIMIT 1) AS hover_image_path,
      (SELECT pm.alt_text FROM public.product_media pm WHERE pm.product_id = p.id AND pm.media_type = 'image' ORDER BY pm.is_primary DESC, pm.sort_order ASC OFFSET 1 LIMIT 1) AS hover_image_alt,
      (SELECT count(*)::int FROM public.product_media pm WHERE pm.product_id = p.id AND pm.media_type = 'image') AS media_count,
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

-- 4. Upgrade storefront_browse_products() with hover_image_path, media_count & classification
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
      (SELECT pm.storage_path FROM public.product_media pm WHERE pm.product_id = p.id AND pm.media_type = 'image' ORDER BY pm.is_primary DESC, pm.sort_order ASC LIMIT 1) AS image_path,
      (SELECT pm.alt_text FROM public.product_media pm WHERE pm.product_id = p.id AND pm.media_type = 'image' ORDER BY pm.is_primary DESC, pm.sort_order ASC LIMIT 1) AS image_alt,
      (SELECT pm.asset_classification FROM public.product_media pm WHERE pm.product_id = p.id AND pm.media_type = 'image' ORDER BY pm.is_primary DESC, pm.sort_order ASC LIMIT 1) AS image_classification,
      (SELECT pm.storage_path FROM public.product_media pm WHERE pm.product_id = p.id AND pm.media_type = 'image' ORDER BY pm.is_primary DESC, pm.sort_order ASC OFFSET 1 LIMIT 1) AS hover_image_path,
      (SELECT pm.alt_text FROM public.product_media pm WHERE pm.product_id = p.id AND pm.media_type = 'image' ORDER BY pm.is_primary DESC, pm.sort_order ASC OFFSET 1 LIMIT 1) AS hover_image_alt,
      (SELECT count(*)::int FROM public.product_media pm WHERE pm.product_id = p.id AND pm.media_type = 'image') AS media_count,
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
        OR COALESCE(p.style_code, '') ILIKE '%' || v_q || '%'
        OR br.name ILIKE '%' || v_q || '%'
        OR pt.name ILIKE '%' || v_q || '%'
      ))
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
    'total', COALESCE(v_total, 0),
    'page', v_page,
    'page_size', v_page_size,
    'items', COALESCE(v_items, '[]'::jsonb),
    'facets', v_facets
  );
END;
$$;

-- 5. Upgrade storefront_get_product_detail() with asset_classification, angle & metadata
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
    'is_primary', pm.is_primary, 'sort_order', pm.sort_order,
    'asset_classification', pm.asset_classification, 'angle', pm.angle,
    'metadata_json', pm.metadata_json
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
    SELECT p.id, p.slug, p.title, br.name AS brand_name, p.is_demo_data,
      MIN(v.selling_price_paise) AS min_price_paise, MAX(v.mrp_paise) AS max_mrp_paise,
      (SELECT pm.storage_path FROM public.product_media pm WHERE pm.product_id = p.id AND pm.media_type = 'image' ORDER BY pm.is_primary DESC, pm.sort_order ASC LIMIT 1) AS image_path,
      (SELECT pm.storage_path FROM public.product_media pm WHERE pm.product_id = p.id AND pm.media_type = 'image' ORDER BY pm.is_primary DESC, pm.sort_order ASC OFFSET 1 LIMIT 1) AS hover_image_path,
      (SELECT pm.asset_classification FROM public.product_media pm WHERE pm.product_id = p.id AND pm.media_type = 'image' ORDER BY pm.is_primary DESC, pm.sort_order ASC LIMIT 1) AS image_classification
    FROM public.products p
    JOIN public.brands br ON br.id = p.brand_id
    JOIN public.variants v ON v.product_id = p.id AND v.is_active = TRUE
    WHERE p.listing_status = 'published' AND p.id <> v_prod.id
      AND (p.product_type_id = v_prod.product_type_id OR p.department = v_prod.department)
    GROUP BY p.id, br.name, p.is_demo_data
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

INSERT INTO public.schema_versions (version, description)
VALUES ('4.1.0-hybrid-product-photography', 'Hybrid product photography metadata, audit table, hover_image_path, and 6-image gallery support')
ON CONFLICT (version) DO NOTHING;

-- 6. Attach generated 1200x1200 WebP AI Demonstration assets for verified SEEKIN SKUs (colour-matched)
WITH ai_assets(slug, color_name, angle, storage_path, alt_text, is_primary, sort_order) AS (
  VALUES
    ('seekin-apex-runner-demo', 'Obsidian', 'side', '/product-media/products/seekin-apex-runner-demo/01-side.webp', 'SEEKIN Apex Runner (DEMO) Obsidian - Lateral side profile (AI demonstration)', TRUE, 0),
    ('seekin-apex-runner-demo', 'Obsidian', 'three-quarter', '/product-media/products/seekin-apex-runner-demo/02-three-quarter.webp', 'SEEKIN Apex Runner (DEMO) Obsidian - Front three-quarter view (AI demonstration)', FALSE, 1),
    ('seekin-apex-runner-demo', 'Obsidian', 'opposite-side', '/product-media/products/seekin-apex-runner-demo/03-opposite-side.webp', 'SEEKIN Apex Runner (DEMO) Obsidian - Medial side profile (AI demonstration)', FALSE, 2),
    ('seekin-apex-runner-demo', 'Obsidian', 'rear', '/product-media/products/seekin-apex-runner-demo/04-rear.webp', 'SEEKIN Apex Runner (DEMO) Obsidian - Rear heel view (AI demonstration)', FALSE, 3),
    ('seekin-apex-runner-demo', 'Obsidian', 'top', '/product-media/products/seekin-apex-runner-demo/05-top.webp', 'SEEKIN Apex Runner (DEMO) Obsidian - Top-down view (AI demonstration)', FALSE, 4),
    ('seekin-apex-runner-demo', 'Obsidian', 'outsole', '/product-media/products/seekin-apex-runner-demo/06-outsole.webp', 'SEEKIN Apex Runner (DEMO) Obsidian - Outsole tread view (AI demonstration)', FALSE, 5),
    ('demo-seed-p-001', 'Sky Pulse', 'side', '/product-media/products/demo-seed-p-001/01-side.webp', 'Velocity Sneakers Series 1 (DEMO) Sky Pulse - Lateral side profile (AI demonstration)', TRUE, 0),
    ('demo-seed-p-002', 'Solar Amber', 'side', '/product-media/products/demo-seed-p-002/01-side.webp', 'Pulse Sneakers Series 2 (DEMO) Solar Amber - Lateral side profile (AI demonstration)', TRUE, 0),
    ('demo-seed-p-003', 'Ultraviolet', 'side', '/product-media/products/demo-seed-p-003/01-side.webp', 'Strider Sneakers Series 3 (DEMO) Ultraviolet - Lateral side profile (AI demonstration)', TRUE, 0),
    ('demo-seed-p-004', 'Obsidian', 'side', '/product-media/products/demo-seed-p-004/01-side.webp', 'Apex Sneakers Series 4 (DEMO) Obsidian - Lateral side profile (AI demonstration)', TRUE, 0),
    ('demo-seed-p-009', 'Obsidian', 'side', '/product-media/products/demo-seed-p-009/01-side.webp', 'Street Sneakers Series 9 (DEMO) Obsidian - Lateral side profile (AI demonstration)', TRUE, 0)
)
INSERT INTO public.product_media (
  product_id, variant_id, media_type, storage_bucket, storage_path, alt_text,
  is_primary, sort_order, asset_classification, angle, license_status, metadata_json
)
SELECT
  p.id,
  (SELECT v.id FROM public.variants v WHERE v.product_id = p.id AND LOWER(v.color_name) = LOWER(a.color_name) ORDER BY v.sku LIMIT 1),
  'image', 'product-media', a.storage_path, a.alt_text,
  a.is_primary, a.sort_order, 'ai_demonstration', a.angle, 'confirmed',
  jsonb_build_object('asset_classification', 'ai_demonstration', 'angle', a.angle, 'color_name', a.color_name, 'resolution', '1200x1200', 'format', 'webp')
FROM ai_assets a
JOIN public.products p ON p.slug = a.slug
WHERE NOT EXISTS (
  SELECT 1 FROM public.product_media pm
  WHERE pm.product_id = p.id AND pm.storage_path = a.storage_path
);

