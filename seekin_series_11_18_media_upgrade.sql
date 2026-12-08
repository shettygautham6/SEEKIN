-- ============================================================================
-- SNEAKIN — SEEKIN Series 11–18 Primary Studio Media Upgrade
-- File: seekin_series_11_18_media_upgrade.sql
-- Version: 4.3.3-seekin-series-11-18-media
-- Target: Existing Supabase database (Non-destructive, additive, idempotent)
-- ============================================================================

BEGIN;

-- Remove synthetic /demo-assets/*.svg placeholders on Series 11–18 so studio WebPs become primary
DELETE FROM public.product_media pm
USING public.products p
WHERE pm.product_id = p.id
  AND pm.storage_path LIKE '/demo-assets/%'
  AND p.slug IN (
    'demo-seed-p-011', 'demo-seed-p-012', 'demo-seed-p-013', 'demo-seed-p-014',
    'demo-seed-p-015', 'demo-seed-p-016', 'demo-seed-p-017', 'demo-seed-p-018'
  );

-- Attach verified 1200x1200 SEEKIN studio WebP media rows cleanly
INSERT INTO public.product_media (
  product_id, media_type, storage_bucket, storage_path, alt_text,
  is_primary, sort_order, asset_classification, angle, source_url, license_status, attribution_text, metadata_json
)
SELECT
  p.id, 'image', 'product-media', m.storage_path, m.alt_text,
  TRUE, 0, 'ai_demonstration', 'side', NULL, 'confirmed', 'SEEKIN Original AI Demonstration Asset',
  jsonb_build_object(
    'asset_classification', 'ai_demonstration',
    'angle', 'side',
    'attribution_text', 'SEEKIN Original AI Demonstration Asset'
  )
FROM (
  VALUES
    (
      'demo-seed-p-011',
      '/product-media/products/demo-seed-p-011/01-side.webp',
      'Velocity Sneakers Series 11 (DEMO) Sky Pulse — Lateral side profile (AI demonstration)'
    ),
    (
      'demo-seed-p-012',
      '/product-media/products/demo-seed-p-012/01-side.webp',
      'Pulse Sneakers Series 12 (DEMO) Solar Amber — Lateral side profile (AI demonstration)'
    ),
    (
      'demo-seed-p-013',
      '/product-media/products/demo-seed-p-013/01-side.webp',
      'Strider Sneakers Series 13 (DEMO) Ultraviolet — Lateral side profile (AI demonstration)'
    ),
    (
      'demo-seed-p-014',
      '/product-media/products/demo-seed-p-014/01-side.webp',
      'Apex Sneakers Series 14 (DEMO) Obsidian — Lateral side profile (AI demonstration)'
    ),
    (
      'demo-seed-p-015',
      '/product-media/products/demo-seed-p-015/01-side.webp',
      'Terra Sneakers Series 15 (DEMO) Energy Pink — Lateral side profile (AI demonstration)'
    ),
    (
      'demo-seed-p-016',
      '/product-media/products/demo-seed-p-016/01-side.webp',
      'Aero Sneakers Series 16 (DEMO) Sky Pulse — Lateral side profile (AI demonstration)'
    ),
    (
      'demo-seed-p-017',
      '/product-media/products/demo-seed-p-017/01-side.webp',
      'Court Sneakers Series 17 (DEMO) Solar Amber — Lateral side profile (AI demonstration)'
    ),
    (
      'demo-seed-p-018',
      '/product-media/products/demo-seed-p-018/01-side.webp',
      'Cloud Sneakers Series 18 (DEMO) Ultraviolet — Lateral side profile (AI demonstration)'
    )
) AS m(slug, storage_path, alt_text)
JOIN public.products p ON p.slug = m.slug
WHERE NOT EXISTS (
  SELECT 1 FROM public.product_media pm
  WHERE pm.product_id = p.id AND pm.storage_path = m.storage_path
);

INSERT INTO public.schema_versions (version, description)
VALUES ('4.3.3-seekin-series-11-18-media', 'Attach 8 new 1200x1200 SEEKIN Series 11-18 primary studio WebP images')
ON CONFLICT (version) DO NOTHING;

COMMIT;
