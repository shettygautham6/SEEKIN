-- ============================================================================
-- SNEAKIN — Demo Category Link & Mismatch Cleanup Migration (Non-Destructive)
-- File: category_mismatch_cleanup.sql
-- Version: 4.3.1-category-mismatch-cleanup
-- Target: Existing Supabase database (Idempotent, preserves orders & variants)
-- ============================================================================

BEGIN;

-- 1. Realign demo-seed-p-% product_categories links so sneakers/shoes/sandals/t-shirts/accessories
--    only belong to categories matching their actual product_type and department.
DO $$
DECLARE
  v_rec RECORD;
  v_target_cat_slug TEXT;
  v_target_cat_id UUID;
BEGIN
  FOR v_rec IN
    SELECT p.id, p.slug, p.department, pt.slug AS pt_slug
    FROM public.products p
    JOIN public.product_types pt ON pt.id = p.product_type_id
    WHERE p.slug LIKE 'demo-seed-p-%'
  LOOP
    v_target_cat_slug := CASE
      WHEN v_rec.pt_slug = 'sneakers' THEN
        CASE v_rec.department
          WHEN 'men' THEN 'men-sneakers'
          WHEN 'women' THEN 'women-sneakers'
          WHEN 'kids' THEN 'kids-sneakers'
          ELSE 'unisex-lifestyle'
        END
      WHEN v_rec.pt_slug = 'shoes' THEN
        CASE v_rec.department
          WHEN 'men' THEN 'men-training-shoes'
          WHEN 'women' THEN 'women-walking-shoes'
          WHEN 'kids' THEN 'kids-school-shoes'
          ELSE 'unisex-dailywear'
        END
      WHEN v_rec.pt_slug = 'sandals' THEN
        CASE v_rec.department
          WHEN 'men' THEN 'men-sandals'
          WHEN 'women' THEN 'women-sandals'
          WHEN 'kids' THEN 'kids-sandals'
          ELSE 'unisex-dailywear'
        END
      WHEN v_rec.pt_slug = 't-shirts' THEN
        CASE v_rec.department
          WHEN 'men' THEN 'men-tshirts'
          WHEN 'women' THEN 'women-tshirts'
          WHEN 'kids' THEN 'kids-tshirts'
          ELSE 'unisex-dailywear'
        END
      WHEN v_rec.pt_slug = 'accessories' THEN 'accessories-gear'
      ELSE NULL
    END;

    -- Remove contradictory category links on demo_seed records (keep valid ones)
    DELETE FROM public.product_categories pc
    USING public.categories c
    WHERE pc.category_id = c.id
      AND pc.product_id = v_rec.id
      AND (
        (v_rec.pt_slug IN ('sneakers', 'shoes', 'sandals') AND (c.slug LIKE '%tshirts%' OR c.slug LIKE 'acc-%' OR c.slug = 'accessories-gear'))
        OR (v_rec.pt_slug = 't-shirts' AND (c.slug LIKE '%sneakers%' OR c.slug LIKE '%shoes%' OR c.slug LIKE '%sandals%' OR c.slug LIKE 'acc-%' OR c.slug = 'accessories-gear'))
        OR (v_rec.pt_slug = 'accessories' AND (c.slug LIKE '%sneakers%' OR c.slug LIKE '%shoes%' OR c.slug LIKE '%sandals%' OR c.slug LIKE '%tshirts%'))
      );

    -- Ensure the matching canonical category is attached if product now has no category
    IF v_target_cat_slug IS NOT NULL AND NOT EXISTS (
      SELECT 1 FROM public.product_categories pc WHERE pc.product_id = v_rec.id
    ) THEN
      SELECT id INTO v_target_cat_id FROM public.categories WHERE slug = v_target_cat_slug LIMIT 1;
      IF v_target_cat_id IS NOT NULL THEN
        INSERT INTO public.product_categories (product_id, category_id)
        VALUES (v_rec.id, v_target_cat_id)
        ON CONFLICT DO NOTHING;
      END IF;
    END IF;
  END LOOP;
END $$;

-- 2. Archive the 4 flagged demo brand-category mismatches (Comet & Gully Labs footwear brands
--    paired with synthetic T-Shirt demo rows in demo_seed.sql), preserving order history & FK integrity.
UPDATE public.products p
SET listing_status = 'archived',
    updated_at = NOW()
FROM public.brands b, public.product_types pt
WHERE p.brand_id = b.id
  AND p.product_type_id = pt.id
  AND p.slug IN ('demo-seed-p-073', 'demo-seed-p-074', 'demo-seed-p-082', 'demo-seed-p-083')
  AND b.slug IN ('comet', 'gully-labs')
  AND pt.slug = 't-shirts'
  AND p.listing_status <> 'archived';

INSERT INTO public.schema_versions (version, description)
VALUES ('4.3.1-category-mismatch-cleanup', 'Realign demo_seed product_categories by product_type/department and archive 4 flagged brand/t-shirt demo mismatches')
ON CONFLICT (version) DO NOTHING;

COMMIT;
