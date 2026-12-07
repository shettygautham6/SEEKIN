-- ============================================================================
-- SNEAKIN — Additive 6-Category Catalog Expansion (72 Products / 216 Variants)
-- File: category_products_expansion.sql
-- Target Schema: database_setup.sql + demo_seed.sql (Non-destructive & Idempotent)
-- SAFETY:
-- 1. Does NOT drop/alter existing tables, UI, orders, customers, or products.
-- 2. Clearly sets is_demo_data = TRUE (does not fabricate brand authorization).
-- 3. Does NOT attach unverified/broken/cartoon/generic sneaker image paths.
-- ============================================================================

BEGIN;

-- 1. Ensure all 14 requested International & Indian brands exist (slug + case-insensitive name safe)
INSERT INTO public.brands (slug, name, is_own_brand, description)
SELECT v.slug, v.name, FALSE, v.descr
FROM (VALUES
  ('converse', 'Converse', 'Multi-brand catalogue label (demo listing)'),
  ('asics', 'Asics', 'Multi-brand catalogue label (demo listing)'),
  ('skechers', 'Skechers', 'Multi-brand catalogue label (demo listing)'),
  ('campus', 'Campus', 'Indian footwear and sportswear brand (demo listing)'),
  ('asian', 'Asian', 'Indian footwear and activewear brand (demo listing)'),
  ('red-tape', 'Red Tape', 'Indian footwear, apparel and bags brand (demo listing)'),
  ('hrx', 'HRX', 'Indian activewear and performance brand (demo listing)'),
  ('sparx', 'Sparx', 'Indian sports and everyday footwear brand (demo listing)')
) AS v(slug, name, descr)
WHERE NOT EXISTS (SELECT 1 FROM public.brands b WHERE b.slug = v.slug OR LOWER(b.name) = LOWER(v.name));

-- 2. Ensure the 6 target categories exist
INSERT INTO public.categories (slug, name, department, sort_order) VALUES
  ('accessories-gear', 'Accessories & Care', 'accessories', 4),
  ('acc-socks', 'Cushion Crew Socks', 'accessories', 42),
  ('acc-bags', 'Gym & Sneaker Bags', 'accessories', 44),
  ('kids-school-shoes', 'Kids Everyday Shoes', 'kids', 32),
  ('kids-tshirts', 'Kids Graphic T-Shirts', 'kids', 34),
  ('men-tshirts', 'Men Performance T-Shirts', 'men', 15)
ON CONFLICT (slug) DO NOTHING;

-- 3. Ensure option_values for new sizes & colours exist
DO $$
DECLARE
  v_ot_size UUID;
  v_ot_color UUID;
BEGIN
  SELECT id INTO v_ot_size FROM public.option_types WHERE code = 'size';
  SELECT id INTO v_ot_color FROM public.option_types WHERE code = 'color';
  INSERT INTO public.option_values (option_type_id, value, sort_order) VALUES
    (v_ot_size, 'UK 1', 1), (v_ot_size, 'UK 5', 5), (v_ot_size, 'XXL', 15),
    (v_ot_size, 'UK 6-8', 21), (v_ot_size, 'UK 9-11', 22),
    (v_ot_size, '100ml Kit', 31), (v_ot_size, '120ml Kit', 32), (v_ot_size, '150ml Bottle', 33),
    (v_ot_size, '200ml Spray', 34), (v_ot_size, '125ml Spray', 35), (v_ot_size, 'Single Box', 36),
    (v_ot_size, 'Pack of 30', 37), (v_ot_size, 'One Size (14L)', 41), (v_ot_size, 'One Size (22L)', 42),
    (v_ot_size, 'One Size (24L)', 43), (v_ot_size, 'One Size (28L)', 44), (v_ot_size, 'One Size (30L)', 45),
    (v_ot_size, 'One Size (35L)', 46), (v_ot_size, 'One Size (39L)', 47), (v_ot_size, 'One Size (60L)', 48),
    (v_ot_color, 'White', 10), (v_ot_color, 'Navy', 11), (v_ot_color, 'Cobalt Blue', 12),
    (v_ot_color, 'Charcoal', 13), (v_ot_color, 'Coral Pink', 14), (v_ot_color, 'Emerald', 15),
    (v_ot_color, 'Natural Wood', 16)
  ON CONFLICT (option_type_id, value) DO NOTHING;
END $$;

-- 4. Insert 72 products, variants, opening inventory, category links & ratings cleanly
DO $$
DECLARE
  v_pid UUID;
  v_vid UUID;
  v_bid UUID;
  v_tid UUID;
  v_cid UUID;
  v_loc UUID;
  v_tc_foot UUID;
  v_tc_app UUID;
  v_tc_acc UUID;
  v_sc_foot UUID;
  v_sc_app UUID;
  v_act_life UUID;
  v_act_run UUID;
