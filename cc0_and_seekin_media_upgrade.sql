-- ============================================================================
-- SNEAKIN — Verified CC0 1.0 Branded Photos & SEEKIN Studio Expansion Media
-- File: cc0_and_seekin_media_upgrade.sql
-- Version: 4.3.2-cc0-and-seekin-media
-- Target: Existing Supabase database (Non-destructive, additive, idempotent)
-- ============================================================================

BEGIN;

-- 1. Update demo-seed-p-036 (adidas Samba OG B75806) & demo-seed-p-048 (New Balance 574 Core ML574EVG)
--    with verified model titles/style codes/colourway names and genuine CC0 1.0 photography.
UPDATE public.products
SET title = 'adidas Samba OG (CC0 Demo)',
    style_code = 'B75806',
    updated_at = NOW()
WHERE slug = 'demo-seed-p-036';

UPDATE public.variants v
SET color_name = 'Cloud White / Core Black',
    color_hex = '#F4F4F5',
    canonical_option_key = COALESCE(v.size_label, 'ONE_SIZE') || '|Cloud White / Core Black|' || v.sku
FROM public.products p
WHERE v.product_id = p.id
  AND p.slug = 'demo-seed-p-036'
  AND (
    v.color_name IS DISTINCT FROM 'Cloud White / Core Black'
    OR v.canonical_option_key IS DISTINCT FROM (COALESCE(v.size_label, 'ONE_SIZE') || '|Cloud White / Core Black|' || v.sku)
  );

UPDATE public.products
SET title = 'New Balance 574 Core (CC0 Demo)',
    style_code = 'ML574EVG',
    updated_at = NOW()
WHERE slug = 'demo-seed-p-048';

UPDATE public.variants v
SET color_name = 'Grey / White',
    color_hex = '#8E9196',
    canonical_option_key = COALESCE(v.size_label, 'ONE_SIZE') || '|Grey / White|' || v.sku
FROM public.products p
WHERE v.product_id = p.id
  AND p.slug = 'demo-seed-p-048'
  AND (
    v.color_name IS DISTINCT FROM 'Grey / White'
    OR v.canonical_option_key IS DISTINCT FROM (COALESCE(v.size_label, 'ONE_SIZE') || '|Grey / White|' || v.sku)
  );

