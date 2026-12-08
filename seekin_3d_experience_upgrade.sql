-- ============================================================================
-- SNEAKIN — Immersive 3D Product Viewer, Photographic 360° & Hero Demo
-- File: seekin_3d_experience_upgrade.sql
-- Version: 4.3.0-immersive-3d-viewer
-- Target: Existing Supabase database (Non-destructive, additive, idempotent)
-- ============================================================================

BEGIN;

-- 1. Ensure product_media supports image, video, model_3d, spin_360 + licensed_sample_demo
ALTER TABLE public.product_media DROP CONSTRAINT IF EXISTS product_media_media_type_check;
ALTER TABLE public.product_media
  ADD CONSTRAINT product_media_media_type_check
  CHECK (media_type IN ('image', 'video', 'model_3d', 'spin_360'));

ALTER TABLE public.product_media DROP CONSTRAINT IF EXISTS product_media_asset_classification_check;
ALTER TABLE public.product_media
  ADD CONSTRAINT product_media_asset_classification_check
  CHECK (asset_classification IN ('genuine_licensed', 'licensed_sample_demo', 'ai_demonstration', 'demo_placeholder', 'unverified'));

ALTER TABLE public.product_media
  ADD COLUMN IF NOT EXISTS viewer_enabled BOOLEAN NOT NULL DEFAULT TRUE,
  ADD COLUMN IF NOT EXISTS default_camera_orbit TEXT DEFAULT '35deg 75deg 105%',
  ADD COLUMN IF NOT EXISTS auto_rotate BOOLEAN NOT NULL DEFAULT TRUE,
  ADD COLUMN IF NOT EXISTS material_variant_name TEXT,
  ADD COLUMN IF NOT EXISTS attribution_text TEXT,
  ADD COLUMN IF NOT EXISTS hotspots_json JSONB NOT NULL DEFAULT '[]'::jsonb;

-- 2. Upgrade storefront_get_product_detail() to expose 3D configuration, attribution & hotspots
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
    'viewer_enabled', pm.viewer_enabled,
    'default_camera_orbit', pm.default_camera_orbit,
    'auto_rotate', pm.auto_rotate,
    'material_variant_name', pm.material_variant_name,
    'attribution_text', pm.attribution_text,
    'hotspots_json', pm.hotspots_json,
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

-- 3. Seed clearly labelled SEEKIN Studio Runner 3D Lab (CC-BY 4.0 Technical Demonstration)
DO $$
DECLARE
  v_pid UUID;
  v_vid UUID;
  v_bid UUID;
  v_tid UUID;
  v_cid UUID;
  v_loc UUID;
  v_tc_foot UUID;
  v_sc_foot UUID;
  v_act_run UUID;
  v_ot_size UUID;
  v_ot_color UUID;
  v_attr TEXT := '3D Model: © 2021 Shopify (Khronos glTF-Sample-Assets • MaterialsVariantsShoe) — CC-BY 4.0 Technical Demo';
  v_hotspots JSONB := '[
    {"id":"hotspot-upper","title":"Breathable Knit Mesh Upper","detail":"Engineered two-tone open-cell weave modeled for airflow and contoured forefoot flexibility.","position":"0.02m 0.065m 0.048m","normal":"0m 0.35m 0.94m"},
    {"id":"hotspot-collar","title":"Padded Heel Collar & Pull Loops","detail":"High-profile tongue and heel webbing tabs aid quick step-in alignment and ankle comfort.","position":"-0.085m 0.11m 0.015m","normal":"-0.3m 0.85m 0.42m"},
    {"id":"hotspot-sole","title":"Lightweight Cushioned Midsole","detail":"Sculpted single-density foam midsole paired with linear outsole ribbing.","position":"0.0m 0.016m 0.046m","normal":"0m -0.2m 0.98m"}
  ]'::jsonb;
  v_color RECORD;
  v_sz TEXT;
  v_angles TEXT[] := ARRAY['side', 'three-quarter', 'opposite-side', 'rear', 'top', 'outsole'];
  v_file_labels TEXT[] := ARRAY['01-side', '02-three-quarter', '03-opposite-side', '04-rear', '05-top', '06-outsole'];
  v_i INTEGER;
  v_first_vid UUID;