BEGIN
  SELECT id INTO v_loc FROM public.stock_locations ORDER BY code LIMIT 1;
  SELECT id INTO v_tc_foot FROM public.tax_classes WHERE code = 'FOOTWEAR_UNCONFIGURED';
  SELECT id INTO v_tc_app FROM public.tax_classes WHERE code = 'APPAREL_UNCONFIGURED';
  SELECT id INTO v_tc_acc FROM public.tax_classes WHERE code = 'ACCESSORIES_DEMO';
  IF v_tc_acc IS NULL THEN v_tc_acc := v_tc_foot; END IF;
  SELECT id INTO v_sc_foot FROM public.size_charts WHERE size_system = 'UK' LIMIT 1;
  SELECT id INTO v_sc_app FROM public.size_charts WHERE size_system = 'APPAREL' LIMIT 1;
  SELECT id INTO v_act_life FROM public.activities WHERE slug = 'lifestyle' LIMIT 1;
  SELECT id INTO v_act_run FROM public.activities WHERE slug = 'running' LIMIT 1;

  -- [01/72] SEEKIN Essential Sneaker Cleaning Kit
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'care-seekin-essential-cleaning-kit') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'seekin';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'accessories';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'accessories-gear';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'care-seekin-essential-cleaning-kit', 'SEEKIN Essential Sneaker Cleaning Kit', 'Seekin · Unisex', 'Complete sneaker cleaning solution bottle, medium-bristle cleaning brush and microfiber towel for leather, mesh and knit uppers.',
      v_bid, v_tid, 'accessories', 'retailer_owned', v_tc_acc, NULL, 'Bio-Enzyme Cleaner + Hog Bristle Brush', 'EXP-001',
      'unisex', 'published', jsonb_build_object('demo_rating', 4.7, 'category_group', 'accessories-gear'),
      'SEEKIN Essential Sneaker Cleaning Kit | SNEAKIN', 'Complete sneaker cleaning solution bottle, medium-bristle cleaning brush and microfiber towel for leather, mesh and knit uppers.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_life IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_life) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-001-V1', '100ml Kit|Obsidian|V1', '100ml Kit', 'ONE_SIZE',
      'Obsidian', '#161616', 99900, 79900, 43945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('100ml Kit', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 65, 0, 5, 43945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 65, 43945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-001-V2', '100ml Kit|White|V2', '100ml Kit', 'ONE_SIZE',
      'White', '#F4F4F2', 99900, 79900, 43945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('100ml Kit', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 65, 0, 5, 43945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 65, 43945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for SEEKIN Essential Sneaker Cleaning Kit.', FALSE, TRUE, 'approved');
  END IF;

  -- [02/72] Puma Soft Horsehair Shoe Cleaning Brush
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'care-puma-horsehair-cleaning-brush') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'puma';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'accessories';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'accessories-gear';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'care-puma-horsehair-cleaning-brush', 'Puma Soft Horsehair Shoe Cleaning Brush', 'Puma · Unisex', 'Gentle horsehair bristle brush crafted for delicate suede, nubuck, knit mesh and leather sneaker uppers without scuffing.',
      v_bid, v_tid, 'accessories', 'retailer_owned', v_tc_acc, NULL, 'Beechwood Handle & Soft Horsehair Bristles', 'EXP-002',
      'unisex', 'published', jsonb_build_object('demo_rating', 4.6, 'category_group', 'accessories-gear'),
      'Puma Soft Horsehair Shoe Cleaning Brush | SNEAKIN', 'Gentle horsehair bristle brush crafted for delicate suede, nubuck, knit mesh and leather sneaker uppers without scuffing.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_life IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_life) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-002-V1', 'One Size|Obsidian|V1', 'One Size', 'ONE_SIZE',
      'Obsidian', '#161616', 49900, 39900, 21945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('One Size', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 80, 0, 5, 21945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 80, 21945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-002-V2', 'One Size|Natural Wood|V2', 'One Size', 'ONE_SIZE',
      'Natural Wood', '#C8A97E', 49900, 39900, 21945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('One Size', 'Natural Wood') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 80, 0, 5, 21945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 80, 21945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for Puma Soft Horsehair Shoe Cleaning Brush.', FALSE, TRUE, 'approved');
  END IF;

  -- [03/72] Adidas Instant Foam Shoe Cleaning Solution
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'care-adidas-foam-cleaning-solution') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'adidas';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'accessories';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'accessories-gear';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'care-adidas-foam-cleaning-solution', 'Adidas Instant Foam Shoe Cleaning Solution', 'Adidas · Unisex', 'Quick-lather waterless foaming cleaner designed to lift dirt and road stains from midsoles, canvas and synthetic uppers.',
      v_bid, v_tid, 'accessories', 'retailer_owned', v_tc_acc, NULL, 'Plant-Derived Foaming Surfactant Formula', 'EXP-003',
      'unisex', 'published', jsonb_build_object('demo_rating', 4.5, 'category_group', 'accessories-gear'),
      'Adidas Instant Foam Shoe Cleaning Solution | SNEAKIN', 'Quick-lather waterless foaming cleaner designed to lift dirt and road stains from midsoles, canvas and synthetic uppers.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_life IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_life) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-003-V1', '150ml Bottle|White|V1', '150ml Bottle', 'ONE_SIZE',
      'White', '#F4F4F2', 69900, 54900, 30195, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('150ml Bottle', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 70, 0, 5, 30195) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 70, 30195, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 4, 'Verified Category Addition Rating', 'Demo rating entry for Adidas Instant Foam Shoe Cleaning Solution.', FALSE, TRUE, 'approved');
  END IF;

  -- [04/72] Vans Hydro-Shield Sneaker Protection Spray
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'care-vans-water-stain-protector-spray') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'vans';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'accessories';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'accessories-gear';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'care-vans-water-stain-protector-spray', 'Vans Hydro-Shield Sneaker Protection Spray', 'Vans · Unisex', 'Breathable water-and-stain barrier spray that shields suede, canvas and woven mesh sneakers against rain and everyday spills.',
      v_bid, v_tid, 'accessories', 'retailer_owned', v_tc_acc, NULL, 'Fluorocarbon-Free Repellent Mist', 'EXP-004',
      'unisex', 'published', jsonb_build_object('demo_rating', 4.6, 'category_group', 'accessories-gear'),
      'Vans Hydro-Shield Sneaker Protection Spray | SNEAKIN', 'Breathable water-and-stain barrier spray that shields suede, canvas and woven mesh sneakers against rain and everyday spills.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_life IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_life) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-004-V1', '200ml Spray|Obsidian|V1', '200ml Spray', 'ONE_SIZE',
      'Obsidian', '#161616', 89900, 69900, 38445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('200ml Spray', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 55, 0, 5, 38445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 55, 38445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for Vans Hydro-Shield Sneaker Protection Spray.', FALSE, TRUE, 'approved');
  END IF;

  -- [05/72] Reebok Fresh-Step Anti-Odour Shoe Deodorant
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'care-reebok-fresh-step-shoe-deodorant') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'reebok';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'accessories';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'accessories-gear';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'care-reebok-fresh-step-shoe-deodorant', 'Reebok Fresh-Step Anti-Odour Shoe Deodorant', 'Reebok · Unisex', 'Fast-drying antibacterial shoe deodorant spray formulated to neutralize post-workout foot odour inside sneakers and gym footwear.',
      v_bid, v_tid, 'accessories', 'retailer_owned', v_tc_acc, NULL, 'Activated Tea-Tree & Citrus Mist', 'EXP-005',
      'unisex', 'published', jsonb_build_object('demo_rating', 4.4, 'category_group', 'accessories-gear'),
      'Reebok Fresh-Step Anti-Odour Shoe Deodorant | SNEAKIN', 'Fast-drying antibacterial shoe deodorant spray formulated to neutralize post-workout foot odour inside sneakers and gym footwear.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_life IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_life) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-005-V1', '125ml Spray|Sky Pulse|V1', '125ml Spray', 'ONE_SIZE',
      'Sky Pulse', '#1EB2F8', 44900, 34900, 19195, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('125ml Spray', 'Sky Pulse') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 90, 0, 5, 19195) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 90, 19195, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 4, 'Verified Category Addition Rating', 'Demo rating entry for Reebok Fresh-Step Anti-Odour Shoe Deodorant.', FALSE, TRUE, 'approved');
  END IF;

  -- [06/72] SEEKIN Clear Magnetic Drop-Front Shoe Storage Box
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'care-seekin-magnetic-shoe-storage-box') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'seekin';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'accessories';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'accessories-gear';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'care-seekin-magnetic-shoe-storage-box', 'SEEKIN Clear Magnetic Drop-Front Shoe Storage Box', 'Seekin · Unisex', 'Stackable transparent sneaker display box with magnetic drop-front access, fitting up to UK 12 high-top sneakers dust-free.',
      v_bid, v_tid, 'accessories', 'retailer_owned', v_tc_acc, NULL, 'Heavy-Duty Polypropylene & Magnetic Acrylic Door', 'EXP-006',
      'unisex', 'published', jsonb_build_object('demo_rating', 4.8, 'category_group', 'accessories-gear'),
      'SEEKIN Clear Magnetic Drop-Front Shoe Storage Box | SNEAKIN', 'Stackable transparent sneaker display box with magnetic drop-front access, fitting up to UK 12 high-top sneakers dust-free.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_life IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_life) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-006-V1', 'Single Box|Obsidian|V1', 'Single Box', 'ONE_SIZE',
      'Obsidian', '#161616', 149900, 119900, 65945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('Single Box', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 45, 0, 5, 65945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 45, 65945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-006-V2', 'Pack of 2|White|V2', 'Pack of 2', 'ONE_SIZE',
      'White', '#F4F4F2', 149900, 119900, 65945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('Pack of 2', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 45, 0, 5, 65945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 45, 65945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for SEEKIN Clear Magnetic Drop-Front Shoe Storage Box.', FALSE, TRUE, 'approved');
  END IF;

  -- [07/72] New Balance Aromatic Cedar Adjustable Shoe Trees
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'care-new-balance-cedar-shoe-trees') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'new-balance';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'accessories';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'accessories-gear';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'care-new-balance-cedar-shoe-trees', 'New Balance Aromatic Cedar Adjustable Shoe Trees', 'New Balance · Unisex', 'Twin-tube aromatic cedarwood shoe shapers that absorb moisture after wear and prevent leather toebox creasing.',
      v_bid, v_tid, 'accessories', 'retailer_owned', v_tc_acc, NULL, 'Unfinished Red Cedar & Brushed Steel Spring', 'EXP-007',
      'unisex', 'published', jsonb_build_object('demo_rating', 4.7, 'category_group', 'accessories-gear'),
      'New Balance Aromatic Cedar Adjustable Shoe Trees | SNEAKIN', 'Twin-tube aromatic cedarwood shoe shapers that absorb moisture after wear and prevent leather toebox creasing.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_life IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_life) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-007-V1', 'UK 6-8|Natural Wood|V1', 'UK 6-8', 'ONE_SIZE',
      'Natural Wood', '#C8A97E', 129900, 99900, 54945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 6-8', 'Natural Wood') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 40, 0, 5, 54945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 40, 54945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-007-V2', 'UK 9-11|Natural Wood|V2', 'UK 9-11', 'ONE_SIZE',
      'Natural Wood', '#C8A97E', 129900, 99900, 54945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 9-11', 'Natural Wood') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 40, 0, 5, 54945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 40, 54945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for New Balance Aromatic Cedar Adjustable Shoe Trees.', FALSE, TRUE, 'approved');
  END IF;

  -- [08/72] Converse Suede & Rubber Midsole Eraser Care Set
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'care-converse-suede-nubuck-eraser-kit') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'converse';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'accessories';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'accessories-gear';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'care-converse-suede-nubuck-eraser-kit', 'Converse Suede & Rubber Midsole Eraser Care Set', 'Converse · Unisex', 'Two-piece dry cleaning block and nap-restoring suede brush for removing scuffs from foxing tape and brushed suede panels.',
      v_bid, v_tid, 'accessories', 'retailer_owned', v_tc_acc, NULL, 'Vulcanized Cleaning Gum & Brass-Center Brush', 'EXP-008',
      'unisex', 'published', jsonb_build_object('demo_rating', 4.5, 'category_group', 'accessories-gear'),
      'Converse Suede & Rubber Midsole Eraser Care Set | SNEAKIN', 'Two-piece dry cleaning block and nap-restoring suede brush for removing scuffs from foxing tape and brushed suede panels.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_life IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_life) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-008-V1', 'One Size|White|V1', 'One Size', 'ONE_SIZE',
      'White', '#F4F4F2', 54900, 44900, 24695, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('One Size', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 75, 0, 5, 24695) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 75, 24695, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-008-V2', 'One Size|Obsidian|V2', 'One Size', 'ONE_SIZE',
      'Obsidian', '#161616', 54900, 44900, 24695, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('One Size', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 75, 0, 5, 24695) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 75, 24695, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 4, 'Verified Category Addition Rating', 'Demo rating entry for Converse Suede & Rubber Midsole Eraser Care Set.', FALSE, TRUE, 'approved');
  END IF;

  -- [09/72] HRX Breathable Sneaker Crease Shields (Pair)
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'care-hrx-toebox-crease-guards') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'hrx';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'accessories';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'accessories-gear';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'care-hrx-toebox-crease-guards', 'HRX Breathable Sneaker Crease Shields (Pair)', 'Hrx · Unisex', 'Slim vented anti-crease toebox inserts trimmed to fit low-top court sneakers comfortably without pinching.',
      v_bid, v_tid, 'accessories', 'retailer_owned', v_tc_acc, NULL, 'Flexible Perforated TPE Polymer', 'EXP-009',
      'unisex', 'published', jsonb_build_object('demo_rating', 4.3, 'category_group', 'accessories-gear'),
      'HRX Breathable Sneaker Crease Shields (Pair) | SNEAKIN', 'Slim vented anti-crease toebox inserts trimmed to fit low-top court sneakers comfortably without pinching.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_life IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_life) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-009-V1', 'UK 6-8|Obsidian|V1', 'UK 6-8', 'ONE_SIZE',
      'Obsidian', '#161616', 34900, 24900, 13695, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 6-8', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 110, 0, 5, 13695) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 110, 13695, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-009-V2', 'UK 9-11|White|V2', 'UK 9-11', 'ONE_SIZE',
      'White', '#F4F4F2', 34900, 24900, 13695, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 9-11', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 110, 0, 5, 13695) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 110, 13695, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 4, 'Verified Category Addition Rating', 'Demo rating entry for HRX Breathable Sneaker Crease Shields (Pair).', FALSE, TRUE, 'approved');
  END IF;

  -- [10/72] Nike Quick-Clean Sneaker Care Wipes (30 Pack)
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'care-nike-on-the-go-cleaning-wipes') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'nike';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'accessories';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'accessories-gear';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'care-nike-on-the-go-cleaning-wipes', 'Nike Quick-Clean Sneaker Care Wipes (30 Pack)', 'Nike · Unisex', 'Individually sealed textured sneaker wipes with smooth and dotted scrubbing surfaces for instant travel touch-ups.',
      v_bid, v_tid, 'accessories', 'retailer_owned', v_tc_acc, NULL, 'Dual-Textured Embossed Cleaning Cloths', 'EXP-010',
      'unisex', 'published', jsonb_build_object('demo_rating', 4.6, 'category_group', 'accessories-gear'),
      'Nike Quick-Clean Sneaker Care Wipes (30 Pack) | SNEAKIN', 'Individually sealed textured sneaker wipes with smooth and dotted scrubbing surfaces for instant travel touch-ups.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_life IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_life) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-010-V1', 'Pack of 30|White|V1', 'Pack of 30', 'ONE_SIZE',
      'White', '#F4F4F2', 59900, 49900, 27445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('Pack of 30', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 95, 0, 5, 27445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 95, 27445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for Nike Quick-Clean Sneaker Care Wipes (30 Pack).', FALSE, TRUE, 'approved');
  END IF;

  -- [11/72] Skechers Dual-Density Memory Heel & Arch Insoles
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'care-skechers-gel-heel-cushion-insoles') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'skechers';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'accessories';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'accessories-gear';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'care-skechers-gel-heel-cushion-insoles', 'Skechers Dual-Density Memory Heel & Arch Insoles', 'Skechers · Unisex', 'Trim-to-fit shock-absorbing sneaker insoles delivering extra heel rebound for long standing shifts and daily walks.',
      v_bid, v_tid, 'accessories', 'retailer_owned', v_tc_acc, NULL, 'Cooling Gel & Perforated EVA Foam', 'EXP-011',
      'unisex', 'published', jsonb_build_object('demo_rating', 4.7, 'category_group', 'accessories-gear'),
      'Skechers Dual-Density Memory Heel & Arch Insoles | SNEAKIN', 'Trim-to-fit shock-absorbing sneaker insoles delivering extra heel rebound for long standing shifts and daily walks.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_life IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_life) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-011-V1', 'UK 6-8|Cobalt Blue|V1', 'UK 6-8', 'ONE_SIZE',
      'Cobalt Blue', '#2563EB', 79900, 59900, 32945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 6-8', 'Cobalt Blue') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 60, 0, 5, 32945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 60, 32945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-011-V2', 'UK 9-11|Obsidian|V2', 'UK 9-11', 'ONE_SIZE',
      'Obsidian', '#161616', 79900, 59900, 32945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 9-11', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 60, 0, 5, 32945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 60, 32945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for Skechers Dual-Density Memory Heel & Arch Insoles.', FALSE, TRUE, 'approved');
  END IF;

  -- [12/72] Campus Complete Footwear Maintenance Kit
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'care-campus-complete-maintenance-kit') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'campus';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'accessories';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'accessories-gear';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'care-campus-complete-maintenance-kit', 'Campus Complete Footwear Maintenance Kit', 'Campus · Unisex', 'Everyday Indian footwear maintenance combo with deep outsole brush, mild cleaner gel and lint-free drying cloth.',
      v_bid, v_tid, 'accessories', 'retailer_owned', v_tc_acc, NULL, 'Cleaner Solution + Hard Sole Brush + Cloth', 'EXP-012',
      'unisex', 'published', jsonb_build_object('demo_rating', 4.5, 'category_group', 'accessories-gear'),
      'Campus Complete Footwear Maintenance Kit | SNEAKIN', 'Everyday Indian footwear maintenance combo with deep outsole brush, mild cleaner gel and lint-free drying cloth.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_life IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_life) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-012-V1', '120ml Kit|Navy|V1', '120ml Kit', 'ONE_SIZE',
      'Navy', '#1E293B', 79900, 64900, 35695, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('120ml Kit', 'Navy') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 70, 0, 5, 35695) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 70, 35695, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-012-V2', '120ml Kit|White|V2', '120ml Kit', 'ONE_SIZE',
      'White', '#F4F4F2', 79900, 64900, 35695, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('120ml Kit', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 70, 0, 5, 35695) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 70, 35695, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 4, 'Verified Category Addition Rating', 'Demo rating entry for Campus Complete Footwear Maintenance Kit.', FALSE, TRUE, 'approved');
  END IF;

  -- [13/72] Nike Everyday Plus Cushioned Training Crew Socks (3-Pack)
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'socks-nike-everyday-plus-crew-3pk') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'nike';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'accessories';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'acc-socks';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'socks-nike-everyday-plus-crew-3pk', 'Nike Everyday Plus Cushioned Training Crew Socks (3-Pack)', 'Nike · Unisex', 'Sweat-wicking high crew socks with thick terry footbed cushioning and snug ribbed arch band for training and court wear.',
      v_bid, v_tid, 'accessories', 'retailer_owned', v_tc_acc, NULL, '68% Cotton / 29% Polyester / 3% Elastane', 'EXP-013',
      'unisex', 'published', jsonb_build_object('demo_rating', 4.8, 'category_group', 'acc-socks'),
      'Nike Everyday Plus Cushioned Training Crew Socks (3-Pack) | SNEAKIN', 'Sweat-wicking high crew socks with thick terry footbed cushioning and snug ribbed arch band for training and court wear.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-013-V1', 'S|White|V1', 'S', 'ONE_SIZE',
      'White', '#F4F4F2', 119500, 99900, 54945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('S', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 120, 0, 5, 54945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 120, 54945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-013-V2', 'M|Obsidian|V2', 'M', 'ONE_SIZE',
      'Obsidian', '#161616', 119500, 99900, 54945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('M', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 120, 0, 5, 54945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 120, 54945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-013-V3', 'L|White|V3', 'L', 'ONE_SIZE',
      'White', '#F4F4F2', 119500, 99900, 54945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('L', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 120, 0, 5, 54945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 120, 54945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for Nike Everyday Plus Cushioned Training Crew Socks (3-Pack).', FALSE, TRUE, 'approved');
  END IF;

  -- [14/72] Adidas Cushioned Sportswear High Crew Socks (3-Pack)
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'socks-adidas-cushioned-crew-3pk') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'adidas';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'accessories';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'acc-socks';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'socks-adidas-cushioned-crew-3pk', 'Adidas Cushioned Sportswear High Crew Socks (3-Pack)', 'Adidas · Unisex', 'Classic three-stripe cuffed crew socks offering heel-to-toe anatomical padding and linked toe seams.',
      v_bid, v_tid, 'accessories', 'retailer_owned', v_tc_acc, NULL, '62% Cotton / 35% Recycled Polyester / 3% Elastane', 'EXP-014',
      'unisex', 'published', jsonb_build_object('demo_rating', 4.7, 'category_group', 'acc-socks'),
      'Adidas Cushioned Sportswear High Crew Socks (3-Pack) | SNEAKIN', 'Classic three-stripe cuffed crew socks offering heel-to-toe anatomical padding and linked toe seams.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-014-V1', 'S|White|V1', 'S', 'ONE_SIZE',
      'White', '#F4F4F2', 99900, 79900, 43945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('S', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 110, 0, 5, 43945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 110, 43945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-014-V2', 'M|Obsidian|V2', 'M', 'ONE_SIZE',
      'Obsidian', '#161616', 99900, 79900, 43945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('M', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 110, 0, 5, 43945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 110, 43945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-014-V3', 'L|White|V3', 'L', 'ONE_SIZE',
      'White', '#F4F4F2', 99900, 79900, 43945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('L', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 110, 0, 5, 43945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 110, 43945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for Adidas Cushioned Sportswear High Crew Socks (3-Pack).', FALSE, TRUE, 'approved');
  END IF;

  -- [15/72] Puma Men's Terry Cushioned Sports Crew Socks (3-Pack)
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'socks-puma-mens-sport-crew-3pk') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'puma';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'accessories';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'acc-socks';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'socks-puma-mens-sport-crew-3pk', 'Puma Men''s Terry Cushioned Sports Crew Socks (3-Pack)', 'Puma · Men', 'Breathable men''s sports crew socks with ventilated mesh instep zones and durable reinforced heel pocket.',
      v_bid, v_tid, 'accessories', 'retailer_owned', v_tc_acc, NULL, '76% Combed Cotton / 21% Polyamide / 3% Elastane', 'EXP-015',
      'men', 'published', jsonb_build_object('demo_rating', 4.6, 'category_group', 'acc-socks'),
      'Puma Men''s Terry Cushioned Sports Crew Socks (3-Pack) | SNEAKIN', 'Breathable men''s sports crew socks with ventilated mesh instep zones and durable reinforced heel pocket.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-015-V1', 'M|Obsidian|V1', 'M', 'ONE_SIZE',
      'Obsidian', '#161616', 79900, 64900, 35695, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('M', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 95, 0, 5, 35695) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 95, 35695, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-015-V2', 'L|Charcoal|V2', 'L', 'ONE_SIZE',
      'Charcoal', '#374151', 79900, 64900, 35695, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('L', 'Charcoal') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 95, 0, 5, 35695) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 95, 35695, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-015-V3', 'XL|Obsidian|V3', 'XL', 'ONE_SIZE',
      'Obsidian', '#161616', 79900, 64900, 35695, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('XL', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 95, 0, 5, 35695) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 95, 35695, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for Puma Men''s Terry Cushioned Sports Crew Socks (3-Pack).', FALSE, TRUE, 'approved');
  END IF;

  -- [16/72] New Balance Women's Cushioned Cotton Crew Socks (3-Pack)
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'socks-nb-womens-arch-crew-3pk') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'new-balance';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'accessories';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'acc-socks';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'socks-nb-womens-arch-crew-3pk', 'New Balance Women''s Cushioned Cotton Crew Socks (3-Pack)', 'New Balance · Women', 'Soft combed-cotton women''s crew socks engineered with gentle midfoot compression and seam-free toe comfort.',
      v_bid, v_tid, 'accessories', 'retailer_owned', v_tc_acc, NULL, '74% Combed Cotton / 23% Nylon / 3% Spandex', 'EXP-016',
      'women', 'published', jsonb_build_object('demo_rating', 4.7, 'category_group', 'acc-socks'),
      'New Balance Women''s Cushioned Cotton Crew Socks (3-Pack) | SNEAKIN', 'Soft combed-cotton women''s crew socks engineered with gentle midfoot compression and seam-free toe comfort.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-016-V1', 'S|Energy Pink|V1', 'S', 'ONE_SIZE',
      'Energy Pink', '#F04485', 89900, 74900, 41195, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('S', 'Energy Pink') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 85, 0, 5, 41195) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 85, 41195, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-016-V2', 'M|White|V2', 'M', 'ONE_SIZE',
      'White', '#F4F4F2', 89900, 74900, 41195, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('M', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 85, 0, 5, 41195) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 85, 41195, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for New Balance Women''s Cushioned Cotton Crew Socks (3-Pack).', FALSE, TRUE, 'approved');
  END IF;

  -- [17/72] Reebok Active Cushion Low Ankle Socks (3-Pack)
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'socks-reebok-ankle-training-3pk') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'reebok';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'accessories';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'acc-socks';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'socks-reebok-ankle-training-3pk', 'Reebok Active Cushion Low Ankle Socks (3-Pack)', 'Reebok · Unisex', 'Low-cut athletic ankle socks featuring anti-blister heel tab padding for running and studio sessions.',
      v_bid, v_tid, 'accessories', 'retailer_owned', v_tc_acc, NULL, '70% Cotton / 27% Polyester / 3% Elastane', 'EXP-017',
      'unisex', 'published', jsonb_build_object('demo_rating', 4.5, 'category_group', 'acc-socks'),
      'Reebok Active Cushion Low Ankle Socks (3-Pack) | SNEAKIN', 'Low-cut athletic ankle socks featuring anti-blister heel tab padding for running and studio sessions.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-017-V1', 'S|White|V1', 'S', 'ONE_SIZE',
      'White', '#F4F4F2', 69900, 54900, 30195, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('S', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 100, 0, 5, 30195) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 100, 30195, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-017-V2', 'M|Navy|V2', 'M', 'ONE_SIZE',
      'Navy', '#1E293B', 69900, 54900, 30195, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('M', 'Navy') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 100, 0, 5, 30195) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 100, 30195, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-017-V3', 'L|White|V3', 'L', 'ONE_SIZE',
      'White', '#F4F4F2', 69900, 54900, 30195, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('L', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 100, 0, 5, 30195) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 100, 30195, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 4, 'Verified Category Addition Rating', 'Demo rating entry for Reebok Active Cushion Low Ankle Socks (3-Pack).', FALSE, TRUE, 'approved');
  END IF;

  -- [18/72] Vans Classic Jacquard Checker Crew Socks
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'socks-vans-classic-crew-single') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'vans';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'accessories';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'acc-socks';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'socks-vans-classic-crew-single', 'Vans Classic Jacquard Checker Crew Socks', 'Vans · Unisex', 'Ribbed street-style high crew socks in thick combed cotton built to pair cleanly with vulcanized low-top sneakers.',
      v_bid, v_tid, 'accessories', 'retailer_owned', v_tc_acc, NULL, '72% Cotton / 22% Nylon / 6% Elastane', 'EXP-018',
      'unisex', 'published', jsonb_build_object('demo_rating', 4.6, 'category_group', 'acc-socks'),
      'Vans Classic Jacquard Checker Crew Socks | SNEAKIN', 'Ribbed street-style high crew socks in thick combed cotton built to pair cleanly with vulcanized low-top sneakers.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-018-V1', 'One Size|Obsidian|V1', 'One Size', 'ONE_SIZE',
      'Obsidian', '#161616', 59900, 49900, 27445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('One Size', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 75, 0, 5, 27445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 75, 27445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-018-V2', 'L|Solar Amber|V2', 'L', 'ONE_SIZE',
      'Solar Amber', '#EFAA21', 59900, 49900, 27445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('L', 'Solar Amber') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 75, 0, 5, 27445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 75, 27445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for Vans Classic Jacquard Checker Crew Socks.', FALSE, TRUE, 'approved');
  END IF;

  -- [19/72] Converse All Star Ribbed High Crew Socks (2-Pack)
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'socks-converse-ribbed-high-crew-2pk') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'converse';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'accessories';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'acc-socks';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'socks-converse-ribbed-high-crew-2pk', 'Converse All Star Ribbed High Crew Socks (2-Pack)', 'Converse · Unisex', 'Retro varsity-ribbed high-crew cotton socks with extra sole cushion tailored for high-top and classic canvas footwear.',
      v_bid, v_tid, 'accessories', 'retailer_owned', v_tc_acc, NULL, '78% Cotton / 19% Polyester / 3% Elastane', 'EXP-019',
      'unisex', 'published', jsonb_build_object('demo_rating', 4.5, 'category_group', 'acc-socks'),
      'Converse All Star Ribbed High Crew Socks (2-Pack) | SNEAKIN', 'Retro varsity-ribbed high-crew cotton socks with extra sole cushion tailored for high-top and classic canvas footwear.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-019-V1', 'S|White|V1', 'S', 'ONE_SIZE',
      'White', '#F4F4F2', 69900, 57900, 31845, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('S', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 80, 0, 5, 31845) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 80, 31845, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-019-V2', 'M|Obsidian|V2', 'M', 'ONE_SIZE',
      'Obsidian', '#161616', 69900, 57900, 31845, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('M', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 80, 0, 5, 31845) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 80, 31845, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-019-V3', 'L|White|V3', 'L', 'ONE_SIZE',
      'White', '#F4F4F2', 69900, 57900, 31845, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('L', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 80, 0, 5, 31845) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 80, 31845, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 4, 'Verified Category Addition Rating', 'Demo rating entry for Converse All Star Ribbed High Crew Socks (2-Pack).', FALSE, TRUE, 'approved');
  END IF;

  -- [20/72] Asics Kayano Cushioned Running Crew Socks
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'socks-asics-running-crew-single') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'asics';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'accessories';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'acc-socks';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'socks-asics-running-crew-single', 'Asics Kayano Cushioned Running Crew Socks', 'Asics · Unisex', 'Left/right anatomical running crew socks with targeted Achilles support and high-density metatarsal shock absorption.',
      v_bid, v_tid, 'accessories', 'retailer_owned', v_tc_acc, NULL, 'Moisture-Wicking Polypropylene & Nylon Blend', 'EXP-020',
      'unisex', 'published', jsonb_build_object('demo_rating', 4.8, 'category_group', 'acc-socks'),
      'Asics Kayano Cushioned Running Crew Socks | SNEAKIN', 'Left/right anatomical running crew socks with targeted Achilles support and high-density metatarsal shock absorption.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-020-V1', 'M|Cobalt Blue|V1', 'M', 'ONE_SIZE',
      'Cobalt Blue', '#2563EB', 59900, 49900, 27445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('M', 'Cobalt Blue') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 65, 0, 5, 27445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 65, 27445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-020-V2', 'L|Obsidian|V2', 'L', 'ONE_SIZE',
      'Obsidian', '#161616', 59900, 49900, 27445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('L', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 65, 0, 5, 27445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 65, 27445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for Asics Kayano Cushioned Running Crew Socks.', FALSE, TRUE, 'approved');
  END IF;

  -- [21/72] Skechers Women's Air-Mesh Cushion Ankle Socks (3-Pack)
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'socks-skechers-womens-cushion-ankle-3pk') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'skechers';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'accessories';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'acc-socks';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'socks-skechers-womens-cushion-ankle-3pk', 'Skechers Women''s Air-Mesh Cushion Ankle Socks (3-Pack)', 'Skechers · Women', 'Ultra-soft women''s daily walking ankle socks with ventilated arch mesh and plush underfoot terry.',
      v_bid, v_tid, 'accessories', 'retailer_owned', v_tc_acc, NULL, '75% Soft Combed Cotton / 22% Polyester / 3% Spandex', 'EXP-021',
      'women', 'published', jsonb_build_object('demo_rating', 4.6, 'category_group', 'acc-socks'),
      'Skechers Women''s Air-Mesh Cushion Ankle Socks (3-Pack) | SNEAKIN', 'Ultra-soft women''s daily walking ankle socks with ventilated arch mesh and plush underfoot terry.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-021-V1', 'S|Coral Pink|V1', 'S', 'ONE_SIZE',
      'Coral Pink', '#FB7185', 64900, 49900, 27445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('S', 'Coral Pink') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 90, 0, 5, 27445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 90, 27445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-021-V2', 'M|White|V2', 'M', 'ONE_SIZE',
      'White', '#F4F4F2', 64900, 49900, 27445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('M', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 90, 0, 5, 27445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 90, 27445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for Skechers Women''s Air-Mesh Cushion Ankle Socks (3-Pack).', FALSE, TRUE, 'approved');
  END IF;

  -- [22/72] HRX Active Multi-Pack Sports Crew Socks (3-Pack)
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'socks-hrx-multipack-sports-crew-3pk') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'hrx';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'accessories';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'acc-socks';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'socks-hrx-multipack-sports-crew-3pk', 'HRX Active Multi-Pack Sports Crew Socks (3-Pack)', 'Hrx · Men', 'Value 3-pair athletic crew sock pack featuring moisture-managing yarn and stay-up double-welt cuffs.',
      v_bid, v_tid, 'accessories', 'retailer_owned', v_tc_acc, NULL, 'Cotton-Rich Rapid-Dry Knit Blend', 'EXP-022',
      'men', 'published', jsonb_build_object('demo_rating', 4.4, 'category_group', 'acc-socks'),
      'HRX Active Multi-Pack Sports Crew Socks (3-Pack) | SNEAKIN', 'Value 3-pair athletic crew sock pack featuring moisture-managing yarn and stay-up double-welt cuffs.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-022-V1', 'M|Charcoal|V1', 'M', 'ONE_SIZE',
      'Charcoal', '#374151', 54900, 39900, 21945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('M', 'Charcoal') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 130, 0, 5, 21945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 130, 21945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-022-V2', 'L|Navy|V2', 'L', 'ONE_SIZE',
      'Navy', '#1E293B', 54900, 39900, 21945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('L', 'Navy') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 130, 0, 5, 21945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 130, 21945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 4, 'Verified Category Addition Rating', 'Demo rating entry for HRX Active Multi-Pack Sports Crew Socks (3-Pack).', FALSE, TRUE, 'approved');
  END IF;

  -- [23/72] Campus Everyday Comfort Combed Cotton Crew Socks (3-Pack)
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'socks-campus-cotton-crew-3pk') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'campus';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'accessories';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'acc-socks';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'socks-campus-cotton-crew-3pk', 'Campus Everyday Comfort Combed Cotton Crew Socks (3-Pack)', 'Campus · Unisex', 'Soft breathable cotton crew socks designed for Indian weather, office sneakers and daily walking comfort.',
      v_bid, v_tid, 'accessories', 'retailer_owned', v_tc_acc, NULL, '80% Pure Combed Cotton / 17% Nylon / 3% Spandex', 'EXP-023',
      'unisex', 'published', jsonb_build_object('demo_rating', 4.3, 'category_group', 'acc-socks'),
      'Campus Everyday Comfort Combed Cotton Crew Socks (3-Pack) | SNEAKIN', 'Soft breathable cotton crew socks designed for Indian weather, office sneakers and daily walking comfort.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-023-V1', 'M|Obsidian|V1', 'M', 'ONE_SIZE',
      'Obsidian', '#161616', 44900, 34900, 19195, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('M', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 140, 0, 5, 19195) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 140, 19195, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-023-V2', 'L|White|V2', 'L', 'ONE_SIZE',
      'White', '#F4F4F2', 44900, 34900, 19195, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('L', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 140, 0, 5, 19195) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 140, 19195, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 4, 'Verified Category Addition Rating', 'Demo rating entry for Campus Everyday Comfort Combed Cotton Crew Socks (3-Pack).', FALSE, TRUE, 'approved');
  END IF;

  -- [24/72] Red Tape Men's Arch-Support Ankle & Crew Pack (3-Pack)
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'socks-red-tape-mens-cushioned-3pk') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'red-tape';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'accessories';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'acc-socks';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'socks-red-tape-mens-cushioned-3pk', 'Red Tape Men''s Arch-Support Ankle & Crew Pack (3-Pack)', 'Red Tape · Men', 'Durable ribbed cushioned men''s socks with odor-resistant finish and reinforced heel/toe zones.',
      v_bid, v_tid, 'accessories', 'retailer_owned', v_tc_acc, NULL, 'Organic Cotton & Elastane Stretch Knit', 'EXP-024',
      'men', 'published', jsonb_build_object('demo_rating', 4.5, 'category_group', 'acc-socks'),
      'Red Tape Men''s Arch-Support Ankle & Crew Pack (3-Pack) | SNEAKIN', 'Durable ribbed cushioned men''s socks with odor-resistant finish and reinforced heel/toe zones.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-024-V1', 'M|Navy|V1', 'M', 'ONE_SIZE',
      'Navy', '#1E293B', 49900, 39900, 21945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('M', 'Navy') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 105, 0, 5, 21945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 105, 21945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-024-V2', 'L|Obsidian|V2', 'L', 'ONE_SIZE',
      'Obsidian', '#161616', 49900, 39900, 21945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('L', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 105, 0, 5, 21945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 105, 21945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 4, 'Verified Category Addition Rating', 'Demo rating entry for Red Tape Men''s Arch-Support Ankle & Crew Pack (3-Pack).', FALSE, TRUE, 'approved');
  END IF;

  -- [25/72] Nike Brasilia 9.5 Medium Training Duffel Bag (60L)
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'bags-nike-brasilia-gym-duffel') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'nike';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'accessories';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'acc-bags';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'bags-nike-brasilia-gym-duffel', 'Nike Brasilia 9.5 Medium Training Duffel Bag (60L)', 'Nike · Unisex', 'Spacious gym duffel featuring a ventilated zippered shoe compartment, coated water-resistant bottom and padded shoulder strap.',
      v_bid, v_tid, 'accessories', 'retailer_owned', v_tc_acc, NULL, '100% Coated Ripstop Polyester', 'EXP-025',
      'unisex', 'published', jsonb_build_object('demo_rating', 4.8, 'category_group', 'acc-bags'),
      'Nike Brasilia 9.5 Medium Training Duffel Bag (60L) | SNEAKIN', 'Spacious gym duffel featuring a ventilated zippered shoe compartment, coated water-resistant bottom and padded shoulder strap.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_life IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_life) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-025-V1', 'One Size (60L)|Obsidian|V1', 'One Size (60L)', 'ONE_SIZE',
      'Obsidian', '#161616', 289500, 249900, 137445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('One Size (60L)', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 45, 0, 5, 137445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 45, 137445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-025-V2', 'One Size (60L)|Navy|V2', 'One Size (60L)', 'ONE_SIZE',
      'Navy', '#1E293B', 289500, 249900, 137445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('One Size (60L)', 'Navy') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 45, 0, 5, 137445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 45, 137445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for Nike Brasilia 9.5 Medium Training Duffel Bag (60L).', FALSE, TRUE, 'approved');
  END IF;

  -- [26/72] Adidas Linear Essentials Duffel Bag with Shoe Pocket
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'bags-adidas-linear-training-duffel') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'adidas';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'accessories';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'acc-bags';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'bags-adidas-linear-training-duffel', 'Adidas Linear Essentials Duffel Bag with Shoe Pocket', 'Adidas · Unisex', 'Organized workout duffel bag with separate vented sneaker compartment, side bottle mesh pocket and dual grab handles.',
      v_bid, v_tid, 'accessories', 'retailer_owned', v_tc_acc, NULL, '100% Recycled Plain-Weave Polyester', 'EXP-026',
      'unisex', 'published', jsonb_build_object('demo_rating', 4.7, 'category_group', 'acc-bags'),
      'Adidas Linear Essentials Duffel Bag with Shoe Pocket | SNEAKIN', 'Organized workout duffel bag with separate vented sneaker compartment, side bottle mesh pocket and dual grab handles.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_life IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_life) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-026-V1', 'One Size (39L)|Obsidian|V1', 'One Size (39L)', 'ONE_SIZE',
      'Obsidian', '#161616', 229900, 189900, 104445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('One Size (39L)', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 50, 0, 5, 104445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 50, 104445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-026-V2', 'One Size (39L)|Cobalt Blue|V2', 'One Size (39L)', 'ONE_SIZE',
      'Cobalt Blue', '#2563EB', 229900, 189900, 104445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('One Size (39L)', 'Cobalt Blue') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 50, 0, 5, 104445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 50, 104445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for Adidas Linear Essentials Duffel Bag with Shoe Pocket.', FALSE, TRUE, 'approved');
  END IF;

  -- [27/72] Puma Phase Unisex Everyday Sports Backpack (22L)
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'bags-puma-phase-unisex-backpack') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'puma';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'accessories';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'acc-bags';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'bags-puma-phase-unisex-backpack', 'Puma Phase Unisex Everyday Sports Backpack (22L)', 'Puma · Unisex', 'Lightweight everyday sports backpack with padded shoulder straps, spacious main compartment and reflective loop detail.',
      v_bid, v_tid, 'accessories', 'retailer_owned', v_tc_acc, NULL, 'Durable 600D Polyester & Padded Mesh Back', 'EXP-027',
      'unisex', 'published', jsonb_build_object('demo_rating', 4.6, 'category_group', 'acc-bags'),
      'Puma Phase Unisex Everyday Sports Backpack (22L) | SNEAKIN', 'Lightweight everyday sports backpack with padded shoulder straps, spacious main compartment and reflective loop detail.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_life IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_life) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-027-V1', 'One Size (22L)|Obsidian|V1', 'One Size (22L)', 'ONE_SIZE',
      'Obsidian', '#161616', 149900, 119900, 65945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('One Size (22L)', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 65, 0, 5, 65945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 65, 65945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-027-V2', 'One Size (22L)|Energy Pink|V2', 'One Size (22L)', 'ONE_SIZE',
      'Energy Pink', '#F04485', 149900, 119900, 65945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('One Size (22L)', 'Energy Pink') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 65, 0, 5, 65945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 65, 65945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for Puma Phase Unisex Everyday Sports Backpack (22L).', FALSE, TRUE, 'approved');
  END IF;

  -- [28/72] New Balance Athletics Sneaker Travel & Storage Case
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'bags-nb-athletics-shoe-compartment-bag') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'new-balance';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'accessories';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'acc-bags';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'bags-nb-athletics-shoe-compartment-bag', 'New Balance Athletics Sneaker Travel & Storage Case', 'New Balance · Unisex', 'Structured sneaker travel carryall engineered with adjustable padded dividers holding 2 pairs plus care bottle sleeves.',
      v_bid, v_tid, 'accessories', 'retailer_owned', v_tc_acc, NULL, '420D Nylon & Structured EVA Dividers', 'EXP-028',
      'unisex', 'published', jsonb_build_object('demo_rating', 4.7, 'category_group', 'acc-bags'),
      'New Balance Athletics Sneaker Travel & Storage Case | SNEAKIN', 'Structured sneaker travel carryall engineered with adjustable padded dividers holding 2 pairs plus care bottle sleeves.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_life IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_life) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-028-V1', 'One Size|Charcoal|V1', 'One Size', 'ONE_SIZE',
      'Charcoal', '#374151', 249900, 199900, 109945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('One Size', 'Charcoal') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 35, 0, 5, 109945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 35, 109945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-028-V2', 'One Size|Obsidian|V2', 'One Size', 'ONE_SIZE',
      'Obsidian', '#161616', 249900, 199900, 109945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('One Size', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 35, 0, 5, 109945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 35, 109945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for New Balance Athletics Sneaker Travel & Storage Case.', FALSE, TRUE, 'approved');
  END IF;

  -- [29/72] Reebok Active Core Compact Gym Training Duffel
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'bags-reebok-active-core-gym-bag') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'reebok';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'accessories';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'acc-bags';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'bags-reebok-active-core-gym-bag', 'Reebok Active Core Compact Gym Training Duffel', 'Reebok · Men', 'Compact daily gym duffel bag with wet/dry shoe separator sleeve and quick-access outer zip pocket.',
      v_bid, v_tid, 'accessories', 'retailer_owned', v_tc_acc, NULL, 'Water-Repellent Woven Polyester', 'EXP-029',
      'men', 'published', jsonb_build_object('demo_rating', 4.5, 'category_group', 'acc-bags'),
      'Reebok Active Core Compact Gym Training Duffel | SNEAKIN', 'Compact daily gym duffel bag with wet/dry shoe separator sleeve and quick-access outer zip pocket.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_life IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_life) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-029-V1', 'One Size (30L)|Navy|V1', 'One Size (30L)', 'ONE_SIZE',
      'Navy', '#1E293B', 179900, 144900, 79695, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('One Size (30L)', 'Navy') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 55, 0, 5, 79695) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 55, 79695, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-029-V2', 'One Size (30L)|Obsidian|V2', 'One Size (30L)', 'ONE_SIZE',
      'Obsidian', '#161616', 179900, 144900, 79695, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('One Size (30L)', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 55, 0, 5, 79695) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 55, 79695, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 4, 'Verified Category Addition Rating', 'Demo rating entry for Reebok Active Core Compact Gym Training Duffel.', FALSE, TRUE, 'approved');
  END IF;

  -- [30/72] Vans Old Skool Drop Unisex Street Backpack (22L)
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'bags-vans-old-skool-backpack') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'vans';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'accessories';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'acc-bags';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'bags-vans-old-skool-backpack', 'Vans Old Skool Drop Unisex Street Backpack (22L)', 'Vans · Unisex', 'Iconic two-pocket skate & lifestyle backpack with padded internal 15-inch sleeve and reinforced base.',
      v_bid, v_tid, 'accessories', 'retailer_owned', v_tc_acc, NULL, 'Heavy Canvas Polyester & Padded Laptop Sleeve', 'EXP-030',
      'unisex', 'published', jsonb_build_object('demo_rating', 4.7, 'category_group', 'acc-bags'),
      'Vans Old Skool Drop Unisex Street Backpack (22L) | SNEAKIN', 'Iconic two-pocket skate & lifestyle backpack with padded internal 15-inch sleeve and reinforced base.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_life IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_life) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-030-V1', 'One Size (22L)|Obsidian|V1', 'One Size (22L)', 'ONE_SIZE',
      'Obsidian', '#161616', 249900, 209900, 115445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('One Size (22L)', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 40, 0, 5, 115445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 40, 115445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-030-V2', 'One Size (22L)|Emerald|V2', 'One Size (22L)', 'ONE_SIZE',
      'Emerald', '#10B981', 249900, 209900, 115445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('One Size (22L)', 'Emerald') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 40, 0, 5, 115445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 40, 115445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for Vans Old Skool Drop Unisex Street Backpack (22L).', FALSE, TRUE, 'approved');
  END IF;

  -- [31/72] Converse Go 2 Unisex Street & Gym Backpack (24L)
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'bags-converse-go-2-sports-backpack') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'converse';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'accessories';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'acc-bags';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'bags-converse-go-2-sports-backpack', 'Converse Go 2 Unisex Street & Gym Backpack (24L)', 'Converse · Unisex', 'Streamlined carry-all backpack with dual water bottle holsters, front organizer zip pocket and contoured straps.',
      v_bid, v_tid, 'accessories', 'retailer_owned', v_tc_acc, NULL, '600D Recycled Polyester', 'EXP-031',
      'unisex', 'published', jsonb_build_object('demo_rating', 4.6, 'category_group', 'acc-bags'),
      'Converse Go 2 Unisex Street & Gym Backpack (24L) | SNEAKIN', 'Streamlined carry-all backpack with dual water bottle holsters, front organizer zip pocket and contoured straps.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_life IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_life) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-031-V1', 'One Size (24L)|Obsidian|V1', 'One Size (24L)', 'ONE_SIZE',
      'Obsidian', '#161616', 219900, 179900, 98945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('One Size (24L)', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 45, 0, 5, 98945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 45, 98945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-031-V2', 'One Size (24L)|Ultraviolet|V2', 'One Size (24L)', 'ONE_SIZE',
      'Ultraviolet', '#A18AF8', 219900, 179900, 98945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('One Size (24L)', 'Ultraviolet') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 45, 0, 5, 98945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 45, 98945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for Converse Go 2 Unisex Street & Gym Backpack (24L).', FALSE, TRUE, 'approved');
  END IF;

  -- [32/72] Asics Runner Vented Sneaker Travel Bag
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'bags-asics-runner-shoe-travel-bag') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'asics';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'accessories';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'acc-bags';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'bags-asics-runner-shoe-travel-bag', 'Asics Runner Vented Sneaker Travel Bag', 'Asics · Unisex', 'Dedicated ventilated running shoe pouch fitting up to UK 12 trainers for clean luggage separation.',
      v_bid, v_tid, 'accessories', 'retailer_owned', v_tc_acc, NULL, 'Perforated Mesh & Ripstop Nylon', 'EXP-032',
      'unisex', 'published', jsonb_build_object('demo_rating', 4.5, 'category_group', 'acc-bags'),
      'Asics Runner Vented Sneaker Travel Bag | SNEAKIN', 'Dedicated ventilated running shoe pouch fitting up to UK 12 trainers for clean luggage separation.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-032-V1', 'One Size|Cobalt Blue|V1', 'One Size', 'ONE_SIZE',
      'Cobalt Blue', '#2563EB', 119900, 94900, 52195, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('One Size', 'Cobalt Blue') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 70, 0, 5, 52195) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 70, 52195, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-032-V2', 'One Size|Obsidian|V2', 'One Size', 'ONE_SIZE',
      'Obsidian', '#161616', 119900, 94900, 52195, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('One Size', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 70, 0, 5, 52195) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 70, 52195, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 4, 'Verified Category Addition Rating', 'Demo rating entry for Asics Runner Vented Sneaker Travel Bag.', FALSE, TRUE, 'approved');
  END IF;

  -- [33/72] Skechers Sport Quilted Gym & Studio Tote Duffel
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'bags-skechers-sport-duffel-womens') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'skechers';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'accessories';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'acc-bags';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'bags-skechers-sport-duffel-womens', 'Skechers Sport Quilted Gym & Studio Tote Duffel', 'Skechers · Women', 'Chic women''s studio gym bag featuring an external zippered shoe tunnel, mat strap and interior zip organizer.',
      v_bid, v_tid, 'accessories', 'retailer_owned', v_tc_acc, NULL, 'Lightweight Quilted Water-Resistant Nylon', 'EXP-033',
      'women', 'published', jsonb_build_object('demo_rating', 4.6, 'category_group', 'acc-bags'),
      'Skechers Sport Quilted Gym & Studio Tote Duffel | SNEAKIN', 'Chic women''s studio gym bag featuring an external zippered shoe tunnel, mat strap and interior zip organizer.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_life IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_life) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-033-V1', 'One Size (28L)|Coral Pink|V1', 'One Size (28L)', 'ONE_SIZE',
      'Coral Pink', '#FB7185', 219900, 174900, 96195, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('One Size (28L)', 'Coral Pink') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 50, 0, 5, 96195) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 50, 96195, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-033-V2', 'One Size (28L)|Obsidian|V2', 'One Size (28L)', 'ONE_SIZE',
      'Obsidian', '#161616', 219900, 174900, 96195, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('One Size (28L)', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 50, 0, 5, 96195) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 50, 96195, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for Skechers Sport Quilted Gym & Studio Tote Duffel.', FALSE, TRUE, 'approved');
  END IF;

  -- [34/72] HRX Active 28L Backpack with Bottom Shoe Compartment
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'bags-hrx-shoe-compartment-backpack') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'hrx';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'accessories';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'acc-bags';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'bags-hrx-shoe-compartment-backpack', 'HRX Active 28L Backpack with Bottom Shoe Compartment', 'Hrx · Unisex', 'Multi-purpose fitness backpack featuring a dedicated ventilated lower sneaker vault and ergonomic mesh back panel.',
      v_bid, v_tid, 'accessories', 'retailer_owned', v_tc_acc, NULL, 'Water-Resistant Jacquard Polyester', 'EXP-034',
      'unisex', 'published', jsonb_build_object('demo_rating', 4.5, 'category_group', 'acc-bags'),
      'HRX Active 28L Backpack with Bottom Shoe Compartment | SNEAKIN', 'Multi-purpose fitness backpack featuring a dedicated ventilated lower sneaker vault and ergonomic mesh back panel.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_life IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_life) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-034-V1', 'One Size (28L)|Charcoal|V1', 'One Size (28L)', 'ONE_SIZE',
      'Charcoal', '#374151', 169900, 129900, 71445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('One Size (28L)', 'Charcoal') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 75, 0, 5, 71445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 75, 71445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-034-V2', 'One Size (28L)|Obsidian|V2', 'One Size (28L)', 'ONE_SIZE',
      'Obsidian', '#161616', 169900, 129900, 71445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('One Size (28L)', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 75, 0, 5, 71445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 75, 71445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 4, 'Verified Category Addition Rating', 'Demo rating entry for HRX Active 28L Backpack with Bottom Shoe Compartment.', FALSE, TRUE, 'approved');
  END IF;

  -- [35/72] Red Tape Urban Sneaker Travel Duffel & Shoe Bag
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'bags-red-tape-sneaker-travel-duffel') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'red-tape';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'accessories';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'acc-bags';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'bags-red-tape-sneaker-travel-duffel', 'Red Tape Urban Sneaker Travel Duffel & Shoe Bag', 'Red Tape · Men', 'Weekend gym-to-travel duffel offering an isolated zip shoe pocket and reinforced grab straps.',
      v_bid, v_tid, 'accessories', 'retailer_owned', v_tc_acc, NULL, 'PU-Coated Textured Canvas & Metal Hardware', 'EXP-035',
      'men', 'published', jsonb_build_object('demo_rating', 4.4, 'category_group', 'acc-bags'),
      'Red Tape Urban Sneaker Travel Duffel & Shoe Bag | SNEAKIN', 'Weekend gym-to-travel duffel offering an isolated zip shoe pocket and reinforced grab straps.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_life IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_life) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-035-V1', 'One Size (35L)|Obsidian|V1', 'One Size (35L)', 'ONE_SIZE',
      'Obsidian', '#161616', 199900, 149900, 82445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('One Size (35L)', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 60, 0, 5, 82445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 60, 82445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-035-V2', 'One Size (35L)|Navy|V2', 'One Size (35L)', 'ONE_SIZE',
      'Navy', '#1E293B', 199900, 149900, 82445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('One Size (35L)', 'Navy') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 60, 0, 5, 82445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 60, 82445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 4, 'Verified Category Addition Rating', 'Demo rating entry for Red Tape Urban Sneaker Travel Duffel & Shoe Bag.', FALSE, TRUE, 'approved');
  END IF;

  -- [36/72] Asian Lightweight Drawstring Gym & Sneaker Storage Bag
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'bags-asian-everyday-shoe-sack') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'asian';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'accessories';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'acc-bags';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'bags-asian-everyday-shoe-sack', 'Asian Lightweight Drawstring Gym & Sneaker Storage Bag', 'Asian · Unisex', 'Compact water-shedding drawstring sack tailored for carrying running shoes, socks and a towel cleanly.',
      v_bid, v_tid, 'accessories', 'retailer_owned', v_tc_acc, NULL, 'Heavy Gauge Ripstop Nylon', 'EXP-036',
      'unisex', 'published', jsonb_build_object('demo_rating', 4.3, 'category_group', 'acc-bags'),
      'Asian Lightweight Drawstring Gym & Sneaker Storage Bag | SNEAKIN', 'Compact water-shedding drawstring sack tailored for carrying running shoes, socks and a towel cleanly.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_life IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_life) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-036-V1', 'One Size (14L)|Navy|V1', 'One Size (14L)', 'ONE_SIZE',
      'Navy', '#1E293B', 49900, 34900, 19195, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('One Size (14L)', 'Navy') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 110, 0, 5, 19195) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 110, 19195, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-036-V2', 'One Size (14L)|Obsidian|V2', 'One Size (14L)', 'ONE_SIZE',
      'Obsidian', '#161616', 49900, 34900, 19195, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('One Size (14L)', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 110, 0, 5, 19195) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 110, 19195, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 4, 'Verified Category Addition Rating', 'Demo rating entry for Asian Lightweight Drawstring Gym & Sneaker Storage Bag.', FALSE, TRUE, 'approved');
  END IF;

  -- [37/72] Nike Kids Court Low Velcro Everyday Sneakers
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'kids-nike-court-borough-low-velcro') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'nike';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'sneakers';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'kids-school-shoes';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'kids-nike-court-borough-low-velcro', 'Nike Kids Court Low Velcro Everyday Sneakers', 'Nike · Kids', 'Classic kids'' low-top court sneakers featuring easy hook-and-loop ankle strap closure and durable rubber cupsole grip.',
      v_bid, v_tid, 'kids', 'retailer_owned', v_tc_foot, v_sc_foot, 'Synthetic Leather & Hook-and-Loop Strap', 'EXP-037',
      'kids', 'published', jsonb_build_object('demo_rating', 4.8, 'category_group', 'kids-school-shoes'),
      'Nike Kids Court Low Velcro Everyday Sneakers | SNEAKIN', 'Classic kids'' low-top court sneakers featuring easy hook-and-loop ankle strap closure and durable rubber cupsole grip.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_life IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_life) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-037-V1', 'UK 1|White|V1', 'UK 1', 'UK',
      'White', '#F4F4F2', 349500, 299900, 164945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 1', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 40, 0, 5, 164945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 40, 164945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-037-V2', 'UK 2|Cobalt Blue|V2', 'UK 2', 'UK',
      'Cobalt Blue', '#2563EB', 349500, 299900, 164945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 2', 'Cobalt Blue') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 40, 0, 5, 164945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 40, 164945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-037-V3', 'UK 3|White|V3', 'UK 3', 'UK',
      'White', '#F4F4F2', 349500, 299900, 164945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 3', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 40, 0, 5, 164945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 40, 164945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-037-V4', 'UK 4|Cobalt Blue|V4', 'UK 4', 'UK',
      'Cobalt Blue', '#2563EB', 349500, 299900, 164945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 4', 'Cobalt Blue') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 40, 0, 5, 164945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 40, 164945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for Nike Kids Court Low Velcro Everyday Sneakers.', FALSE, TRUE, 'approved');
  END IF;

  -- [38/72] Adidas Kids Tensaur Everyday Velcro Running Shoes
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'kids-adidas-tensaur-run-velcro') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'adidas';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'shoes';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'kids-school-shoes';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'kids-adidas-tensaur-run-velcro', 'Adidas Kids Tensaur Everyday Velcro Running Shoes', 'Adidas · Kids', 'Featherweight kids'' school and playground running shoes with dual Velcro straps and non-marking EVA cushioning.',
      v_bid, v_tid, 'kids', 'retailer_owned', v_tc_foot, v_sc_foot, 'Breathable Mesh & EVA One-Piece Unit Sole', 'EXP-038',
      'kids', 'published', jsonb_build_object('demo_rating', 4.7, 'category_group', 'kids-school-shoes'),
      'Adidas Kids Tensaur Everyday Velcro Running Shoes | SNEAKIN', 'Featherweight kids'' school and playground running shoes with dual Velcro straps and non-marking EVA cushioning.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-038-V1', 'UK 1|Navy|V1', 'UK 1', 'UK',
      'Navy', '#1E293B', 259900, 219900, 120945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 1', 'Navy') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 55, 0, 5, 120945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 55, 120945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-038-V2', 'UK 2|Energy Pink|V2', 'UK 2', 'UK',
      'Energy Pink', '#F04485', 259900, 219900, 120945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 2', 'Energy Pink') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 55, 0, 5, 120945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 55, 120945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-038-V3', 'UK 3|Navy|V3', 'UK 3', 'UK',
      'Navy', '#1E293B', 259900, 219900, 120945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 3', 'Navy') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 55, 0, 5, 120945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 55, 120945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-038-V4', 'UK 4|Energy Pink|V4', 'UK 4', 'UK',
      'Energy Pink', '#F04485', 259900, 219900, 120945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 4', 'Energy Pink') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 55, 0, 5, 120945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 55, 120945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for Adidas Kids Tensaur Everyday Velcro Running Shoes.', FALSE, TRUE, 'approved');
  END IF;

  -- [39/72] Puma Kids Smash Fun Velcro Play Sneakers
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'kids-puma-smash-play-sneakers') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'puma';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'sneakers';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'kids-school-shoes';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'kids-puma-smash-play-sneakers', 'Puma Kids Smash Fun Velcro Play Sneakers', 'Puma · Kids', 'Colourful kids'' everyday court sneakers built with scuff-resistant synthetic leather and kid-friendly heel loop.',
      v_bid, v_tid, 'kids', 'retailer_owned', v_tc_foot, v_sc_foot, 'Soft Synthetic Upper & Removable Kinder-Fit Sockliner', 'EXP-039',
      'kids', 'published', jsonb_build_object('demo_rating', 4.6, 'category_group', 'kids-school-shoes'),
      'Puma Kids Smash Fun Velcro Play Sneakers | SNEAKIN', 'Colourful kids'' everyday court sneakers built with scuff-resistant synthetic leather and kid-friendly heel loop.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_life IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_life) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-039-V1', 'UK 1|Sky Pulse|V1', 'UK 1', 'UK',
      'Sky Pulse', '#1EB2F8', 249900, 199900, 109945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 1', 'Sky Pulse') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 50, 0, 5, 109945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 50, 109945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-039-V2', 'UK 2|White|V2', 'UK 2', 'UK',
      'White', '#F4F4F2', 249900, 199900, 109945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 2', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 50, 0, 5, 109945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 50, 109945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-039-V3', 'UK 3|Sky Pulse|V3', 'UK 3', 'UK',
      'Sky Pulse', '#1EB2F8', 249900, 199900, 109945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 3', 'Sky Pulse') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 50, 0, 5, 109945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 50, 109945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-039-V4', 'UK 4|White|V4', 'UK 4', 'UK',
      'White', '#F4F4F2', 249900, 199900, 109945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 4', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 50, 0, 5, 109945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 50, 109945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for Puma Kids Smash Fun Velcro Play Sneakers.', FALSE, TRUE, 'approved');
  END IF;

  -- [40/72] New Balance Kids 574 Everyday Hook-and-Loop Sneakers
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'kids-nb-574-hook-loop-casual') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'new-balance';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'sneakers';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'kids-school-shoes';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'kids-nb-574-hook-loop-casual', 'New Balance Kids 574 Everyday Hook-and-Loop Sneakers', 'New Balance · Kids', 'Kid-sized heritage casual sneakers offering a single wide Velcro strap and cushioned ENCAP-style midsole.',
      v_bid, v_tid, 'kids', 'retailer_owned', v_tc_foot, v_sc_foot, 'Suede/Mesh Upper & Cushioned EVA Midsole', 'EXP-040',
      'kids', 'published', jsonb_build_object('demo_rating', 4.8, 'category_group', 'kids-school-shoes'),
      'New Balance Kids 574 Everyday Hook-and-Loop Sneakers | SNEAKIN', 'Kid-sized heritage casual sneakers offering a single wide Velcro strap and cushioned ENCAP-style midsole.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_life IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_life) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-040-V1', 'UK 1|Navy|V1', 'UK 1', 'UK',
      'Navy', '#1E293B', 329900, 279900, 153945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 1', 'Navy') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 35, 0, 5, 153945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 35, 153945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-040-V2', 'UK 2|Charcoal|V2', 'UK 2', 'UK',
      'Charcoal', '#374151', 329900, 279900, 153945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 2', 'Charcoal') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 35, 0, 5, 153945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 35, 153945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-040-V3', 'UK 3|Navy|V3', 'UK 3', 'UK',
      'Navy', '#1E293B', 329900, 279900, 153945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 3', 'Navy') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 35, 0, 5, 153945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 35, 153945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-040-V4', 'UK 4|Charcoal|V4', 'UK 4', 'UK',
      'Charcoal', '#374151', 329900, 279900, 153945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 4', 'Charcoal') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 35, 0, 5, 153945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 35, 153945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for New Balance Kids 574 Everyday Hook-and-Loop Sneakers.', FALSE, TRUE, 'approved');
  END IF;

  -- [41/72] Reebok Kids Rush Runner Comfortable Play Shoes
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'kids-reebok-rush-runner-everyday') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'reebok';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'shoes';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'kids-school-shoes';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'kids-reebok-rush-runner-everyday', 'Reebok Kids Rush Runner Comfortable Play Shoes', 'Reebok · Kids', 'Cushioned kids'' running shoes with stretch laces, top Velcro strap and breathable collar lining for all-day play.',
      v_bid, v_tid, 'kids', 'retailer_owned', v_tc_foot, v_sc_foot, 'Airy Textile Mesh & Flexible Flex-Groove Sole', 'EXP-041',
      'kids', 'published', jsonb_build_object('demo_rating', 4.5, 'category_group', 'kids-school-shoes'),
      'Reebok Kids Rush Runner Comfortable Play Shoes | SNEAKIN', 'Cushioned kids'' running shoes with stretch laces, top Velcro strap and breathable collar lining for all-day play.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-041-V1', 'UK 1|Cobalt Blue|V1', 'UK 1', 'UK',
      'Cobalt Blue', '#2563EB', 219900, 179900, 98945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 1', 'Cobalt Blue') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 60, 0, 5, 98945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 60, 98945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-041-V2', 'UK 2|Coral Pink|V2', 'UK 2', 'UK',
      'Coral Pink', '#FB7185', 219900, 179900, 98945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 2', 'Coral Pink') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 60, 0, 5, 98945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 60, 98945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-041-V3', 'UK 3|Cobalt Blue|V3', 'UK 3', 'UK',
      'Cobalt Blue', '#2563EB', 219900, 179900, 98945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 3', 'Cobalt Blue') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 60, 0, 5, 98945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 60, 98945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-041-V4', 'UK 4|Coral Pink|V4', 'UK 4', 'UK',
      'Coral Pink', '#FB7185', 219900, 179900, 98945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 4', 'Coral Pink') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 60, 0, 5, 98945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 60, 98945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 4, 'Verified Category Addition Rating', 'Demo rating entry for Reebok Kids Rush Runner Comfortable Play Shoes.', FALSE, TRUE, 'approved');
  END IF;

  -- [42/72] Skechers Girls Ultra Flex Pastel Comfort Slip-On Shoes
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'kids-skechers-ultra-flex-girls') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'skechers';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'shoes';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'kids-school-shoes';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'kids-skechers-ultra-flex-girls', 'Skechers Girls Ultra Flex Pastel Comfort Slip-On Shoes', 'Skechers · Kids', 'Easy slip-on girls'' knit sneakers with ultra-soft cushioned insole and flexible articulated shock midsole.',
      v_bid, v_tid, 'kids', 'retailer_owned', v_tc_foot, v_sc_foot, 'Stretch Engineered Knit & Memory Foam Insole', 'EXP-042',
      'kids', 'published', jsonb_build_object('demo_rating', 4.8, 'category_group', 'kids-school-shoes'),
      'Skechers Girls Ultra Flex Pastel Comfort Slip-On Shoes | SNEAKIN', 'Easy slip-on girls'' knit sneakers with ultra-soft cushioned insole and flexible articulated shock midsole.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_life IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_life) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-042-V1', 'UK 1|Coral Pink|V1', 'UK 1', 'UK',
      'Coral Pink', '#FB7185', 299900, 249900, 137445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 1', 'Coral Pink') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 45, 0, 5, 137445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 45, 137445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-042-V2', 'UK 2|Ultraviolet|V2', 'UK 2', 'UK',
      'Ultraviolet', '#A18AF8', 299900, 249900, 137445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 2', 'Ultraviolet') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 45, 0, 5, 137445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 45, 137445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-042-V3', 'UK 3|Coral Pink|V3', 'UK 3', 'UK',
      'Coral Pink', '#FB7185', 299900, 249900, 137445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 3', 'Coral Pink') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 45, 0, 5, 137445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 45, 137445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-042-V4', 'UK 4|Ultraviolet|V4', 'UK 4', 'UK',
      'Ultraviolet', '#A18AF8', 299900, 249900, 137445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 4', 'Ultraviolet') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 45, 0, 5, 137445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 45, 137445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for Skechers Girls Ultra Flex Pastel Comfort Slip-On Shoes.', FALSE, TRUE, 'approved');
  END IF;

  -- [43/72] Vans Boys Old Skool Dual-Strap Skate Sneakers
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'kids-vans-old-skool-velcro-boys') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'vans';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'sneakers';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'kids-school-shoes';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'kids-vans-old-skool-velcro-boys', 'Vans Boys Old Skool Dual-Strap Skate Sneakers', 'Vans · Kids', 'Durable boys'' everyday canvas-and-suede low-tops equipped with double hook-and-loop straps and padded collar.',
      v_bid, v_tid, 'kids', 'retailer_owned', v_tc_foot, v_sc_foot, 'Canvas & Suede Overlays with Waffle Rubber Sole', 'EXP-043',
      'kids', 'published', jsonb_build_object('demo_rating', 4.7, 'category_group', 'kids-school-shoes'),
      'Vans Boys Old Skool Dual-Strap Skate Sneakers | SNEAKIN', 'Durable boys'' everyday canvas-and-suede low-tops equipped with double hook-and-loop straps and padded collar.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_life IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_life) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-043-V1', 'UK 1|Obsidian|V1', 'UK 1', 'UK',
      'Obsidian', '#161616', 279900, 239900, 131945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 1', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 40, 0, 5, 131945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 40, 131945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-043-V2', 'UK 2|Cobalt Blue|V2', 'UK 2', 'UK',
      'Cobalt Blue', '#2563EB', 279900, 239900, 131945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 2', 'Cobalt Blue') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 40, 0, 5, 131945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 40, 131945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-043-V3', 'UK 3|Obsidian|V3', 'UK 3', 'UK',
      'Obsidian', '#161616', 279900, 239900, 131945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 3', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 40, 0, 5, 131945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 40, 131945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-043-V4', 'UK 4|Cobalt Blue|V4', 'UK 4', 'UK',
      'Cobalt Blue', '#2563EB', 279900, 239900, 131945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 4', 'Cobalt Blue') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 40, 0, 5, 131945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 40, 131945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for Vans Boys Old Skool Dual-Strap Skate Sneakers.', FALSE, TRUE, 'approved');
  END IF;

  -- [44/72] Asics Kids Pre-Contend Colourful Everyday Running Shoes
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'kids-asics-pre-contend-running') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'asics';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'shoes';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'kids-school-shoes';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'kids-asics-pre-contend-running', 'Asics Kids Pre-Contend Colourful Everyday Running Shoes', 'Asics · Kids', 'High-durability kids'' athletic running shoes featuring stitched rubber toe reinforcement for active playground wear.',
      v_bid, v_tid, 'kids', 'retailer_owned', v_tc_foot, v_sc_foot, 'Reinforced Stitched Toe & Mesh Upper', 'EXP-044',
      'kids', 'published', jsonb_build_object('demo_rating', 4.7, 'category_group', 'kids-school-shoes'),
      'Asics Kids Pre-Contend Colourful Everyday Running Shoes | SNEAKIN', 'High-durability kids'' athletic running shoes featuring stitched rubber toe reinforcement for active playground wear.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-044-V1', 'UK 1|Emerald|V1', 'UK 1', 'UK',
      'Emerald', '#10B981', 269900, 224900, 123695, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 1', 'Emerald') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 45, 0, 5, 123695) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 45, 123695, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-044-V2', 'UK 2|Sky Pulse|V2', 'UK 2', 'UK',
      'Sky Pulse', '#1EB2F8', 269900, 224900, 123695, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 2', 'Sky Pulse') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 45, 0, 5, 123695) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 45, 123695, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-044-V3', 'UK 3|Emerald|V3', 'UK 3', 'UK',
      'Emerald', '#10B981', 269900, 224900, 123695, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 3', 'Emerald') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 45, 0, 5, 123695) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 45, 123695, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-044-V4', 'UK 4|Sky Pulse|V4', 'UK 4', 'UK',
      'Sky Pulse', '#1EB2F8', 269900, 224900, 123695, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 4', 'Sky Pulse') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 45, 0, 5, 123695) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 45, 123695, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for Asics Kids Pre-Contend Colourful Everyday Running Shoes.', FALSE, TRUE, 'approved');
  END IF;

  -- [45/72] Campus Kids Stride Breathable Velcro Play Shoes
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'kids-campus-stride-velcro-play') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'campus';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'shoes';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'kids-school-shoes';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'kids-campus-stride-velcro-play', 'Campus Kids Stride Breathable Velcro Play Shoes', 'Campus · Kids', 'Lightweight Indian everyday kids'' sports shoes with shock-absorbing Phylon sole and single-pull Velcro closure.',
      v_bid, v_tid, 'kids', 'retailer_owned', v_tc_foot, v_sc_foot, 'Breathable Knit Mesh & Cushioned Phylon Sole', 'EXP-045',
      'kids', 'published', jsonb_build_object('demo_rating', 4.5, 'category_group', 'kids-school-shoes'),
      'Campus Kids Stride Breathable Velcro Play Shoes | SNEAKIN', 'Lightweight Indian everyday kids'' sports shoes with shock-absorbing Phylon sole and single-pull Velcro closure.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_life IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_life) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-045-V1', 'UK 1|Navy|V1', 'UK 1', 'UK',
      'Navy', '#1E293B', 119900, 89900, 49445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 1', 'Navy') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 85, 0, 5, 49445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 85, 49445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-045-V2', 'UK 2|Solar Amber|V2', 'UK 2', 'UK',
      'Solar Amber', '#EFAA21', 119900, 89900, 49445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 2', 'Solar Amber') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 85, 0, 5, 49445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 85, 49445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-045-V3', 'UK 3|Navy|V3', 'UK 3', 'UK',
      'Navy', '#1E293B', 119900, 89900, 49445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 3', 'Navy') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 85, 0, 5, 49445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 85, 49445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-045-V4', 'UK 4|Solar Amber|V4', 'UK 4', 'UK',
      'Solar Amber', '#EFAA21', 119900, 89900, 49445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 4', 'Solar Amber') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 85, 0, 5, 49445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 85, 49445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 4, 'Verified Category Addition Rating', 'Demo rating entry for Campus Kids Stride Breathable Velcro Play Shoes.', FALSE, TRUE, 'approved');
  END IF;

  -- [46/72] Asian Boys Turbo Cushion Lightweight Everyday Shoes
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'kids-asian-turbo-everyday-boys') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'asian';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'shoes';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'kids-school-shoes';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'kids-asian-turbo-everyday-boys', 'Asian Boys Turbo Cushion Lightweight Everyday Shoes', 'Asian · Kids', 'Breathable budget-friendly boys'' running & everyday wear shoes engineered with soft heel collar protection.',
      v_bid, v_tid, 'kids', 'retailer_owned', v_tc_foot, v_sc_foot, '3D Air Mesh & Memory Foam Footbed', 'EXP-046',
      'kids', 'published', jsonb_build_object('demo_rating', 4.4, 'category_group', 'kids-school-shoes'),
      'Asian Boys Turbo Cushion Lightweight Everyday Shoes | SNEAKIN', 'Breathable budget-friendly boys'' running & everyday wear shoes engineered with soft heel collar protection.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_life IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_life) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-046-V1', 'UK 1|Cobalt Blue|V1', 'UK 1', 'UK',
      'Cobalt Blue', '#2563EB', 99900, 74900, 41195, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 1', 'Cobalt Blue') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 95, 0, 5, 41195) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 95, 41195, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-046-V2', 'UK 2|Obsidian|V2', 'UK 2', 'UK',
      'Obsidian', '#161616', 99900, 74900, 41195, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 2', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 95, 0, 5, 41195) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 95, 41195, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-046-V3', 'UK 3|Cobalt Blue|V3', 'UK 3', 'UK',
      'Cobalt Blue', '#2563EB', 99900, 74900, 41195, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 3', 'Cobalt Blue') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 95, 0, 5, 41195) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 95, 41195, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-046-V4', 'UK 4|Obsidian|V4', 'UK 4', 'UK',
      'Obsidian', '#161616', 99900, 74900, 41195, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 4', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 95, 0, 5, 41195) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 95, 41195, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 4, 'Verified Category Addition Rating', 'Demo rating entry for Asian Boys Turbo Cushion Lightweight Everyday Shoes.', FALSE, TRUE, 'approved');
  END IF;

  -- [47/72] Sparx Kids Active Velcro Casual & Play Shoes
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'kids-sparx-velcro-school-play') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'sparx';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'shoes';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'kids-school-shoes';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'kids-sparx-velcro-school-play', 'Sparx Kids Active Velcro Casual & Play Shoes', 'Sparx · Kids', 'Rugged everyday school and outdoor play shoes built with grippy TPR lugs and easy-wipe toe guard.',
      v_bid, v_tid, 'kids', 'retailer_owned', v_tc_foot, v_sc_foot, 'Washable Mesh & Moulded TPR Traction Sole', 'EXP-047',
      'kids', 'published', jsonb_build_object('demo_rating', 4.5, 'category_group', 'kids-school-shoes'),
      'Sparx Kids Active Velcro Casual & Play Shoes | SNEAKIN', 'Rugged everyday school and outdoor play shoes built with grippy TPR lugs and easy-wipe toe guard.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_life IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_life) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-047-V1', 'UK 1|Obsidian|V1', 'UK 1', 'UK',
      'Obsidian', '#161616', 104900, 84900, 46695, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 1', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 90, 0, 5, 46695) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 90, 46695, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-047-V2', 'UK 2|White|V2', 'UK 2', 'UK',
      'White', '#F4F4F2', 104900, 84900, 46695, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 2', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 90, 0, 5, 46695) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 90, 46695, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-047-V3', 'UK 3|Obsidian|V3', 'UK 3', 'UK',
      'Obsidian', '#161616', 104900, 84900, 46695, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 3', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 90, 0, 5, 46695) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 90, 46695, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-047-V4', 'UK 4|White|V4', 'UK 4', 'UK',
      'White', '#F4F4F2', 104900, 84900, 46695, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 4', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 90, 0, 5, 46695) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 90, 46695, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 4, 'Verified Category Addition Rating', 'Demo rating entry for Sparx Kids Active Velcro Casual & Play Shoes.', FALSE, TRUE, 'approved');
  END IF;

  -- [48/72] Red Tape Girls Colourblock Cushion Everyday Sneakers
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'kids-red-tape-colourful-girls-sneakers') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'red-tape';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 'sneakers';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'kids-school-shoes';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'kids-red-tape-colourful-girls-sneakers', 'Red Tape Girls Colourblock Cushion Everyday Sneakers', 'Red Tape · Kids', 'Pastel colourblock girls'' sneakers with ultra-light cushioned outsole designed for all-day casual comfort.',
      v_bid, v_tid, 'kids', 'retailer_owned', v_tc_foot, v_sc_foot, 'Soft PU Upper & Flexible EVA Sole', 'EXP-048',
      'kids', 'published', jsonb_build_object('demo_rating', 4.6, 'category_group', 'kids-school-shoes'),
      'Red Tape Girls Colourblock Cushion Everyday Sneakers | SNEAKIN', 'Pastel colourblock girls'' sneakers with ultra-light cushioned outsole designed for all-day casual comfort.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_life IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_life) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-048-V1', 'UK 1|Energy Pink|V1', 'UK 1', 'UK',
      'Energy Pink', '#F04485', 159900, 119900, 65945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 1', 'Energy Pink') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 70, 0, 5, 65945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 70, 65945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-048-V2', 'UK 2|White|V2', 'UK 2', 'UK',
      'White', '#F4F4F2', 159900, 119900, 65945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 2', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 70, 0, 5, 65945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 70, 65945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-048-V3', 'UK 3|Energy Pink|V3', 'UK 3', 'UK',
      'Energy Pink', '#F04485', 159900, 119900, 65945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 3', 'Energy Pink') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 70, 0, 5, 65945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 70, 65945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-048-V4', 'UK 4|White|V4', 'UK 4', 'UK',
      'White', '#F4F4F2', 159900, 119900, 65945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('UK 4', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 70, 0, 5, 65945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 70, 65945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for Red Tape Girls Colourblock Cushion Everyday Sneakers.', FALSE, TRUE, 'approved');
  END IF;

  -- [49/72] Nike Kids Sportswear Futura Cotton Graphic T-Shirt
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'kids-tee-nike-sportswear-futura') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'nike';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 't-shirts';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'kids-tshirts';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'kids-tee-nike-sportswear-futura', 'Nike Kids Sportswear Futura Cotton Graphic T-Shirt', 'Nike · Kids', 'Soft everyday kids'' crew-neck t-shirt with crisp chest graphic print and tagless ribbed neckband comfort.',
      v_bid, v_tid, 'kids', 'retailer_owned', v_tc_app, v_sc_app, '100% Combed Ring-Spun Cotton (170 GSM)', 'EXP-049',
      'kids', 'published', jsonb_build_object('demo_rating', 4.8, 'category_group', 'kids-tshirts'),
      'Nike Kids Sportswear Futura Cotton Graphic T-Shirt | SNEAKIN', 'Soft everyday kids'' crew-neck t-shirt with crisp chest graphic print and tagless ribbed neckband comfort.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-049-V1', 'S|Obsidian|V1', 'S', 'APPAREL',
      'Obsidian', '#161616', 129500, 104900, 57695, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('S', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 70, 0, 5, 57695) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 70, 57695, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-049-V2', 'M|White|V2', 'M', 'APPAREL',
      'White', '#F4F4F2', 129500, 104900, 57695, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('M', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 70, 0, 5, 57695) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 70, 57695, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-049-V3', 'L|Obsidian|V3', 'L', 'APPAREL',
      'Obsidian', '#161616', 129500, 104900, 57695, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('L', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 70, 0, 5, 57695) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 70, 57695, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for Nike Kids Sportswear Futura Cotton Graphic T-Shirt.', FALSE, TRUE, 'approved');
  END IF;

  -- [50/72] Adidas Kids Athletic Crest Printed T-Shirt
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'kids-tee-adidas-badge-sport-print') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'adidas';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 't-shirts';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'kids-tshirts';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'kids-tee-adidas-badge-sport-print', 'Adidas Kids Athletic Crest Printed T-Shirt', 'Adidas · Kids', 'Regular-fit kids'' sports printed tee in breathable soft single-jersey cotton for school and weekend play.',
      v_bid, v_tid, 'kids', 'retailer_owned', v_tc_app, v_sc_app, '100% Better Cotton Single Jersey', 'EXP-050',
      'kids', 'published', jsonb_build_object('demo_rating', 4.7, 'category_group', 'kids-tshirts'),
      'Adidas Kids Athletic Crest Printed T-Shirt | SNEAKIN', 'Regular-fit kids'' sports printed tee in breathable soft single-jersey cotton for school and weekend play.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-050-V1', 'S|Cobalt Blue|V1', 'S', 'APPAREL',
      'Cobalt Blue', '#2563EB', 119900, 94900, 52195, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('S', 'Cobalt Blue') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 65, 0, 5, 52195) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 65, 52195, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-050-V2', 'M|White|V2', 'M', 'APPAREL',
      'White', '#F4F4F2', 119900, 94900, 52195, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('M', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 65, 0, 5, 52195) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 65, 52195, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-050-V3', 'L|Cobalt Blue|V3', 'L', 'APPAREL',
      'Cobalt Blue', '#2563EB', 119900, 94900, 52195, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('L', 'Cobalt Blue') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 65, 0, 5, 52195) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 65, 52195, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for Adidas Kids Athletic Crest Printed T-Shirt.', FALSE, TRUE, 'approved');
  END IF;

  -- [51/72] Puma Boys Bold Sports Graphic Casual T-Shirt
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'kids-tee-puma-bold-logo-boys') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'puma';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 't-shirts';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'kids-tshirts';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'kids-tee-puma-bold-logo-boys', 'Puma Boys Bold Sports Graphic Casual T-Shirt', 'Puma · Kids', 'Vibrant boys'' everyday cotton t-shirt with breathable chest graphic artwork and reinforced shoulder taping.',
      v_bid, v_tid, 'kids', 'retailer_owned', v_tc_app, v_sc_app, '100% Cotton Jersey (165 GSM)', 'EXP-051',
      'kids', 'published', jsonb_build_object('demo_rating', 4.6, 'category_group', 'kids-tshirts'),
      'Puma Boys Bold Sports Graphic Casual T-Shirt | SNEAKIN', 'Vibrant boys'' everyday cotton t-shirt with breathable chest graphic artwork and reinforced shoulder taping.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-051-V1', 'S|Solar Amber|V1', 'S', 'APPAREL',
      'Solar Amber', '#EFAA21', 99900, 79900, 43945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('S', 'Solar Amber') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 75, 0, 5, 43945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 75, 43945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-051-V2', 'M|Navy|V2', 'M', 'APPAREL',
      'Navy', '#1E293B', 99900, 79900, 43945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('M', 'Navy') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 75, 0, 5, 43945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 75, 43945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-051-V3', 'L|Solar Amber|V3', 'L', 'APPAREL',
      'Solar Amber', '#EFAA21', 99900, 79900, 43945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('L', 'Solar Amber') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 75, 0, 5, 43945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 75, 43945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for Puma Boys Bold Sports Graphic Casual T-Shirt.', FALSE, TRUE, 'approved');
  END IF;

  -- [52/72] Vans Kids Oversized Skate Graphic Cotton T-Shirt
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'kids-tee-vans-off-the-wall-oversized') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'vans';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 't-shirts';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'kids-tshirts';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'kids-tee-vans-off-the-wall-oversized', 'Vans Kids Oversized Skate Graphic Cotton T-Shirt', 'Vans · Kids', 'Relaxed drop-shoulder oversized kids'' tee featuring back street-skate illustration and sturdy ribbed crew collar.',
      v_bid, v_tid, 'kids', 'retailer_owned', v_tc_app, v_sc_app, 'Heavyweight 200 GSM Combed Cotton', 'EXP-052',
      'kids', 'published', jsonb_build_object('demo_rating', 4.7, 'category_group', 'kids-tshirts'),
      'Vans Kids Oversized Skate Graphic Cotton T-Shirt | SNEAKIN', 'Relaxed drop-shoulder oversized kids'' tee featuring back street-skate illustration and sturdy ribbed crew collar.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-052-V1', 'S|Obsidian|V1', 'S', 'APPAREL',
      'Obsidian', '#161616', 139900, 114900, 63195, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('S', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 50, 0, 5, 63195) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 50, 63195, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-052-V2', 'M|Emerald|V2', 'M', 'APPAREL',
      'Emerald', '#10B981', 139900, 114900, 63195, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('M', 'Emerald') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 50, 0, 5, 63195) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 50, 63195, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-052-V3', 'L|Obsidian|V3', 'L', 'APPAREL',
      'Obsidian', '#161616', 139900, 114900, 63195, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('L', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 50, 0, 5, 63195) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 50, 63195, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for Vans Kids Oversized Skate Graphic Cotton T-Shirt.', FALSE, TRUE, 'approved');
  END IF;

  -- [53/72] Converse Kids All Star Retro Typographic T-Shirt
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'kids-tee-converse-all-star-retro') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'converse';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 't-shirts';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'kids-tshirts';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'kids-tee-converse-all-star-retro', 'Converse Kids All Star Retro Typographic T-Shirt', 'Converse · Kids', 'Heritage varsity-inspired casual kids'' printed cotton t-shirt in breathable everyday weight.',
      v_bid, v_tid, 'kids', 'retailer_owned', v_tc_app, v_sc_app, '100% Soft Cotton Knit', 'EXP-053',
      'kids', 'published', jsonb_build_object('demo_rating', 4.6, 'category_group', 'kids-tshirts'),
      'Converse Kids All Star Retro Typographic T-Shirt | SNEAKIN', 'Heritage varsity-inspired casual kids'' printed cotton t-shirt in breathable everyday weight.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-053-V1', 'S|White|V1', 'S', 'APPAREL',
      'White', '#F4F4F2', 109900, 89900, 49445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('S', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 60, 0, 5, 49445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 60, 49445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-053-V2', 'M|Ultraviolet|V2', 'M', 'APPAREL',
      'Ultraviolet', '#A18AF8', 109900, 89900, 49445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('M', 'Ultraviolet') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 60, 0, 5, 49445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 60, 49445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-053-V3', 'L|White|V3', 'L', 'APPAREL',
      'White', '#F4F4F2', 109900, 89900, 49445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('L', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 60, 0, 5, 49445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 60, 49445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for Converse Kids All Star Retro Typographic T-Shirt.', FALSE, TRUE, 'approved');
  END IF;

  -- [54/72] Reebok Girls Oversized Pastel Graphic Crew T-Shirt
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'kids-tee-reebok-girls-pastel-graphic') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'reebok';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 't-shirts';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'kids-tshirts';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'kids-tee-reebok-girls-pastel-graphic', 'Reebok Girls Oversized Pastel Graphic Crew T-Shirt', 'Reebok · Kids', 'Bio-washed soft pastel girls'' graphic tee with relaxed boxy fit built for playground comfort.',
      v_bid, v_tid, 'kids', 'retailer_owned', v_tc_app, v_sc_app, '100% Combed Cotton Bio-Washed', 'EXP-054',
      'kids', 'published', jsonb_build_object('demo_rating', 4.5, 'category_group', 'kids-tshirts'),
      'Reebok Girls Oversized Pastel Graphic Crew T-Shirt | SNEAKIN', 'Bio-washed soft pastel girls'' graphic tee with relaxed boxy fit built for playground comfort.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-054-V1', 'S|Coral Pink|V1', 'S', 'APPAREL',
      'Coral Pink', '#FB7185', 99900, 74900, 41195, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('S', 'Coral Pink') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 70, 0, 5, 41195) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 70, 41195, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-054-V2', 'M|White|V2', 'M', 'APPAREL',
      'White', '#F4F4F2', 99900, 74900, 41195, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('M', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 70, 0, 5, 41195) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 70, 41195, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-054-V3', 'L|Coral Pink|V3', 'L', 'APPAREL',
      'Coral Pink', '#FB7185', 99900, 74900, 41195, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('L', 'Coral Pink') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 70, 0, 5, 41195) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 70, 41195, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 4, 'Verified Category Addition Rating', 'Demo rating entry for Reebok Girls Oversized Pastel Graphic Crew T-Shirt.', FALSE, TRUE, 'approved');
  END IF;

  -- [55/72] New Balance Boys Varsity Sports Printed T-Shirt
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'kids-tee-nb-boys-athletics-printed') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'new-balance';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 't-shirts';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'kids-tshirts';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'kids-tee-nb-boys-athletics-printed', 'New Balance Boys Varsity Sports Printed T-Shirt', 'New Balance · Kids', 'Moisture-friendly cotton-blend boys'' athletic t-shirt with clean collegiate chest print.',
      v_bid, v_tid, 'kids', 'retailer_owned', v_tc_app, v_sc_app, '60% Cotton / 40% Breathable Poly Jersey', 'EXP-055',
      'kids', 'published', jsonb_build_object('demo_rating', 4.6, 'category_group', 'kids-tshirts'),
      'New Balance Boys Varsity Sports Printed T-Shirt | SNEAKIN', 'Moisture-friendly cotton-blend boys'' athletic t-shirt with clean collegiate chest print.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-055-V1', 'S|Navy|V1', 'S', 'APPAREL',
      'Navy', '#1E293B', 119900, 99900, 54945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('S', 'Navy') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 55, 0, 5, 54945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 55, 54945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-055-V2', 'M|Charcoal|V2', 'M', 'APPAREL',
      'Charcoal', '#374151', 119900, 99900, 54945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('M', 'Charcoal') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 55, 0, 5, 54945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 55, 54945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-055-V3', 'L|Navy|V3', 'L', 'APPAREL',
      'Navy', '#1E293B', 119900, 99900, 54945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('L', 'Navy') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 55, 0, 5, 54945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 55, 54945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for New Balance Boys Varsity Sports Printed T-Shirt.', FALSE, TRUE, 'approved');
  END IF;

  -- [56/72] HRX Kids Active Typography Sports Printed T-Shirt
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'kids-tee-hrx-active-sports-kids') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'hrx';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 't-shirts';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'kids-tshirts';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'kids-tee-hrx-active-sports-kids', 'HRX Kids Active Typography Sports Printed T-Shirt', 'Hrx · Kids', 'Lightweight athletic printed kids'' t-shirt crafted for outdoor sports, cycling and active play.',
      v_bid, v_tid, 'kids', 'retailer_owned', v_tc_app, v_sc_app, 'Quick-Dry Poly-Cotton Blend', 'EXP-056',
      'kids', 'published', jsonb_build_object('demo_rating', 4.4, 'category_group', 'kids-tshirts'),
      'HRX Kids Active Typography Sports Printed T-Shirt | SNEAKIN', 'Lightweight athletic printed kids'' t-shirt crafted for outdoor sports, cycling and active play.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-056-V1', 'S|Sky Pulse|V1', 'S', 'APPAREL',
      'Sky Pulse', '#1EB2F8', 69900, 49900, 27445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('S', 'Sky Pulse') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 95, 0, 5, 27445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 95, 27445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-056-V2', 'M|Obsidian|V2', 'M', 'APPAREL',
      'Obsidian', '#161616', 69900, 49900, 27445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('M', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 95, 0, 5, 27445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 95, 27445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-056-V3', 'L|Sky Pulse|V3', 'L', 'APPAREL',
      'Sky Pulse', '#1EB2F8', 69900, 49900, 27445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('L', 'Sky Pulse') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 95, 0, 5, 27445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 95, 27445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 4, 'Verified Category Addition Rating', 'Demo rating entry for HRX Kids Active Typography Sports Printed T-Shirt.', FALSE, TRUE, 'approved');
  END IF;

  -- [57/72] Red Tape Boys Playful Mascot Illustration T-Shirt
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'kids-tee-red-tape-cartoon-mascot') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'red-tape';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 't-shirts';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'kids-tshirts';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'kids-tee-red-tape-cartoon-mascot', 'Red Tape Boys Playful Mascot Illustration T-Shirt', 'Red Tape · Kids', 'Fun casual kids'' cartoon-mascot graphic t-shirt finished with soft water-based screen print and breathable knit.',
      v_bid, v_tid, 'kids', 'retailer_owned', v_tc_app, v_sc_app, '100% Pure Combed Cotton (180 GSM)', 'EXP-057',
      'kids', 'published', jsonb_build_object('demo_rating', 4.5, 'category_group', 'kids-tshirts'),
      'Red Tape Boys Playful Mascot Illustration T-Shirt | SNEAKIN', 'Fun casual kids'' cartoon-mascot graphic t-shirt finished with soft water-based screen print and breathable knit.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-057-V1', 'S|Solar Amber|V1', 'S', 'APPAREL',
      'Solar Amber', '#EFAA21', 79900, 59900, 32945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('S', 'Solar Amber') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 85, 0, 5, 32945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 85, 32945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-057-V2', 'M|White|V2', 'M', 'APPAREL',
      'White', '#F4F4F2', 79900, 59900, 32945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('M', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 85, 0, 5, 32945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 85, 32945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-057-V3', 'L|Solar Amber|V3', 'L', 'APPAREL',
      'Solar Amber', '#EFAA21', 79900, 59900, 32945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('L', 'Solar Amber') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 85, 0, 5, 32945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 85, 32945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 4, 'Verified Category Addition Rating', 'Demo rating entry for Red Tape Boys Playful Mascot Illustration T-Shirt.', FALSE, TRUE, 'approved');
  END IF;

  -- [58/72] SEEKIN Kids Kinetic Sneaker Illustration Oversized Tee
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'kids-tee-seekin-kinetic-oversized') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'seekin';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 't-shirts';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'kids-tshirts';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'kids-tee-seekin-kinetic-oversized', 'SEEKIN Kids Kinetic Sneaker Illustration Oversized Tee', 'Seekin · Kids', 'SEEKIN signature oversized kids'' street tee featuring bold back sneaker line-art graphic and soft crew neck.',
      v_bid, v_tid, 'kids', 'retailer_owned', v_tc_app, v_sc_app, '100% Bio-Washed Organic Cotton (210 GSM)', 'EXP-058',
      'kids', 'published', jsonb_build_object('demo_rating', 4.7, 'category_group', 'kids-tshirts'),
      'SEEKIN Kids Kinetic Sneaker Illustration Oversized Tee | SNEAKIN', 'SEEKIN signature oversized kids'' street tee featuring bold back sneaker line-art graphic and soft crew neck.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-058-V1', 'S|Ultraviolet|V1', 'S', 'APPAREL',
      'Ultraviolet', '#A18AF8', 89900, 69900, 38445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('S', 'Ultraviolet') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 80, 0, 5, 38445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 80, 38445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-058-V2', 'M|Obsidian|V2', 'M', 'APPAREL',
      'Obsidian', '#161616', 89900, 69900, 38445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('M', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 80, 0, 5, 38445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 80, 38445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-058-V3', 'L|Ultraviolet|V3', 'L', 'APPAREL',
      'Ultraviolet', '#A18AF8', 89900, 69900, 38445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('L', 'Ultraviolet') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 80, 0, 5, 38445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 80, 38445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for SEEKIN Kids Kinetic Sneaker Illustration Oversized Tee.', FALSE, TRUE, 'approved');
  END IF;

  -- [59/72] Campus Girls Bright Floral-Sport Casual Printed Tee
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'kids-tee-campus-girls-casual-print') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'campus';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 't-shirts';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'kids-tshirts';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'kids-tee-campus-girls-casual-print', 'Campus Girls Bright Floral-Sport Casual Printed Tee', 'Campus · Kids', 'Cheerful everyday girls'' printed cotton tee tailored with stretchable neck trim for easy dressing.',
      v_bid, v_tid, 'kids', 'retailer_owned', v_tc_app, v_sc_app, '100% Soft Cotton Single Jersey', 'EXP-059',
      'kids', 'published', jsonb_build_object('demo_rating', 4.4, 'category_group', 'kids-tshirts'),
      'Campus Girls Bright Floral-Sport Casual Printed Tee | SNEAKIN', 'Cheerful everyday girls'' printed cotton tee tailored with stretchable neck trim for easy dressing.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-059-V1', 'S|Energy Pink|V1', 'S', 'APPAREL',
      'Energy Pink', '#F04485', 59900, 44900, 24695, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('S', 'Energy Pink') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 90, 0, 5, 24695) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 90, 24695, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-059-V2', 'M|White|V2', 'M', 'APPAREL',
      'White', '#F4F4F2', 59900, 44900, 24695, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('M', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 90, 0, 5, 24695) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 90, 24695, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-059-V3', 'L|Energy Pink|V3', 'L', 'APPAREL',
      'Energy Pink', '#F04485', 59900, 44900, 24695, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('L', 'Energy Pink') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 90, 0, 5, 24695) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 90, 24695, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 4, 'Verified Category Addition Rating', 'Demo rating entry for Campus Girls Bright Floral-Sport Casual Printed Tee.', FALSE, TRUE, 'approved');
  END IF;

  -- [60/72] Asian Kids Cartoon Sport Runner Graphic T-Shirt
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'kids-tee-asian-cartoon-sport-tee') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'asian';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 't-shirts';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'kids-tshirts';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'kids-tee-asian-cartoon-sport-tee', 'Asian Kids Cartoon Sport Runner Graphic T-Shirt', 'Asian · Kids', 'Colourful casual graphic tee for boys and girls built for Indian summer comfort and machine wash durability.',
      v_bid, v_tid, 'kids', 'retailer_owned', v_tc_app, v_sc_app, '100% Breathable Cotton', 'EXP-060',
      'kids', 'published', jsonb_build_object('demo_rating', 4.3, 'category_group', 'kids-tshirts'),
      'Asian Kids Cartoon Sport Runner Graphic T-Shirt | SNEAKIN', 'Colourful casual graphic tee for boys and girls built for Indian summer comfort and machine wash durability.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-060-V1', 'S|Cobalt Blue|V1', 'S', 'APPAREL',
      'Cobalt Blue', '#2563EB', 54900, 39900, 21945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('S', 'Cobalt Blue') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 100, 0, 5, 21945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 100, 21945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-060-V2', 'M|Solar Amber|V2', 'M', 'APPAREL',
      'Solar Amber', '#EFAA21', 54900, 39900, 21945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('M', 'Solar Amber') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 100, 0, 5, 21945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 100, 21945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-060-V3', 'L|Cobalt Blue|V3', 'L', 'APPAREL',
      'Cobalt Blue', '#2563EB', 54900, 39900, 21945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('L', 'Cobalt Blue') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 100, 0, 5, 21945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 100, 21945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 4, 'Verified Category Addition Rating', 'Demo rating entry for Asian Kids Cartoon Sport Runner Graphic T-Shirt.', FALSE, TRUE, 'approved');
  END IF;

  -- [61/72] Nike Men's Dri-FIT Legend Training Performance T-Shirt
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'men-tee-nike-dri-fit-legend') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'nike';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 't-shirts';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'men-tshirts';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'men-tee-nike-dri-fit-legend', 'Nike Men''s Dri-FIT Legend Training Performance T-Shirt', 'Nike · Men', 'Sweat-wicking regular-fit gym & running t-shirt featuring smooth anti-odour fabric and chafe-free shoulder seams.',
      v_bid, v_tid, 'men', 'retailer_owned', v_tc_app, v_sc_app, '100% Recycled Dri-FIT Jersey Polyester', 'EXP-061',
      'men', 'published', jsonb_build_object('demo_rating', 4.8, 'category_group', 'men-tshirts'),
      'Nike Men''s Dri-FIT Legend Training Performance T-Shirt | SNEAKIN', 'Sweat-wicking regular-fit gym & running t-shirt featuring smooth anti-odour fabric and chafe-free shoulder seams.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-061-V1', 'S|Obsidian|V1', 'S', 'APPAREL',
      'Obsidian', '#161616', 179500, 149900, 82445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('S', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 75, 0, 5, 82445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 75, 82445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-061-V2', 'M|Cobalt Blue|V2', 'M', 'APPAREL',
      'Cobalt Blue', '#2563EB', 179500, 149900, 82445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('M', 'Cobalt Blue') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 75, 0, 5, 82445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 75, 82445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-061-V3', 'L|Obsidian|V3', 'L', 'APPAREL',
      'Obsidian', '#161616', 179500, 149900, 82445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('L', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 75, 0, 5, 82445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 75, 82445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-061-V4', 'XL|Cobalt Blue|V4', 'XL', 'APPAREL',
      'Cobalt Blue', '#2563EB', 179500, 149900, 82445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('XL', 'Cobalt Blue') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 75, 0, 5, 82445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 75, 82445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for Nike Men''s Dri-FIT Legend Training Performance T-Shirt.', FALSE, TRUE, 'approved');
  END IF;

  -- [62/72] Adidas Men's Aeroready Designed-to-Move Performance Tee
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'men-tee-adidas-aeroready-workout') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'adidas';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 't-shirts';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'men-tshirts';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'men-tee-adidas-aeroready-workout', 'Adidas Men''s Aeroready Designed-to-Move Performance Tee', 'Adidas · Men', 'Breathable regular-fit men''s training t-shirt cut with angled side vents and drop-tail hem for overhead lifts.',
      v_bid, v_tid, 'men', 'retailer_owned', v_tc_app, v_sc_app, '100% Recycled Moisture-Absorbing Polyester', 'EXP-062',
      'men', 'published', jsonb_build_object('demo_rating', 4.7, 'category_group', 'men-tshirts'),
      'Adidas Men''s Aeroready Designed-to-Move Performance Tee | SNEAKIN', 'Breathable regular-fit men''s training t-shirt cut with angled side vents and drop-tail hem for overhead lifts.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-062-V1', 'S|Navy|V1', 'S', 'APPAREL',
      'Navy', '#1E293B', 169900, 139900, 76945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('S', 'Navy') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 70, 0, 5, 76945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 70, 76945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-062-V2', 'M|Obsidian|V2', 'M', 'APPAREL',
      'Obsidian', '#161616', 169900, 139900, 76945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('M', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 70, 0, 5, 76945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 70, 76945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-062-V3', 'L|Navy|V3', 'L', 'APPAREL',
      'Navy', '#1E293B', 169900, 139900, 76945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('L', 'Navy') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 70, 0, 5, 76945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 70, 76945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-062-V4', 'XL|Obsidian|V4', 'XL', 'APPAREL',
      'Obsidian', '#161616', 169900, 139900, 76945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('XL', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 70, 0, 5, 76945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 70, 76945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for Adidas Men''s Aeroready Designed-to-Move Performance Tee.', FALSE, TRUE, 'approved');
  END IF;

  -- [63/72] Puma Men's DryCELL Active Sports Training T-Shirt
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'men-tee-puma-drycell-training') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'puma';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 't-shirts';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'men-tshirts';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'men-tee-puma-drycell-training', 'Puma Men''s DryCELL Active Sports Training T-Shirt', 'Puma · Men', 'Moisture-wicking workout t-shirt constructed with ergonomic raglan sleeves for unrestricted arm mobility.',
      v_bid, v_tid, 'men', 'retailer_owned', v_tc_app, v_sc_app, 'Micro-Mesh Recycled Polyester Blend', 'EXP-063',
      'men', 'published', jsonb_build_object('demo_rating', 4.6, 'category_group', 'men-tshirts'),
      'Puma Men''s DryCELL Active Sports Training T-Shirt | SNEAKIN', 'Moisture-wicking workout t-shirt constructed with ergonomic raglan sleeves for unrestricted arm mobility.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-063-V1', 'S|Charcoal|V1', 'S', 'APPAREL',
      'Charcoal', '#374151', 149900, 119900, 65945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('S', 'Charcoal') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 80, 0, 5, 65945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 80, 65945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-063-V2', 'M|Emerald|V2', 'M', 'APPAREL',
      'Emerald', '#10B981', 149900, 119900, 65945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('M', 'Emerald') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 80, 0, 5, 65945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 80, 65945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-063-V3', 'L|Charcoal|V3', 'L', 'APPAREL',
      'Charcoal', '#374151', 149900, 119900, 65945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('L', 'Charcoal') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 80, 0, 5, 65945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 80, 65945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-063-V4', 'XL|Emerald|V4', 'XL', 'APPAREL',
      'Emerald', '#10B981', 149900, 119900, 65945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('XL', 'Emerald') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 80, 0, 5, 65945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 80, 65945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for Puma Men''s DryCELL Active Sports Training T-Shirt.', FALSE, TRUE, 'approved');
  END IF;

  -- [64/72] Reebok Men's Speedwick Breathable Gym Workout Tee
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'men-tee-reebok-speedwick-gym') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'reebok';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 't-shirts';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'men-tshirts';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'men-tee-reebok-speedwick-gym', 'Reebok Men''s Speedwick Breathable Gym Workout Tee', 'Reebok · Men', 'Four-way stretch gym workout shirt designed to pull heat and sweat away during high-intensity circuit training.',
      v_bid, v_tid, 'men', 'retailer_owned', v_tc_app, v_sc_app, '88% Recycled Polyester / 12% Elastane Knit', 'EXP-064',
      'men', 'published', jsonb_build_object('demo_rating', 4.6, 'category_group', 'men-tshirts'),
      'Reebok Men''s Speedwick Breathable Gym Workout Tee | SNEAKIN', 'Four-way stretch gym workout shirt designed to pull heat and sweat away during high-intensity circuit training.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-064-V1', 'S|Obsidian|V1', 'S', 'APPAREL',
      'Obsidian', '#161616', 159900, 124900, 68695, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('S', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 65, 0, 5, 68695) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 65, 68695, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-064-V2', 'M|Sky Pulse|V2', 'M', 'APPAREL',
      'Sky Pulse', '#1EB2F8', 159900, 124900, 68695, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('M', 'Sky Pulse') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 65, 0, 5, 68695) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 65, 68695, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-064-V3', 'L|Obsidian|V3', 'L', 'APPAREL',
      'Obsidian', '#161616', 159900, 124900, 68695, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('L', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 65, 0, 5, 68695) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 65, 68695, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-064-V4', 'XL|Sky Pulse|V4', 'XL', 'APPAREL',
      'Sky Pulse', '#1EB2F8', 159900, 124900, 68695, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('XL', 'Sky Pulse') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 65, 0, 5, 68695) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 65, 68695, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for Reebok Men''s Speedwick Breathable Gym Workout Tee.', FALSE, TRUE, 'approved');
  END IF;

  -- [65/72] New Balance Men's NB Dry Lightweight Running T-Shirt
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'men-tee-nb-athletics-running') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'new-balance';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 't-shirts';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'men-tshirts';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'men-tee-nb-athletics-running', 'New Balance Men''s NB Dry Lightweight Running T-Shirt', 'New Balance · Men', 'Featherlight reflective running performance t-shirt offering pin-dot airflow texture and quick-dry comfort.',
      v_bid, v_tid, 'men', 'retailer_owned', v_tc_app, v_sc_app, '100% Recycled Pin-Dot Poly Mesh', 'EXP-065',
      'men', 'published', jsonb_build_object('demo_rating', 4.7, 'category_group', 'men-tshirts'),
      'New Balance Men''s NB Dry Lightweight Running T-Shirt | SNEAKIN', 'Featherlight reflective running performance t-shirt offering pin-dot airflow texture and quick-dry comfort.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-065-V1', 'S|Cobalt Blue|V1', 'S', 'APPAREL',
      'Cobalt Blue', '#2563EB', 189900, 154900, 85195, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('S', 'Cobalt Blue') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 55, 0, 5, 85195) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 55, 85195, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-065-V2', 'M|White|V2', 'M', 'APPAREL',
      'White', '#F4F4F2', 189900, 154900, 85195, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('M', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 55, 0, 5, 85195) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 55, 85195, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-065-V3', 'L|Cobalt Blue|V3', 'L', 'APPAREL',
      'Cobalt Blue', '#2563EB', 189900, 154900, 85195, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('L', 'Cobalt Blue') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 55, 0, 5, 85195) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 55, 85195, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-065-V4', 'XL|White|V4', 'XL', 'APPAREL',
      'White', '#F4F4F2', 189900, 154900, 85195, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('XL', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 55, 0, 5, 85195) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 55, 85195, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for New Balance Men''s NB Dry Lightweight Running T-Shirt.', FALSE, TRUE, 'approved');
  END IF;

  -- [66/72] Asics Men's Core Quick-Dry Marathon Running Tee
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'men-tee-asics-core-quick-dry-run') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'asics';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 't-shirts';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'men-tshirts';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'men-tee-asics-core-quick-dry-run', 'Asics Men''s Core Quick-Dry Marathon Running Tee', 'Asics · Men', 'Soft quick-dry men''s running tee with flatlock anti-chafe stitching and subtle reflective back detail.',
      v_bid, v_tid, 'men', 'retailer_owned', v_tc_app, v_sc_app, 'Quick-Dry Interlock Knit & Flatlock Seams', 'EXP-066',
      'men', 'published', jsonb_build_object('demo_rating', 4.8, 'category_group', 'men-tshirts'),
      'Asics Men''s Core Quick-Dry Marathon Running Tee | SNEAKIN', 'Soft quick-dry men''s running tee with flatlock anti-chafe stitching and subtle reflective back detail.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-066-V1', 'S|Navy|V1', 'S', 'APPAREL',
      'Navy', '#1E293B', 149900, 119900, 65945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('S', 'Navy') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 60, 0, 5, 65945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 60, 65945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-066-V2', 'M|Solar Amber|V2', 'M', 'APPAREL',
      'Solar Amber', '#EFAA21', 149900, 119900, 65945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('M', 'Solar Amber') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 60, 0, 5, 65945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 60, 65945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-066-V3', 'L|Navy|V3', 'L', 'APPAREL',
      'Navy', '#1E293B', 149900, 119900, 65945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('L', 'Navy') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 60, 0, 5, 65945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 60, 65945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-066-V4', 'XL|Solar Amber|V4', 'XL', 'APPAREL',
      'Solar Amber', '#EFAA21', 149900, 119900, 65945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('XL', 'Solar Amber') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 60, 0, 5, 65945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 60, 65945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for Asics Men''s Core Quick-Dry Marathon Running Tee.', FALSE, TRUE, 'approved');
  END IF;

  -- [67/72] HRX Men's Rapid-Dry Anti-Microbial Workout T-Shirt
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'men-tee-hrx-rapid-dry-workout') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'hrx';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 't-shirts';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'men-tshirts';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'men-tee-hrx-rapid-dry-workout', 'HRX Men''s Rapid-Dry Anti-Microbial Workout T-Shirt', 'Hrx · Men', 'Everyday Indian gym & running favourite featuring rapid evaporation knit and anti-microbial freshness.',
      v_bid, v_tid, 'men', 'retailer_owned', v_tc_app, v_sc_app, '100% Rapid-Dry Antimicrobial Polyester', 'EXP-067',
      'men', 'published', jsonb_build_object('demo_rating', 4.5, 'category_group', 'men-tshirts'),
      'HRX Men''s Rapid-Dry Anti-Microbial Workout T-Shirt | SNEAKIN', 'Everyday Indian gym & running favourite featuring rapid evaporation knit and anti-microbial freshness.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-067-V1', 'S|Obsidian|V1', 'S', 'APPAREL',
      'Obsidian', '#161616', 89900, 64900, 35695, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('S', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 120, 0, 5, 35695) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 120, 35695, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-067-V2', 'M|Charcoal|V2', 'M', 'APPAREL',
      'Charcoal', '#374151', 89900, 64900, 35695, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('M', 'Charcoal') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 120, 0, 5, 35695) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 120, 35695, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-067-V3', 'L|Obsidian|V3', 'L', 'APPAREL',
      'Obsidian', '#161616', 89900, 64900, 35695, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('L', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 120, 0, 5, 35695) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 120, 35695, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-067-V4', 'XL|Charcoal|V4', 'XL', 'APPAREL',
      'Charcoal', '#374151', 89900, 64900, 35695, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('XL', 'Charcoal') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 120, 0, 5, 35695) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 120, 35695, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 4, 'Verified Category Addition Rating', 'Demo rating entry for HRX Men''s Rapid-Dry Anti-Microbial Workout T-Shirt.', FALSE, TRUE, 'approved');
  END IF;

  -- [68/72] Campus Men's Aero-Mesh Regular-Fit Performance Tee
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'men-tee-campus-regular-fit-sports') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'campus';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 't-shirts';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'men-tshirts';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'men-tee-campus-regular-fit-sports', 'Campus Men''s Aero-Mesh Regular-Fit Performance Tee', 'Campus · Men', 'Ventilated honeycomb sports training tee tailored in a comfortable regular fit for running and gym drills.',
      v_bid, v_tid, 'men', 'retailer_owned', v_tc_app, v_sc_app, 'Breathable Honeycomb Poly-Elastane', 'EXP-068',
      'men', 'published', jsonb_build_object('demo_rating', 4.4, 'category_group', 'men-tshirts'),
      'Campus Men''s Aero-Mesh Regular-Fit Performance Tee | SNEAKIN', 'Ventilated honeycomb sports training tee tailored in a comfortable regular fit for running and gym drills.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-068-V1', 'S|Cobalt Blue|V1', 'S', 'APPAREL',
      'Cobalt Blue', '#2563EB', 79900, 59900, 32945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('S', 'Cobalt Blue') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 100, 0, 5, 32945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 100, 32945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-068-V2', 'M|Obsidian|V2', 'M', 'APPAREL',
      'Obsidian', '#161616', 79900, 59900, 32945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('M', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 100, 0, 5, 32945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 100, 32945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-068-V3', 'L|Cobalt Blue|V3', 'L', 'APPAREL',
      'Cobalt Blue', '#2563EB', 79900, 59900, 32945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('L', 'Cobalt Blue') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 100, 0, 5, 32945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 100, 32945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-068-V4', 'XL|Obsidian|V4', 'XL', 'APPAREL',
      'Obsidian', '#161616', 79900, 59900, 32945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('XL', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 100, 0, 5, 32945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 100, 32945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 4, 'Verified Category Addition Rating', 'Demo rating entry for Campus Men''s Aero-Mesh Regular-Fit Performance Tee.', FALSE, TRUE, 'approved');
  END IF;

  -- [69/72] Red Tape Men's Athleisure 4-Way Stretch Sports Tee
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'men-tee-red-tape-stretch-active') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'red-tape';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 't-shirts';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'men-tshirts';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'men-tee-red-tape-stretch-active', 'Red Tape Men''s Athleisure 4-Way Stretch Sports Tee', 'Red Tape · Men', 'Smooth stretch performance t-shirt bridging gym workouts and casual street athleisure styling.',
      v_bid, v_tid, 'men', 'retailer_owned', v_tc_app, v_sc_app, '92% Polyester / 8% Spandex Active Jersey', 'EXP-069',
      'men', 'published', jsonb_build_object('demo_rating', 4.5, 'category_group', 'men-tshirts'),
      'Red Tape Men''s Athleisure 4-Way Stretch Sports Tee | SNEAKIN', 'Smooth stretch performance t-shirt bridging gym workouts and casual street athleisure styling.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-069-V1', 'S|Navy|V1', 'S', 'APPAREL',
      'Navy', '#1E293B', 119900, 89900, 49445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('S', 'Navy') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 85, 0, 5, 49445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 85, 49445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-069-V2', 'M|White|V2', 'M', 'APPAREL',
      'White', '#F4F4F2', 119900, 89900, 49445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('M', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 85, 0, 5, 49445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 85, 49445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-069-V3', 'L|Navy|V3', 'L', 'APPAREL',
      'Navy', '#1E293B', 119900, 89900, 49445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('L', 'Navy') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 85, 0, 5, 49445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 85, 49445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-069-V4', 'XL|White|V4', 'XL', 'APPAREL',
      'White', '#F4F4F2', 119900, 89900, 49445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('XL', 'White') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 85, 0, 5, 49445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 85, 49445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 4, 'Verified Category Addition Rating', 'Demo rating entry for Red Tape Men''s Athleisure 4-Way Stretch Sports Tee.', FALSE, TRUE, 'approved');
  END IF;

  -- [70/72] Asian Men's Quick-Dry Honeycomb Gym T-Shirt
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'men-tee-asian-quick-dry-training') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'asian';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 't-shirts';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'men-tshirts';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'men-tee-asian-quick-dry-training', 'Asian Men''s Quick-Dry Honeycomb Gym T-Shirt', 'Asian · Men', 'Lightweight quick-dry men''s training shirt built for humid Indian workouts and daily morning jogs.',
      v_bid, v_tid, 'men', 'retailer_owned', v_tc_app, v_sc_app, '150 GSM Quick-Dry Micro-Polyester', 'EXP-070',
      'men', 'published', jsonb_build_object('demo_rating', 4.3, 'category_group', 'men-tshirts'),
      'Asian Men''s Quick-Dry Honeycomb Gym T-Shirt | SNEAKIN', 'Lightweight quick-dry men''s training shirt built for humid Indian workouts and daily morning jogs.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-070-V1', 'S|Obsidian|V1', 'S', 'APPAREL',
      'Obsidian', '#161616', 69900, 49900, 27445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('S', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 110, 0, 5, 27445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 110, 27445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-070-V2', 'M|Emerald|V2', 'M', 'APPAREL',
      'Emerald', '#10B981', 69900, 49900, 27445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('M', 'Emerald') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 110, 0, 5, 27445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 110, 27445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-070-V3', 'L|Obsidian|V3', 'L', 'APPAREL',
      'Obsidian', '#161616', 69900, 49900, 27445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('L', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 110, 0, 5, 27445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 110, 27445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-070-V4', 'XL|Emerald|V4', 'XL', 'APPAREL',
      'Emerald', '#10B981', 69900, 49900, 27445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('XL', 'Emerald') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 110, 0, 5, 27445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 110, 27445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 4, 'Verified Category Addition Rating', 'Demo rating entry for Asian Men''s Quick-Dry Honeycomb Gym T-Shirt.', FALSE, TRUE, 'approved');
  END IF;

  -- [71/72] Skechers Men's GoDri Breathable Everyday Running Tee
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'men-tee-skechers-godri-regular-tee') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'skechers';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 't-shirts';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'men-tshirts';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'men-tee-skechers-godri-regular-tee', 'Skechers Men''s GoDri Breathable Everyday Running Tee', 'Skechers · Men', 'Ultra-soft brushed performance fabric that feels like cotton while drying three times faster on long runs.',
      v_bid, v_tid, 'men', 'retailer_owned', v_tc_app, v_sc_app, 'GoDri Moisture-Wicking Knit Blend', 'EXP-071',
      'men', 'published', jsonb_build_object('demo_rating', 4.6, 'category_group', 'men-tshirts'),
      'Skechers Men''s GoDri Breathable Everyday Running Tee | SNEAKIN', 'Ultra-soft brushed performance fabric that feels like cotton while drying three times faster on long runs.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-071-V1', 'S|Charcoal|V1', 'S', 'APPAREL',
      'Charcoal', '#374151', 159900, 129900, 71445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('S', 'Charcoal') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 60, 0, 5, 71445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 60, 71445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-071-V2', 'M|Cobalt Blue|V2', 'M', 'APPAREL',
      'Cobalt Blue', '#2563EB', 159900, 129900, 71445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('M', 'Cobalt Blue') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 60, 0, 5, 71445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 60, 71445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-071-V3', 'L|Charcoal|V3', 'L', 'APPAREL',
      'Charcoal', '#374151', 159900, 129900, 71445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('L', 'Charcoal') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 60, 0, 5, 71445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 60, 71445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-071-V4', 'XL|Cobalt Blue|V4', 'XL', 'APPAREL',
      'Cobalt Blue', '#2563EB', 159900, 129900, 71445, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('XL', 'Cobalt Blue') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 60, 0, 5, 71445) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 60, 71445, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for Skechers Men''s GoDri Breathable Everyday Running Tee.', FALSE, TRUE, 'approved');
  END IF;

  -- [72/72] SEEKIN Men's Oversized Tech-Mesh Training T-Shirt
  IF NOT EXISTS (SELECT 1 FROM public.products WHERE slug = 'men-tee-seekin-oversized-tech-mesh') THEN
    SELECT id INTO v_bid FROM public.brands WHERE slug = 'seekin';
    SELECT id INTO v_tid FROM public.product_types WHERE slug = 't-shirts';
    SELECT id INTO v_cid FROM public.categories WHERE slug = 'men-tshirts';
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, specifications_json, seo_title, seo_description, is_demo_data
    ) VALUES (
      'men-tee-seekin-oversized-tech-mesh', 'SEEKIN Men''s Oversized Tech-Mesh Training T-Shirt', 'Seekin · Men', 'Modern oversized drop-shoulder training t-shirt blending ventilated mesh back panelling with structured heavy drape.',
      v_bid, v_tid, 'men', 'retailer_owned', v_tc_app, v_sc_app, '210 GSM Breathable Tech-Mesh Cotton-Poly', 'EXP-072',
      'men', 'published', jsonb_build_object('demo_rating', 4.7, 'category_group', 'men-tshirts'),
      'SEEKIN Men''s Oversized Tech-Mesh Training T-Shirt | SNEAKIN', 'Modern oversized drop-shoulder training t-shirt blending ventilated mesh back panelling with structured heavy drape.', TRUE
    ) RETURNING id INTO v_pid;
    INSERT INTO public.product_categories (product_id, category_id) VALUES (v_pid, v_cid) ON CONFLICT DO NOTHING;
    IF v_act_run IS NOT NULL THEN INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_pid, v_act_run) ON CONFLICT DO NOTHING; END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-072-V1', 'S|Obsidian|V1', 'S', 'APPAREL',
      'Obsidian', '#161616', 129900, 99900, 54945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('S', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 85, 0, 5, 54945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 85, 54945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-072-V2', 'M|Ultraviolet|V2', 'M', 'APPAREL',
      'Ultraviolet', '#A18AF8', 129900, 99900, 54945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('M', 'Ultraviolet') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 85, 0, 5, 54945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 85, 54945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-072-V3', 'L|Obsidian|V3', 'L', 'APPAREL',
      'Obsidian', '#161616', 129900, 99900, 54945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('L', 'Obsidian') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 85, 0, 5, 54945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 85, 54945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.variants (
      product_id, sku, canonical_option_key, size_label, size_system,
      color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
    ) VALUES (
      v_pid, 'SNK-EXP-072-V4', 'XL|Ultraviolet|V4', 'XL', 'APPAREL',
      'Ultraviolet', '#A18AF8', 129900, 99900, 54945, TRUE
    ) RETURNING id INTO v_vid;
    INSERT INTO public.variant_options (variant_id, option_value_id) SELECT v_vid, id FROM public.option_values WHERE value IN ('XL', 'Ultraviolet') ON CONFLICT DO NOTHING;
    IF v_loc IS NOT NULL THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES (v_vid, v_loc, 'retailer_owned', 85, 0, 5, 54945) ON CONFLICT (variant_id, location_id) DO NOTHING;
      INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, idempotency_key, reason) VALUES (v_vid, v_loc, 'opening', 85, 54945, 'catalog_expansion', 'exp-open-' || v_vid::text, 'Initial category expansion stock') ON CONFLICT DO NOTHING;
    END IF;
    INSERT INTO public.reviews (product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status) VALUES (v_pid, NULL, 5, 'Verified Category Addition Rating', 'Demo rating entry for SEEKIN Men''s Oversized Tech-Mesh Training T-Shirt.', FALSE, TRUE, 'approved');
  END IF;

END $$;

INSERT INTO public.schema_versions (version, description)
VALUES ('4.2.0-category-products-expansion', 'Added 72 products across 6 requested categories and 14 International/Indian brands (idempotent)')
ON CONFLICT (version) DO NOTHING;

COMMIT;