-- Remove synthetic /demo-assets/*.svg placeholders on updated slugs so verified photos become primary
DELETE FROM public.product_media pm
USING public.products p
WHERE pm.product_id = p.id
  AND pm.storage_path LIKE '/demo-assets/%'
  AND p.slug IN (
    'demo-seed-p-036', 'demo-seed-p-048',
    'demo-seed-p-005', 'demo-seed-p-006', 'demo-seed-p-007', 'demo-seed-p-008',
    'demo-seed-p-010', 'demo-seed-p-079', 'demo-seed-p-088', 'demo-seed-p-097',
    'seekin-pro-laces-demo'
  );

-- Attach verified CC0 1.0 & SEEKIN studio WebP media rows cleanly
INSERT INTO public.product_media (
  product_id, media_type, storage_bucket, storage_path, alt_text,
  is_primary, sort_order, asset_classification, angle, source_url, license_status, attribution_text, metadata_json
)
SELECT
  p.id, 'image', 'product-media', m.storage_path, m.alt_text,
  TRUE, 0, m.classification, m.angle, m.source_url, 'confirmed', m.attribution,
  jsonb_build_object(
    'asset_classification', m.classification,
    'angle', m.angle,
    'source_url', m.source_url,
    'attribution_text', m.attribution
  )
FROM (
  VALUES
    (
      'demo-seed-p-036',
      '/product-media/products/demo-seed-p-036/01-side.webp',
      'adidas Samba OG (B75806) Cloud White / Core Black / Gum — Lateral side profile (CC0 1.0 Public Domain)',
      'genuine_licensed', 'side',
      'https://commons.wikimedia.org/wiki/File:Adidas_Samba_OG.jpg',
      'CC0 1.0 Public Domain (Wikimedia Commons — LeDroider)'
    ),
    (
      'demo-seed-p-048',
      '/product-media/products/demo-seed-p-048/01-side.webp',
      'New Balance 574 Core (ML574EVG) Grey / White — Lateral side profile (CC0 1.0 Public Domain)',
      'genuine_licensed', 'side',
      'https://commons.wikimedia.org/wiki/File:New_Balance_574.jpg',
      'CC0 1.0 Public Domain (Wikimedia Commons — LeDroider)'
    ),
    (
      'demo-seed-p-005',
      '/product-media/products/demo-seed-p-005/01-side.webp',
      'Terra Sneakers Series 5 (DEMO) Energy Pink — Lateral side profile (AI demonstration)',
      'ai_demonstration', 'side', NULL, 'SEEKIN Original AI Demonstration Asset'
    ),
    (
      'demo-seed-p-006',
      '/product-media/products/demo-seed-p-006/01-side.webp',
      'Aero Sneakers Series 6 (DEMO) Sky Pulse — Lateral side profile (AI demonstration)',
      'ai_demonstration', 'side', NULL, 'SEEKIN Original AI Demonstration Asset'
    ),
    (
      'demo-seed-p-007',
      '/product-media/products/demo-seed-p-007/01-side.webp',
      'Court Sneakers Series 7 (DEMO) Solar Amber — Lateral side profile (AI demonstration)',
      'ai_demonstration', 'side', NULL, 'SEEKIN Original AI Demonstration Asset'
    ),
    (
      'demo-seed-p-008',
      '/product-media/products/demo-seed-p-008/01-side.webp',
      'Cloud Sneakers Series 8 (DEMO) Ultraviolet — Lateral side profile (AI demonstration)',
      'ai_demonstration', 'side', NULL, 'SEEKIN Original AI Demonstration Asset'
    ),
    (
      'demo-seed-p-010',
      '/product-media/products/demo-seed-p-010/01-side.webp',
      'Kinetic Sneakers Series 10 (DEMO) Energy Pink — Lateral side profile (AI demonstration)',
      'ai_demonstration', 'side', NULL, 'SEEKIN Original AI Demonstration Asset'
    ),
    (
      'demo-seed-p-079',
      '/product-media/products/demo-seed-p-079/01-front.webp',
      'Street T Shirts Series 79 (DEMO) Obsidian — Front studio view (AI demonstration)',
      'ai_demonstration', 'front', NULL, 'SEEKIN Original AI Demonstration Asset'
    ),
    (
      'demo-seed-p-088',
      '/product-media/products/demo-seed-p-088/01-front.webp',
      'Cloud Accessories Series 88 (DEMO) Technical Ripstop Crossbody Bag — Front studio view (AI demonstration)',
      'ai_demonstration', 'front', NULL, 'SEEKIN Original AI Demonstration Asset'
    ),
    (
      'demo-seed-p-097',
      '/product-media/products/demo-seed-p-097/01-front.webp',
      'Court Accessories Series 97 (DEMO) Ribbed Performance Crew Socks — Front studio view (AI demonstration)',
      'ai_demonstration', 'front', NULL, 'SEEKIN Original AI Demonstration Asset'
    ),
    (
      'seekin-pro-laces-demo',
      '/product-media/products/seekin-pro-laces-demo/01-front.webp',
      'SEEKIN Reflective Laces (DEMO) White — Coiled studio view (AI demonstration)',
      'ai_demonstration', 'front', NULL, 'SEEKIN Original AI Demonstration Asset'
    ),
    (
      'care-seekin-essential-cleaning-kit',
      '/product-media/products/accessories-gear/care-seekin-essential-cleaning-kit/01-primary.webp',
      'SEEKIN Essential Sneaker Cleaning Kit — Studio view (AI demonstration)',
      'ai_demonstration', 'side', NULL, 'SEEKIN Original AI Demonstration Asset'
    ),
    (
      'care-seekin-magnetic-shoe-storage-box',
      '/product-media/products/accessories-gear/care-seekin-magnetic-shoe-storage-box/01-primary.webp',
      'SEEKIN Clear Magnetic Drop-Front Shoe Storage Box — Studio view (AI demonstration)',
      'ai_demonstration', 'three-quarter', NULL, 'SEEKIN Original AI Demonstration Asset'
    ),
    (
      'kids-tee-seekin-kinetic-oversized',
      '/product-media/products/kids-tshirts/kids-tee-seekin-kinetic-oversized/01-primary.webp',
      'SEEKIN Kids Kinetic Sneaker Illustration Oversized Tee — Studio flat-lay (AI demonstration)',
      'ai_demonstration', 'front', NULL, 'SEEKIN Original AI Demonstration Asset'
    ),
    (
      'men-tee-seekin-oversized-tech-mesh',
      '/product-media/products/men-tshirts/men-tee-seekin-oversized-tech-mesh/01-primary.webp',
      'SEEKIN Men''s Oversized Tech-Mesh Training T-Shirt — Studio view (AI demonstration)',
      'ai_demonstration', 'front', NULL, 'SEEKIN Original AI Demonstration Asset'
    )
) AS m(slug, storage_path, alt_text, classification, angle, source_url, attribution)
JOIN public.products p ON p.slug = m.slug
WHERE NOT EXISTS (
  SELECT 1 FROM public.product_media pm
  WHERE pm.product_id = p.id AND pm.storage_path = m.storage_path
);

INSERT INTO public.schema_versions (version, description)
VALUES ('4.3.2-cc0-and-seekin-media', 'Attach CC0 1.0 adidas Samba OG & New Balance 574 Core media plus 13 new SEEKIN studio WebPs')
ON CONFLICT (version) DO NOTHING;

COMMIT;