BEGIN
  SELECT id INTO v_bid FROM public.brands WHERE slug = 'seekin';
  SELECT id INTO v_tid FROM public.product_types WHERE slug = 'sneakers';
  SELECT id INTO v_cid FROM public.categories WHERE slug = 'sneakers' LIMIT 1;
  SELECT id INTO v_loc FROM public.stock_locations ORDER BY code LIMIT 1;
  SELECT id INTO v_tc_foot FROM public.tax_classes WHERE code = 'FOOTWEAR_UNCONFIGURED';
  SELECT id INTO v_sc_foot FROM public.size_charts WHERE size_system = 'UK' LIMIT 1;
  SELECT id INTO v_act_run FROM public.activities WHERE slug = 'running' LIMIT 1;
  SELECT id INTO v_ot_size FROM public.option_types WHERE code = 'size';
  SELECT id INTO v_ot_color FROM public.option_types WHERE code = 'color';

  INSERT INTO public.option_values (option_type_id, value, sort_order) VALUES
    (v_ot_color, 'Midnight', 20),
    (v_ot_color, 'Street', 21),
    (v_ot_color, 'Beach', 22)
  ON CONFLICT (option_type_id, value) DO NOTHING;

  SELECT id INTO v_pid FROM public.products WHERE slug = 'seekin-3d-studio-demo';
  IF v_pid IS NULL THEN
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'seekin-3d-studio-demo',
      'SEEKIN Studio Runner 3D Lab (CC-BY Demo)',
      'Interactive 3D GLB + 24/12-Frame 360° Technical Demonstration',
      'Technical showcase pairing a Draco + WebP compressed glTF 2.0 sneaker model (KHR_materials_variants) with matching ordered 360-degree photographic sequences and 6-angle studio views across Midnight, Street, and Beach colourways.',
      v_bid, v_tid, 'unisex', 'own_brand', v_tc_foot, v_sc_foot,
      'Breathable Open-Cell Knit + Sculpted Foam Midsole', 'SKN-3DLAB-001', 'unisex', 'published',
      jsonb_build_object(
        'asset_license', 'CC-BY 4.0 (© 2021 Shopify)',
        'model_format', 'GLB 2.0 (Draco + WebP, 485 KB)',
        'spin_sequences', 'Midnight (24f), Street (12f), Beach (12f)',
        'interactive_variants', 'Midnight, Street, Beach'
      ),
      'SEEKIN Studio Runner 3D Lab (CC-BY Demo) | SNEAKIN',
      'Interactive 3D sneaker technical demo with colourway material variants and ordered 360° rotation sequences.',
      TRUE
    ) RETURNING id INTO v_pid;
  END IF;

  IF v_cid IS NOT NULL THEN
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
  END IF;
  IF v_act_run IS NOT NULL THEN
    INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING;
  END IF;

  FOR v_color IN
    SELECT * FROM (VALUES
      ('Midnight', '#1D73C4', 'midnight', 24, 0),
      ('Street', '#F04485', 'street', 12, 1),
      ('Beach', '#C89598', 'beach', 12, 2)
    ) AS c(color_name, color_hex, glb_var, spin_count, c_idx)
  LOOP
    v_first_vid := NULL;
    FOREACH v_sz IN ARRAY ARRAY['UK 7', 'UK 8', 'UK 9', 'UK 10']
    LOOP
      SELECT id INTO v_vid FROM public.variants
      WHERE product_id = v_pid AND sku = ('SKN-3DLAB-' || UPPER(v_color.color_name) || '-' || REPLACE(v_sz, ' ', ''));

      IF v_vid IS NULL THEN
        INSERT INTO public.variants (
          product_id, sku, canonical_option_key, size_label, size_system,
          color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
        ) VALUES (
          v_pid,
          'SKN-3DLAB-' || UPPER(v_color.color_name) || '-' || REPLACE(v_sz, ' ', ''),
          v_sz || '|' || v_color.color_name,
          v_sz, 'UK', v_color.color_name, v_color.color_hex,
          799900, 649900, 357445, TRUE
        ) RETURNING id INTO v_vid;

        INSERT INTO public.variant_options (variant_id, option_value_id)
        SELECT v_vid, id FROM public.option_values WHERE value IN (v_sz, v_color.color_name)
        ON CONFLICT DO NOTHING;

        IF v_loc IS NOT NULL THEN
          INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise)
          VALUES (v_vid, v_loc, 'own_brand', 18, 0, 5, 357445)
          ON CONFLICT (variant_id, location_id) DO NOTHING;
          INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason)
          VALUES (v_vid, v_loc, 'opening', 18, 357445, '3d_demo_seed', '3d-open-' || v_vid::text, 'Initial 3D Lab demo stock')
          ON CONFLICT DO NOTHING;
        END IF;
      END IF;

      IF v_first_vid IS NULL THEN
        v_first_vid := v_vid;
      END IF;
    END LOOP;

    -- Attach 6 studio gallery WebP photos for this colourway
    FOR v_i IN 1..6 LOOP
      INSERT INTO public.product_media (
        product_id, variant_id, media_type, storage_bucket, storage_path, alt_text,
        is_primary, sort_order, asset_classification, angle, license_status, attribution_text, metadata_json
      )
      SELECT
        v_pid, v_first_vid, 'image', 'product-media',
        '/product-media/products/seekin-3d-studio-demo/' || v_color.glb_var || '/gallery/' || v_file_labels[v_i] || '.webp',
        'SEEKIN Studio Runner 3D Lab (' || v_color.color_name || ') - ' || v_angles[v_i],
        (v_color.c_idx = 0 AND v_i = 1), v_color.c_idx * 10 + (v_i - 1),
        'licensed_sample_demo', v_angles[v_i], 'confirmed', v_attr,
        jsonb_build_object('asset_classification', 'licensed_sample_demo', 'angle', v_angles[v_i], 'color_name', v_color.color_name, 'attribution_text', v_attr)
      WHERE NOT EXISTS (
        SELECT 1 FROM public.product_media pm
        WHERE pm.product_id = v_pid
          AND pm.storage_path = '/product-media/products/seekin-3d-studio-demo/' || v_color.glb_var || '/gallery/' || v_file_labels[v_i] || '.webp'
      );
    END LOOP;

    -- Attach colour-linked 3D GLB config
    INSERT INTO public.product_media (
      product_id, variant_id, media_type, storage_bucket, storage_path, alt_text,
      is_primary, sort_order, asset_classification, license_status,
      viewer_enabled, default_camera_orbit, auto_rotate, material_variant_name, attribution_text, hotspots_json, metadata_json
    )
    SELECT
      v_pid, v_first_vid, 'model_3d', 'product-media',
      '/models/seekin-studio-sneaker-demo.glb',
      'SEEKIN Studio Runner 3D Lab (' || v_color.color_name || ') Interactive GLB',
      (v_color.c_idx = 0), v_color.c_idx,
      'licensed_sample_demo', 'confirmed',
      TRUE, '35deg 75deg 105%', TRUE, v_color.glb_var, v_attr, v_hotspots,
      jsonb_build_object('asset_classification', 'licensed_sample_demo', 'color_name', v_color.color_name, 'material_variant_name', v_color.glb_var, 'attribution_text', v_attr)
    WHERE NOT EXISTS (
      SELECT 1 FROM public.product_media pm
      WHERE pm.product_id = v_pid AND pm.media_type = 'model_3d' AND pm.material_variant_name = v_color.glb_var
    );

    -- Attach ordered 24-frame (Midnight) / 12-frame (Street/Beach) spin_360 sequence
    FOR v_i IN 1..v_color.spin_count LOOP
      INSERT INTO public.product_media (
        product_id, variant_id, media_type, storage_bucket, storage_path, alt_text,
        is_primary, sort_order, asset_classification, license_status, attribution_text, metadata_json
      )
      SELECT
        v_pid, v_first_vid, 'spin_360', 'product-media',
        '/product-media/products/seekin-3d-studio-demo/' || v_color.glb_var || '/spin/frame-' || LPAD(v_i::text, 2, '0') || '.webp',
        'SEEKIN Studio Runner 3D Lab (' || v_color.color_name || ') 360 frame ' || v_i || '/' || v_color.spin_count,
        (v_i = 1), v_i - 1,
        'licensed_sample_demo', 'confirmed', v_attr,
        jsonb_build_object('asset_classification', 'licensed_sample_demo', 'color_name', v_color.color_name, 'frame_index', v_i - 1)
      WHERE NOT EXISTS (
        SELECT 1 FROM public.product_media pm
        WHERE pm.product_id = v_pid
          AND pm.media_type = 'spin_360'
          AND pm.storage_path = '/product-media/products/seekin-3d-studio-demo/' || v_color.glb_var || '/spin/frame-' || LPAD(v_i::text, 2, '0') || '.webp'
      );
    END LOOP;
  END LOOP;
END $$;

INSERT INTO public.schema_versions (version, description)
VALUES ('4.3.0-immersive-3d-viewer', 'Immersive 3D GLB configuration, hotspots, attribution, 12/24/36f photographic 360° metadata, and CC-BY 4.0 3D Lab demo')
ON CONFLICT (version) DO NOTHING;

COMMIT;
