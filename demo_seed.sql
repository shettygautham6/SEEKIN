-- ============================================================================
-- SEEKIN — Academic Demonstration Data Seed (demo_seed.sql)
-- Target Schema: database_setup.sql v1.0.0-phase1 (PostgreSQL / Supabase)
--
-- SAFETY & IDEMPOTENCY GUARANTEES:
-- 1. Does NOT recreate tables, drop objects, disable RLS, or touch auth.users/profiles.
-- 2. Does NOT overwrite existing legitimate store settings or owner credentials.
-- 3. Safe for repeated execution (uses ON CONFLICT DO NOTHING + natural-key guards).
-- 4. Clearly marks all generated products, orders, invoices, reviews, and ledger
--    entries as demonstration records (is_demo_* = TRUE).
-- 5. Zero live payments, shipments, emails, SMS, or WhatsApp messages are triggered.
-- ============================================================================

-- ============================================================================
-- SECTION 1: PREFLIGHT SCHEMA CHECK
-- ============================================================================
DO $$
BEGIN
  IF to_regclass('public.schema_versions') IS NULL
     OR to_regclass('public.products') IS NULL
     OR to_regclass('public.orders') IS NULL THEN
    RAISE EXCEPTION 'SEEKIN demo_seed preflight failed: Run database_setup.sql before executing demo_seed.sql.';
  END IF;
END
$$;

BEGIN;

-- ============================================================================
-- SECTION 2: BRANDS, TAXONOMY, OPTION VALUES & 25 CATEGORIES
-- ============================================================================
INSERT INTO public.brands (slug, name, is_own_brand, description) VALUES
  ('seekin', 'SEEKIN', TRUE, 'SEEKIN own-brand footwear and apparel (Best or Nothing)'),
  ('nike', 'Nike', FALSE, 'Multi-brand catalogue label (synthetic academic demo only)'),
  ('adidas', 'Adidas', FALSE, 'Multi-brand catalogue label (synthetic academic demo only)'),
  ('puma', 'Puma', FALSE, 'Multi-brand catalogue label (synthetic academic demo only)'),
  ('comet', 'Comet', FALSE, 'Multi-brand catalogue label (synthetic academic demo only)'),
  ('gully-labs', 'Gully Labs', FALSE, 'Multi-brand catalogue label (synthetic academic demo only)'),
  ('new-balance', 'New Balance', FALSE, 'Multi-brand catalogue label (synthetic academic demo only)'),
  ('vans', 'Vans', FALSE, 'Multi-brand catalogue label (synthetic academic demo only)'),
  ('reebok', 'Reebok', FALSE, 'Multi-brand catalogue label (synthetic academic demo only)')
ON CONFLICT (slug) DO NOTHING;

-- Ensure 4 root categories exist, then add 21 subcategories (25 total categories)
INSERT INTO public.categories (slug, name, department, sort_order) VALUES
  ('men-footwear', 'Men Footwear', 'men', 1),
  ('women-footwear', 'Women Footwear', 'women', 2),
  ('kids-footwear', 'Kids Footwear', 'kids', 3),
  ('accessories-gear', 'Accessories & Care', 'accessories', 4)
ON CONFLICT (slug) DO NOTHING;

DO $$
DECLARE
  v_men UUID;
  v_women UUID;
  v_kids UUID;
  v_acc UUID;
  v_ot_size UUID;
  v_ot_color UUID;
  v_tc_foot UUID;
  v_tc_app UUID;
  v_tc_acc UUID;
BEGIN
  SELECT id INTO v_men FROM public.categories WHERE slug = 'men-footwear';
  SELECT id INTO v_women FROM public.categories WHERE slug = 'women-footwear';
  SELECT id INTO v_kids FROM public.categories WHERE slug = 'kids-footwear';
  SELECT id INTO v_acc FROM public.categories WHERE slug = 'accessories-gear';

  INSERT INTO public.categories (slug, name, department, parent_id, sort_order) VALUES
    ('men-sneakers', 'Men Sneakers', 'men', v_men, 11),
    ('men-running-shoes', 'Men Running Shoes', 'men', v_men, 12),
    ('men-training-shoes', 'Men Training Shoes', 'men', v_men, 13),
    ('men-sandals', 'Men Sandals & Slides', 'men', v_men, 14),
    ('men-tshirts', 'Men Performance T-Shirts', 'men', NULL, 15),
    ('women-sneakers', 'Women Sneakers', 'women', v_women, 21),
    ('women-running-shoes', 'Women Running Shoes', 'women', v_women, 22),
    ('women-walking-shoes', 'Women Walking Shoes', 'women', v_women, 23),
    ('women-sandals', 'Women Sandals & Slides', 'women', v_women, 24),
    ('women-tshirts', 'Women Active T-Shirts', 'women', NULL, 25),
    ('kids-sneakers', 'Kids Sneakers', 'kids', v_kids, 31),
    ('kids-school-shoes', 'Kids Everyday Shoes', 'kids', v_kids, 32),
    ('kids-sandals', 'Kids Sandals', 'kids', v_kids, 33),
    ('kids-tshirts', 'Kids Graphic T-Shirts', 'kids', NULL, 34),
    ('acc-laces', 'Performance Laces', 'accessories', v_acc, 41),
    ('acc-socks', 'Cushioned Crew Socks', 'accessories', v_acc, 42),
    ('acc-shoe-care', 'Shoe Care & Cleaners', 'accessories', v_acc, 43),
    ('acc-bags', 'Gym & Sneaker Bags', 'accessories', v_acc, 44),
    ('unisex-basketball', 'Unisex Basketball Court', 'unisex', NULL, 51),
    ('unisex-lifestyle', 'Unisex Street Lifestyle', 'unisex', NULL, 52),
    ('unisex-dailywear', 'Unisex Dailywear Essentials', 'unisex', NULL, 53)
  ON CONFLICT (slug) DO NOTHING;

  SELECT id INTO v_ot_size FROM public.option_types WHERE code = 'size';
  SELECT id INTO v_ot_color FROM public.option_types WHERE code = 'color';

  INSERT INTO public.option_values (option_type_id, value, sort_order) VALUES
    (v_ot_size, 'UK 2', 1), (v_ot_size, 'UK 3', 2), (v_ot_size, 'UK 4', 3), (v_ot_size, 'UK 5', 4),
    (v_ot_size, 'UK 6', 5), (v_ot_size, 'UK 7', 6), (v_ot_size, 'UK 8', 7), (v_ot_size, 'UK 9', 8),
    (v_ot_size, 'UK 10', 9), (v_ot_size, 'UK 11', 10),
    (v_ot_size, 'S', 11), (v_ot_size, 'M', 12), (v_ot_size, 'L', 13), (v_ot_size, 'XL', 14),
    (v_ot_size, 'One Size', 15), (v_ot_size, 'Pack of 2', 16),
    (v_ot_color, 'Obsidian', 1), (v_ot_color, 'Energy Pink', 2), (v_ot_color, 'Sky Pulse', 3),
    (v_ot_color, 'Solar Amber', 4), (v_ot_color, 'Ultraviolet', 5)
  ON CONFLICT (option_type_id, value) DO NOTHING;

  -- Add accessories tax class + effective-dated demo GST rates (idempotent)
  INSERT INTO public.tax_classes (code, name, hsn_code)
  VALUES ('ACCESSORIES_DEMO', 'Accessories Tax Class (Demo HSN 4202)', '4202')
  ON CONFLICT (code) DO NOTHING;

  SELECT id INTO v_tc_foot FROM public.tax_classes WHERE code = 'FOOTWEAR_UNCONFIGURED';
  SELECT id INTO v_tc_app FROM public.tax_classes WHERE code = 'APPAREL_UNCONFIGURED';
  SELECT id INTO v_tc_acc FROM public.tax_classes WHERE code = 'ACCESSORIES_DEMO';

  IF NOT EXISTS (SELECT 1 FROM public.tax_rates WHERE description = 'Demo Footwear GST 12%') THEN
    INSERT INTO public.tax_rates (tax_class_id, hsn_code, description, rate_bps, effective_from) VALUES
      (v_tc_foot, '6404', 'Demo Footwear GST 12%', 1200, '2026-01-01'),
      (v_tc_app, '6109', 'Demo Apparel GST 12%', 1200, '2026-01-01'),
      (v_tc_acc, '4202', 'Demo Accessories GST 18%', 1800, '2026-01-01');
  END IF;
END
$$;

-- ============================================================================
-- SECTION 3: STOCK LOCATIONS & SERVICEABLE PIN CODES
-- ============================================================================
INSERT INTO public.stock_locations (code, name, city, state, pincode) VALUES
  ('BLR-DEMO-01', 'SEEKIN Demo Hub (Bengaluru)', 'Bengaluru', 'Karnataka', '560001'),
  ('MYS-DEMO-01', 'SEEKIN Demo Hub (Mysuru)', 'Mysuru', 'Karnataka', '570001'),
  ('HUB-DEMO-01', 'SEEKIN Demo Hub (Hubballi)', 'Hubballi', 'Karnataka', '580001')
ON CONFLICT (code) DO NOTHING;

INSERT INTO public.serviceable_pincodes (pincode, city, state, is_serviceable, cod_available, eta_min_days, eta_max_days) VALUES
  ('560001', 'Bengaluru', 'Karnataka', TRUE, TRUE, 1, 2),
  ('560002', 'Bengaluru', 'Karnataka', TRUE, TRUE, 1, 2),
  ('560008', 'Bengaluru', 'Karnataka', TRUE, TRUE, 1, 3),
  ('560011', 'Bengaluru', 'Karnataka', TRUE, TRUE, 1, 3),
  ('560025', 'Bengaluru', 'Karnataka', TRUE, TRUE, 1, 3),
  ('560034', 'Bengaluru', 'Karnataka', TRUE, TRUE, 2, 3),
  ('560038', 'Bengaluru', 'Karnataka', TRUE, TRUE, 2, 3),
  ('560043', 'Bengaluru', 'Karnataka', TRUE, TRUE, 2, 4),
  ('560066', 'Bengaluru', 'Karnataka', TRUE, TRUE, 2, 4),
  ('560076', 'Bengaluru', 'Karnataka', TRUE, TRUE, 2, 4),
  ('560095', 'Bengaluru', 'Karnataka', TRUE, TRUE, 2, 4),
  ('560100', 'Bengaluru', 'Karnataka', TRUE, FALSE, 2, 4),
  ('560102', 'Bengaluru', 'Karnataka', TRUE, TRUE, 2, 4),
  ('570001', 'Mysuru', 'Karnataka', TRUE, TRUE, 2, 4),
  ('570009', 'Mysuru', 'Karnataka', TRUE, TRUE, 2, 5),
  ('575001', 'Mangaluru', 'Karnataka', TRUE, TRUE, 3, 5),
  ('580001', 'Hubballi', 'Karnataka', TRUE, TRUE, 3, 5),
  ('400001', 'Mumbai', 'Maharashtra', TRUE, FALSE, 3, 6),
  ('500001', 'Hyderabad', 'Telangana', TRUE, TRUE, 2, 5),
  ('600001', 'Chennai', 'Tamil Nadu', TRUE, TRUE, 2, 5)
ON CONFLICT (pincode) DO NOTHING;

-- ============================================================================
-- SECTION 4: 15 FICTIONAL SUPPLIERS & 10 FICTIONAL SELLERS
-- ============================================================================
INSERT INTO public.suppliers (name, contact_name, email, phone, city, state) VALUES
  ('Deccan Demo Footwear Supply', 'Raghavendra Rao', 'sup01@demo.seekin.invalid', '9000100001', 'Bengaluru', 'Karnataka'),
  ('Kaveri Knitwear & Apparel', 'Meenakshi Sundaram', 'sup02@demo.seekin.invalid', '9000100002', 'Tiruppur', 'Tamil Nadu'),
  ('Malnad Sole Crafters', 'Harish Gowda', 'sup03@demo.seekin.invalid', '9000100003', 'Mysuru', 'Karnataka'),
  ('Sahyadri Athletics Wholesale', 'Vikram Kulkarni', 'sup04@demo.seekin.invalid', '9000100004', 'Pune', 'Maharashtra'),
  ('Namma Metro Gear Distributors', 'Deepa Shetty', 'sup05@demo.seekin.invalid', '9000100005', 'Bengaluru', 'Karnataka'),
  ('Vindhya Polymer Soles', 'Anil Sharma', 'sup06@demo.seekin.invalid', '9000100006', 'Agra', 'Uttar Pradesh'),
  ('Coromandel Sports Goods', 'Karthik Subramanian', 'sup07@demo.seekin.invalid', '9000100007', 'Chennai', 'Tamil Nadu'),
  ('Godavari Textile Exports', 'Srinivas Reddy', 'sup08@demo.seekin.invalid', '9000100008', 'Hyderabad', 'Telangana'),
  ('Konkan Lace & Trim Co', 'Prashant Naik', 'sup09@demo.seekin.invalid', '9000100009', 'Mangaluru', 'Karnataka'),
  ('Deccan Care & Cleaners', 'Neha Joshi', 'sup10@demo.seekin.invalid', '9000100010', 'Bengaluru', 'Karnataka'),
  ('Tungabhadra Activewear', 'Mahesh Patil', 'sup11@demo.seekin.invalid', '9000100011', 'Hubballi', 'Karnataka'),
  ('Western Ghats Bag Works', 'Sneha Kamath', 'sup12@demo.seekin.invalid', '9000100012', 'Udupi', 'Karnataka'),
  ('Indus Court Footwear', 'Rohit Malhotra', 'sup13@demo.seekin.invalid', '9000100013', 'Gurugram', 'Haryana'),
  ('Bengaluru Urban Packaging & Care', 'Divya Nair', 'sup14@demo.seekin.invalid', '9000100014', 'Bengaluru', 'Karnataka'),
  ('Kolar Performance Mesh Supply', 'Santosh Kumar', 'sup15@demo.seekin.invalid', '9000100015', 'Kolar', 'Karnataka')
ON CONFLICT (name) DO NOTHING;

INSERT INTO public.sellers (slug, business_name, support_email, support_phone, status, commission_bps) VALUES
  ('demo-seller-01', 'Indiranagar Sneaker Vault (Demo)', 'seller01@demo.seekin.invalid', '9000200001', 'approved', 1000),
  ('demo-seller-02', 'Brigade Streetwear Co (Demo)', 'seller02@demo.seekin.invalid', '9000200002', 'approved', 1200),
  ('demo-seller-03', 'Koramangala Run Lab (Demo)', 'seller03@demo.seekin.invalid', '9000200003', 'approved', 1000),
  ('demo-seller-04', 'Jayanagar Court Kicks (Demo)', 'seller04@demo.seekin.invalid', '9000200004', 'approved', 1100),
  ('demo-seller-05', 'Mysuru Heritage Sandals (Demo)', 'seller05@demo.seekin.invalid', '9000200005', 'approved', 900),
  ('demo-seller-06', 'Whitefield Athleisure Hub (Demo)', 'seller06@demo.seekin.invalid', '9000200006', 'approved', 1200),
  ('demo-seller-07', 'HSR Kidswear Collective (Demo)', 'seller07@demo.seekin.invalid', '9000200007', 'approved', 1000),
  ('demo-seller-08', 'Malleshwaram Active Gear (Demo)', 'seller08@demo.seekin.invalid', '9000200008', 'pending', 1000),
  ('demo-seller-09', 'Electronic City Runners (Demo)', 'seller09@demo.seekin.invalid', '9000200009', 'pending', 1200),
  ('demo-seller-10', 'Banashankari Outlet (Demo)', 'seller10@demo.seekin.invalid', '9000200010', 'suspended', 1500)
ON CONFLICT (slug) DO NOTHING;

-- ============================================================================
-- SECTION 5: 15 PROMOTIONS / COUPONS, 8 BANNERS & 4 CONTENT SECTIONS
-- ============================================================================
INSERT INTO public.promotions (code, name, promo_type, discount_type, discount_value, min_order_paise, max_discount_paise, usage_limit, b2b_eligible, starts_at, ends_at, is_active) VALUES
  ('SEEKIN10', 'SEEKIN Welcome 10% Off (Demo)', 'coupon', 'percentage', 1000, 149900, 100000, 500, FALSE, NOW() - INTERVAL '180 days', NOW() + INTERVAL '180 days', TRUE),
  ('FLAT500', 'Flat ₹500 Off Footwear (Demo)', 'coupon', 'fixed_paise', 50000, 349900, 50000, 300, FALSE, NOW() - INTERVAL '150 days', NOW() + INTERVAL '120 days', TRUE),
  ('RUNNER15', 'Running Collection 15% Off (Demo)', 'seasonal', 'percentage', 1500, 249900, 150000, 250, FALSE, NOW() - INTERVAL '120 days', NOW() + INTERVAL '90 days', TRUE),
  ('B2BBULK12', 'Verified B2B 12% Bonus (Demo)', 'coupon', 'percentage', 1200, 1500000, 500000, 100, TRUE, NOW() - INTERVAL '180 days', NOW() + INTERVAL '180 days', TRUE),
  ('FLASH20', 'Midnight Kinetic Flash 20% (Demo)', 'flash_sale', 'percentage', 2000, 299900, 200000, 150, FALSE, NOW() - INTERVAL '30 days', NOW() + INTERVAL '15 days', TRUE),
  ('TEE250', 'Apparel ₹250 Off (Demo)', 'coupon', 'fixed_paise', 25000, 129900, 25000, 400, FALSE, NOW() - INTERVAL '90 days', NOW() + INTERVAL '90 days', TRUE),
  ('ACCESSORY200', 'Gear Bundle ₹200 Off (Demo)', 'bundle', 'fixed_paise', 20000, 79900, 20000, 300, FALSE, NOW() - INTERVAL '60 days', NOW() + INTERVAL '60 days', TRUE),
  ('KIDS300', 'Kids Active ₹300 Off (Demo)', 'seasonal', 'fixed_paise', 30000, 179900, 30000, 200, FALSE, NOW() - INTERVAL '45 days', NOW() + INTERVAL '60 days', TRUE),
  ('COURT12', 'Basketball Court 12% Off (Demo)', 'coupon', 'percentage', 1200, 399900, 180000, 150, FALSE, NOW() - INTERVAL '75 days', NOW() + INTERVAL '75 days', TRUE),
  ('BENGALURU150', 'Local Delivery ₹150 Off (Demo)', 'coupon', 'fixed_paise', 15000, 199900, 15000, 500, FALSE, NOW() - INTERVAL '100 days', NOW() + INTERVAL '80 days', TRUE),
  ('SUMMER2026', 'Expired Summer Drop 15% (Demo)', 'seasonal', 'percentage', 1500, 199900, 100000, 200, FALSE, NOW() - INTERVAL '180 days', NOW() - INTERVAL '60 days', FALSE),
  ('MONSOON400', 'Expired Monsoon Offer ₹400 (Demo)', 'coupon', 'fixed_paise', 40000, 249900, 40000, 150, FALSE, NOW() - INTERVAL '140 days', NOW() - INTERVAL '30 days', FALSE),
  ('FLASHOLD', 'Expired Flash Sale 25% (Demo)', 'flash_sale', 'percentage', 2500, 499900, 250000, 100, FALSE, NOW() - INTERVAL '110 days', NOW() - INTERVAL '40 days', FALSE),
  ('EARLYBIRD10', 'Expired Launch 10% (Demo)', 'coupon', 'percentage', 1000, 99900, 80000, 300, FALSE, NOW() - INTERVAL '175 days', NOW() - INTERVAL '95 days', FALSE),
  ('DIWALI600', 'Expired Festive ₹600 Off (Demo)', 'seasonal', 'fixed_paise', 60000, 449900, 60000, 250, FALSE, NOW() - INTERVAL '50 days', NOW() - INTERVAL '10 days', FALSE)
ON CONFLICT (code) DO NOTHING;

INSERT INTO public.banners (title, subtitle, image_path, alt_text, target_url, sort_order, is_active)
SELECT v.title, v.subtitle, v.image_path, v.alt_text, v.target_url, v.sort_order, v.is_active
FROM (VALUES
  ('KINETIC DROP 01 (DEMO)', 'Engineered Runners & Lifestyle Sneakers', '/demo-assets/banner-1.svg', 'SEEKIN Kinetic Drop 01 sneaker hero banner', '/collections/sneakers', 1, TRUE),
  ('BEST OR NOTHING (DEMO)', 'SEEKIN Own-Brand Performance Series', '/demo-assets/banner-2.svg', 'SEEKIN own-brand performance collection banner', '/brands/seekin', 2, TRUE),
  ('TRACK & TRAINING (DEMO)', 'Breathable Mesh + Responsive Cushioning', '/demo-assets/banner-3.svg', 'Track and training footwear collection banner', '/activities/training', 3, TRUE),
  ('STREETWEAR ESSENTIALS (DEMO)', 'Heavyweight Tees & Everyday Sandals', '/demo-assets/banner-4.svg', 'Streetwear apparel and sandals banner', '/collections/t-shirts', 4, TRUE),
  ('KIDS ACTIVE PLAY (DEMO)', 'Durable Dailywear Footwear UK 2-5', '/demo-assets/banner-5.svg', 'Kids activewear footwear banner', '/departments/kids', 5, TRUE),
  ('MONSOON CARE KIT (DEMO)', 'Protective Sprays, Laces & Socks', '/demo-assets/banner-6.svg', 'Accessories and shoe care kit banner', '/departments/accessories', 6, TRUE),
  ('WHOLESALE B2B TIERS (DEMO)', 'Verified Business Bulk Discounts', '/demo-assets/banner-7.svg', 'Wholesale B2B tier pricing banner', '/b2b', 7, FALSE),
  ('FESTIVE FLASH EDIT (DEMO)', 'Limited Demo Promotional Drops', '/demo-assets/banner-8.svg', 'Festive flash promotional banner', '/offers', 8, FALSE)
) AS v(title, subtitle, image_path, alt_text, target_url, sort_order, is_active)
WHERE NOT EXISTS (SELECT 1 FROM public.banners b WHERE b.image_path = v.image_path);

INSERT INTO public.content_sections (section_key, title, body, seo_title, seo_description, is_published) VALUES
  ('about_seekin', 'About SEEKIN — Best or Nothing (Demo)', 'SEEKIN is an academic hybrid footwear, apparel, and accessories commerce platform focused on precision sizing and product discovery.', 'About SEEKIN Footwear & Apparel', 'Learn about SEEKIN hybrid commerce demonstration.', TRUE),
  ('shipping_policy', 'Local Delivery & Shipping Policy (Demo Draft)', 'Orders ship from Bengaluru/Mysuru/Hubballi demo hubs. Delivery timelines depend on verified PIN serviceability.', 'SEEKIN Shipping Policy', 'PIN code delivery estimates and demo shipping guidelines.', TRUE),
  ('returns_policy', '7-Day Return & Size Exchange Policy (Demo Draft)', 'Eligible unused items with original tags and packaging may request a return or size exchange within 7 days of delivery.', 'SEEKIN 7-Day Returns & Exchanges', 'Conditions and workflow for 7-day returns and size exchanges.', TRUE),
  ('faq_general', 'Frequently Asked Questions (Demo)', 'How do I check my size? Use our UK/Apparel size charts on each product page. All demo orders are academic simulations.', 'SEEKIN Help & FAQ', 'Answers on sizing, demo invoices, and returns.', TRUE)
ON CONFLICT (section_key) DO NOTHING;

-- ============================================================================
-- SECTION 6: MAIN PROCEDURAL DEMO GENERATOR
-- Generates:
--   - 100 Products + 600 Variants + 600 Primary/Variant Media + Price Tiers
--   - 150 Fictional Customers + Addresses + 15 B2B Business Accounts
--   - 50 Purchase Orders + Partial/Full Receipts
--   - 300 Chronological Orders (6 months) + Line Snapshots + Payments + ~200 Invoices
--   - 25 Returns & Exchanges + Refunds + Credit Notes + Seller Commission Ledger
--   - 40 Expenses + Reconciliation Records + 200 Reviews + 30 Notifications + Audit Logs
-- ============================================================================
DO $$
DECLARE
  -- Guard: run generator only once
  v_already_seeded BOOLEAN;

  -- Lookup arrays
  v_brand_ids UUID[];
  v_brand_names TEXT[];
  v_type_ids UUID[];
  v_type_slugs TEXT[];
  v_act_ids UUID[];
  v_cat_ids UUID[];
  v_loc_ids UUID[];
  v_sup_ids UUID[];
  v_seller_ids UUID[];
  v_tc_foot UUID;
  v_tc_app UUID;
  v_tc_acc UUID;
  v_sc_foot UUID;
  v_sc_app UUID;

  -- Name/data pools
  v_first_names TEXT[] := ARRAY[
    'Aarav','Vivaan','Aditya','Vihaan','Arjun','Sai','Reyansh','Ayaan','Krishna','Ishaan',
    'Diya','Ananya','Aadhya','Saanvi','Pari','Anika','Navya','Myra','Ira','Meera',
    'Rohan','Karthik','Siddharth','Nikhil','Pranav','Varun','Tarun','Manish','Deepak','Suresh',
    'Priya','Kavya','Sneha','Pooja','Nandini','Shruti','Divya','Roshni','Aishwarya','Lakshmi'
  ];
  v_last_names TEXT[] := ARRAY[
    'Nair','Rao','Sharma','Patel','Kulkarni','Shetty','Reddy','Iyer','Menon','Gowda',
    'Deshmukh','Joshi','Bhat','Verma','Gupta','Mehta','Malhotra','Das','Pillai','Kamath'
  ];
  v_cities TEXT[] := ARRAY['Bengaluru','Mysuru','Mangaluru','Hubballi','Chennai','Hyderabad','Mumbai','Pune'];
  v_states TEXT[] := ARRAY['Karnataka','Karnataka','Karnataka','Karnataka','Tamil Nadu','Telangana','Maharashtra','Maharashtra'];
  v_pins TEXT[] := ARRAY['560001','570001','575001','580001','600001','500001','400001','560034'];
  v_color_names TEXT[] := ARRAY['Obsidian','Energy Pink','Sky Pulse','Solar Amber','Ultraviolet'];
  v_color_keys TEXT[] := ARRAY['obsidian','pink','sky','amber','violet'];
  v_color_hexes TEXT[] := ARRAY['#161616','#F04485','#1EB2F8','#EFAA21','#A18AF8'];
  v_adjectives TEXT[] := ARRAY['Kinetic','Velocity','Pulse','Strider','Apex','Terra','Aero','Court','Cloud','Street'];
  v_materials TEXT[] := ARRAY['Engineered Knit Mesh','Full-Grain Synthetic Leather','Breathable Flyweave','Organic Combed Cotton 220GSM','Ripstop Nylon & EVA'];

  -- Collections built during run
  v_prod_ids UUID[] := ARRAY[]::UUID[];
  v_var_ids UUID[] := ARRAY[]::UUID[];
  v_var_prod_ids UUID[] := ARRAY[]::UUID[];
  v_var_prices BIGINT[] := ARRAY[]::BIGINT[];
  v_var_mrps BIGINT[] := ARRAY[]::BIGINT[];
  v_var_costs BIGINT[] := ARRAY[]::BIGINT[];
  v_var_skus TEXT[] := ARRAY[]::TEXT[];
  v_var_labels TEXT[] := ARRAY[]::TEXT[];
  v_var_hsns TEXT[] := ARRAY[]::TEXT[];
  v_var_sellers UUID[] := ARRAY[]::UUID[];
  v_cust_ids UUID[] := ARRAY[]::UUID[];
  v_cust_types TEXT[] := ARRAY[]::TEXT[];
  v_cust_states TEXT[] := ARRAY[]::TEXT[];
  v_promo_ids UUID[];
  v_promo_codes TEXT[];

  -- Loop variables
  i INTEGER;
  j INTEGER;
  k INTEGER;
  v_pid UUID;
  v_vid UUID;
  v_bid UUID;
  v_tid UUID;
  v_tslug TEXT;
  v_dept TEXT;
  v_own_mode TEXT;
  v_seller_id UUID;
  v_status TEXT;
  v_tc_id UUID;
  v_sc_id UUID;
  v_hsn TEXT;
  v_mrp BIGINT;
  v_sell BIGINT;
  v_cost BIGINT;
  v_cidx INTEGER;
  v_size_lbl TEXT;
  v_size_sys TEXT;
  v_sizes_shoe TEXT[] := ARRAY['UK 7','UK 8','UK 9','UK 10'];
  v_sizes_kids TEXT[] := ARRAY['UK 2','UK 3','UK 4'];
  v_sizes_app TEXT[] := ARRAY['S','M','L'];
  v_sizes_acc TEXT[] := ARRAY['One Size','Pack of 2'];
  v_loc UUID;
  v_sup UUID;
  v_open_qty INTEGER;
  v_po_id UUID;
  v_po_status TEXT;
  v_po_total BIGINT;
  v_po_item_qty INTEGER;
  v_po_recv_qty INTEGER;
  v_rcpt_id UUID;

  -- Order variables
  v_cid UUID;
  v_ctype TEXT;
  v_cstate TEXT;
  v_is_intra BOOLEAN;
  v_ord_id UUID;
  v_ord_ts TIMESTAMPTZ;
  v_ord_num TEXT;
  v_ord_status TEXT;
  v_pay_status TEXT;
  v_ful_status TEXT;
  v_channel TEXT;
  v_pmode TEXT;
  v_pmethod TEXT;
  v_sub BIGINT;
  v_disc BIGINT;
  v_ship BIGINT;
  v_tax_sum BIGINT;
  v_tot BIGINT;
  v_lines INTEGER;
  v_v_pick INTEGER;
  v_qty INTEGER;
  v_bal INTEGER;
  v_ltot BIGINT;
  v_taxable BIGINT;
  v_ltax BIGINT;
  v_cgst BIGINT;
  v_sgst BIGINT;
  v_igst BIGINT;
  v_rate_bps INTEGER;
  v_oi_id UUID;
  v_pay_id UUID;
  v_inv_id UUID;
  v_inv_num TEXT;
  v_ship_id UUID;
  v_ret_id UUID;
  v_ret_type TEXT;
  v_ret_status TEXT;
  v_rep_vid UUID;
  v_comm_bps INTEGER;
  v_delivered_orders UUID[] := ARRAY[]::UUID[];
  v_delivered_items UUID[] := ARRAY[]::UUID[];
  v_delivered_custs UUID[] := ARRAY[]::UUID[];
  v_delivered_vars UUID[] := ARRAY[]::UUID[];
  v_delivered_prices BIGINT[] := ARRAY[]::BIGINT[];
  v_invoice_seq INTEGER := 2000;
  v_cn_seq INTEGER := 2000;
  v_city_idx INTEGER;
  v_promo_idx INTEGER;
  v_coupon_code TEXT;
  v_coupon_id UUID;
  v_comm_amt BIGINT;
BEGIN
  SELECT EXISTS (SELECT 1 FROM public.products WHERE slug = 'demo-seed-p-001')
  INTO v_already_seeded;

  IF v_already_seeded THEN
    RAISE NOTICE 'SEEKIN demo_seed.sql already applied; skipping duplicate generation.';
    RETURN;
  END IF;

  -- Load lookup arrays
  SELECT array_agg(id ORDER BY slug), array_agg(name ORDER BY slug) INTO v_brand_ids, v_brand_names FROM public.brands;
  SELECT array_agg(id ORDER BY slug), array_agg(slug ORDER BY slug) INTO v_type_ids, v_type_slugs FROM public.product_types;
  SELECT array_agg(id ORDER BY slug) INTO v_act_ids FROM public.activities;
  SELECT array_agg(id ORDER BY sort_order) INTO v_cat_ids FROM public.categories;
  SELECT array_agg(id ORDER BY code) INTO v_loc_ids FROM public.stock_locations;
  SELECT array_agg(id ORDER BY name) INTO v_sup_ids FROM public.suppliers;
  SELECT array_agg(id ORDER BY slug) INTO v_seller_ids FROM public.sellers WHERE status = 'approved';

  SELECT id INTO v_tc_foot FROM public.tax_classes WHERE code = 'FOOTWEAR_UNCONFIGURED';
  SELECT id INTO v_tc_app FROM public.tax_classes WHERE code = 'APPAREL_UNCONFIGURED';
  SELECT id INTO v_tc_acc FROM public.tax_classes WHERE code = 'ACCESSORIES_DEMO';
  SELECT id INTO v_sc_foot FROM public.size_charts WHERE size_system = 'UK' LIMIT 1;
  SELECT id INTO v_sc_app FROM public.size_charts WHERE size_system = 'APPAREL' LIMIT 1;

  SELECT array_agg(id), array_agg(code) INTO v_promo_ids, v_promo_codes FROM public.promotions WHERE is_active = TRUE;

  -- --------------------------------------------------------------------------
  -- A. Seller applications & disputes for the 10 sellers
  -- --------------------------------------------------------------------------
  INSERT INTO public.seller_applications (seller_id, business_name, contact_email, contact_phone, status, review_reason, reviewed_at)
  SELECT
    s.id,
    s.business_name,
    s.support_email,
    s.support_phone,
    CASE WHEN s.status = 'approved' THEN 'approved' WHEN s.status = 'pending' THEN 'pending' ELSE 'rejected' END,
    'Academic demo onboarding review',
    CASE WHEN s.status <> 'pending' THEN NOW() - INTERVAL '45 days' ELSE NULL END
  FROM public.sellers s
  WHERE NOT EXISTS (SELECT 1 FROM public.seller_applications sa WHERE sa.seller_id = s.id);

  FOR i IN 1..5 LOOP
    INSERT INTO public.seller_disputes (seller_id, subject, description, status, resolution_notes)
    VALUES (
      v_seller_ids[1 + ((i - 1) % array_length(v_seller_ids, 1))],
      'Demo Settlement Query #' || i,
      'Synthetic marketplace commission reconciliation review item #' || i,
      CASE WHEN i <= 2 THEN 'open' WHEN i = 3 THEN 'under_review' ELSE 'resolved' END,
      CASE WHEN i > 3 THEN 'Verified against simulated commission ledger' ELSE NULL END
    );
  END LOOP;

  -- --------------------------------------------------------------------------
  -- B. Generate 100 Products + 600 Variants + Media + Price Tiers + Opening Stock
  -- --------------------------------------------------------------------------
  FOR i IN 1..100 LOOP
    -- Product type distribution: 35 sneakers, 20 shoes, 15 sandals, 15 t-shirts, 15 accessories
    IF i <= 35 THEN v_tslug := 'sneakers';
    ELSIF i <= 55 THEN v_tslug := 'shoes';
    ELSIF i <= 70 THEN v_tslug := 'sandals';
    ELSIF i <= 85 THEN v_tslug := 't-shirts';
    ELSE v_tslug := 'accessories';
    END IF;

    SELECT id INTO v_tid FROM public.product_types WHERE slug = v_tslug;

    IF v_tslug = 'accessories' THEN
      v_dept := 'accessories';
      v_tc_id := v_tc_acc; v_hsn := '4202'; v_sc_id := NULL;
    ELSIF v_tslug = 't-shirts' THEN
      v_dept := (ARRAY['men','women','kids','unisex'])[1 + (i % 4)];
      v_tc_id := v_tc_app; v_hsn := '6109'; v_sc_id := v_sc_app;
    ELSE
      v_dept := (ARRAY['men','women','kids','unisex'])[1 + (i % 4)];
      v_tc_id := v_tc_foot; v_hsn := '6404'; v_sc_id := v_sc_foot;
    END IF;

    -- Ownership mix: 60 retailer_owned, 20 own_brand (SEEKIN), 20 seller_listed
    IF i <= 20 THEN
      v_own_mode := 'own_brand';
      v_seller_id := NULL;
      SELECT id INTO v_bid FROM public.brands WHERE slug = 'seekin';
    ELSIF i <= 80 THEN
      v_own_mode := 'retailer_owned';
      v_seller_id := NULL;
      -- Pick among the 8 third-party brands
      v_bid := v_brand_ids[1 + (i % array_length(v_brand_ids, 1))];
    ELSE
      v_own_mode := 'seller_listed';
      v_seller_id := v_seller_ids[1 + ((i - 81) % array_length(v_seller_ids, 1))];
      v_bid := v_brand_ids[1 + (i % array_length(v_brand_ids, 1))];
    END IF;

    IF i <= 85 THEN v_status := 'published';
    ELSIF i <= 92 THEN v_status := 'submitted';
    ELSIF i <= 97 THEN v_status := 'draft';
    ELSE v_status := 'archived';
    END IF;

    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, seller_id, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, seo_title, seo_description, is_demo_data, created_at
    )
    VALUES (
      'demo-seed-p-' || LPAD(i::text, 3, '0'),
      v_adjectives[1 + (i % 10)] || ' ' || initcap(replace(v_tslug, '-', ' ')) || ' Series ' || i || ' (DEMO)',
      'Academic Demo ' || initcap(v_dept) || ' Edition',
      'Synthetic demonstration product for SEEKIN Admin verification. Designed for ' || v_dept || ' ' || v_tslug || ' catalogue testing.',
      v_bid, v_tid, v_dept, v_own_mode, v_seller_id, v_tc_id, v_sc_id,
      v_materials[1 + (i % 5)],
      'SKN-ST-' || LPAD(i::text, 3, '0'),
      CASE WHEN v_dept = 'accessories' THEN 'unisex' ELSE v_dept END,
      v_status,
      'SEEKIN Demo ' || initcap(v_tslug) || ' #' || i,
      'Synthetic academic catalogue metadata for SEEKIN.',
      TRUE,
      NOW() - ((180 - (i % 150)) || ' days')::interval
    )
    RETURNING id INTO v_pid;

    v_prod_ids := array_append(v_prod_ids, v_pid);

    -- Link categories & activities
    INSERT INTO public.product_categories (product_id, category_id)
    VALUES (v_pid, v_cat_ids[1 + (i % array_length(v_cat_ids, 1))]) ON CONFLICT DO NOTHING;
    INSERT INTO public.product_activities (product_id, activity_id)
    VALUES (v_pid, v_act_ids[1 + (i % array_length(v_act_ids, 1))]) ON CONFLICT DO NOTHING;

    IF v_own_mode = 'seller_listed' THEN
      INSERT INTO public.listing_approvals (product_id, seller_id, decision, reason)
      VALUES (
        v_pid, v_seller_id,
        CASE WHEN v_status = 'published' THEN 'approved' ELSE 'submitted' END,
        'Demo marketplace moderation record'
      );
    END IF;

    -- Base price by product type (paise)
    IF v_tslug = 'sneakers' THEN v_mrp := (3999 + (i % 9) * 1000) * 100;
    ELSIF v_tslug = 'shoes' THEN v_mrp := (2999 + (i % 7) * 800) * 100;
    ELSIF v_tslug = 'sandals' THEN v_mrp := (1299 + (i % 5) * 400) * 100;
    ELSIF v_tslug = 't-shirts' THEN v_mrp := (999 + (i % 4) * 300) * 100;
    ELSE v_mrp := (499 + (i % 4) * 250) * 100;
    END IF;

    -- ~35% discounted products (85% of MRP, strictly <= MRP)
    IF (i % 3 = 0) THEN v_sell := (v_mrp * 85) / 100;
    ELSE v_sell := v_mrp;
    END IF;
    IF v_sell < 19900 THEN v_sell := 19900; END IF;
    v_cost := (v_sell * 55) / 100;

    -- Primary product image
    v_cidx := 1 + (i % 5);
    INSERT INTO public.product_media (product_id, media_type, storage_bucket, storage_path, alt_text, is_primary, sort_order)
    VALUES (
      v_pid, 'image', 'product-media',
      '/demo-assets/' || v_tslug || '-' || v_color_keys[v_cidx] || '.svg',
      v_adjectives[1 + (i % 10)] || ' ' || v_tslug || ' in ' || v_color_names[v_cidx] || ' (DEMO)',
      TRUE, 0
    );

    -- Add B2B wholesale tiers for 30 products
    IF i <= 30 THEN
      INSERT INTO public.price_tiers (product_id, min_qty, max_qty, discount_bps, is_active) VALUES
        (v_pid, 5, 14, 1000, TRUE),
        (v_pid, 15, NULL, 1800, TRUE);
    END IF;

    -- 6 Variants per product = 600 variants
    FOR j IN 1..6 LOOP
      v_cidx := 1 + ((i + j) % 5);
      IF v_tslug IN ('sneakers','shoes','sandals') THEN
        IF v_dept = 'kids' THEN
          v_size_lbl := v_sizes_kids[1 + ((j - 1) % 3)];
        ELSE
          v_size_lbl := v_sizes_shoe[1 + ((j - 1) % 4)];
        END IF;
        v_size_sys := 'UK';
      ELSIF v_tslug = 't-shirts' THEN
        v_size_lbl := v_sizes_app[1 + ((j - 1) % 3)];
        v_size_sys := 'APPAREL';
      ELSE
        v_size_lbl := v_sizes_acc[1 + ((j - 1) % 2)];
        v_size_sys := 'ONE_SIZE';
      END IF;

      -- Unique canonical_option_key per product
      INSERT INTO public.variants (
        product_id, sku, canonical_option_key, size_label, size_system,
        color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
      )
      VALUES (
        v_pid,
        'SKN-D' || LPAD(i::text, 3, '0') || '-V' || j,
        v_size_lbl || '|' || v_color_names[v_cidx] || '|V' || j,
        v_size_lbl,
        v_size_sys,
        v_color_names[v_cidx],
        v_color_hexes[v_cidx],
        v_mrp,
        v_sell,
        v_cost,
        TRUE
      )
      RETURNING id INTO v_vid;

      v_var_ids := array_append(v_var_ids, v_vid);
      v_var_prod_ids := array_append(v_var_prod_ids, v_pid);
      v_var_prices := array_append(v_var_prices, v_sell);
      v_var_mrps := array_append(v_var_mrps, v_mrp);
      v_var_costs := array_append(v_var_costs, v_cost);
      v_var_skus := array_append(v_var_skus, 'SKN-D' || LPAD(i::text, 3, '0') || '-V' || j);
      v_var_labels := array_append(v_var_labels, v_size_lbl || ' / ' || v_color_names[v_cidx]);
      v_var_hsns := array_append(v_var_hsns, v_hsn);
      v_var_sellers := array_append(v_var_sellers, v_seller_id);

      -- Link variant to a supplier
      v_sup := v_sup_ids[1 + ((i + j) % array_length(v_sup_ids, 1))];
      INSERT INTO public.variant_suppliers (variant_id, supplier_id, supplier_sku, unit_cost_paise, lead_time_days, is_primary)
      VALUES (v_vid, v_sup, 'SUP-' || LPAD(i::text, 3, '0') || '-' || j, v_cost, 3 + (j % 5), TRUE)
      ON CONFLICT DO NOTHING;

      -- Link variant_options (size + color)
      INSERT INTO public.variant_options (variant_id, option_value_id)
      SELECT v_vid, ov.id
      FROM public.option_values ov
      WHERE ov.value IN (v_size_lbl, v_color_names[v_cidx])
      ON CONFLICT DO NOTHING;

      -- Stock location & opening stock (ensure bestsellers have high stock, some low/zero stock)
      v_loc := v_loc_ids[1 + ((i + j) % array_length(v_loc_ids, 1))];
      IF i <= 15 THEN
        v_open_qty := 140; -- Bestseller pool
      ELSIF (i >= 86 AND j = 1) THEN
        v_open_qty := 0;   -- Out-of-stock scenario
      ELSIF (i >= 75 AND i <= 85 AND j <= 2) THEN
        v_open_qty := 3;   -- Low-stock scenario
      ELSE
        v_open_qty := 25 + ((i * j) % 30);
      END IF;

      INSERT INTO public.inventory_balances (
        variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise
      )
      VALUES (v_vid, v_loc, v_own_mode, v_open_qty, 0, 5, v_cost)
      ON CONFLICT (variant_id, location_id) DO NOTHING;

      IF v_open_qty > 0 THEN
        INSERT INTO public.inventory_movements (
          variant_id, location_id, movement_type, qty_delta, unit_cost_paise,
          reference_type, idempotency_key, reason, created_at
        )
        VALUES (
          v_vid, v_loc, 'opening', v_open_qty, v_cost,
          'demo_seed', 'open-' || v_vid::text, 'Academic demo opening stock',
          NOW() - INTERVAL '180 days'
        );
      END IF;
    END LOOP;
  END LOOP;

  -- --------------------------------------------------------------------------
  -- C. 50 Purchase Orders + Receipts + Movements
  -- --------------------------------------------------------------------------
  FOR i IN 1..50 LOOP
    v_sup := v_sup_ids[1 + ((i - 1) % array_length(v_sup_ids, 1))];
    v_loc := v_loc_ids[1 + ((i - 1) % array_length(v_loc_ids, 1))];
    v_v_pick := 1 + ((i * 7) % 400); -- Pick variants with active stock

    IF i <= 40 THEN v_po_status := 'received';
    ELSIF i <= 46 THEN v_po_status := 'partially_received';
    ELSE v_po_status := 'ordered';
    END IF;

    v_po_item_qty := 15 + (i % 15);
    v_po_recv_qty := CASE
      WHEN v_po_status = 'received' THEN v_po_item_qty
      WHEN v_po_status = 'partially_received' THEN GREATEST(5, v_po_item_qty / 2)
      ELSE 0
    END;
    v_po_total := v_po_item_qty * v_var_costs[v_v_pick];

    INSERT INTO public.purchases (
      po_number, supplier_id, location_id, status, total_cost_paise,
      payable_status, paid_paise, notes, created_at
    )
    VALUES (
      'PO-DEMO-2026-' || LPAD(i::text, 3, '0'),
      v_sup, v_loc, v_po_status, v_po_total,
      CASE WHEN v_po_status = 'received' AND i % 2 = 0 THEN 'paid' ELSE 'unpaid' END,
      CASE WHEN v_po_status = 'received' AND i % 2 = 0 THEN v_po_total ELSE 0 END,
      'Synthetic demo procurement PO #' || i,
      NOW() - ((175 - i * 3) || ' days')::interval
    )
    RETURNING id INTO v_po_id;

    INSERT INTO public.purchase_items (purchase_id, variant_id, ordered_qty, received_qty, unit_cost_paise)
    VALUES (v_po_id, v_var_ids[v_v_pick], v_po_item_qty, v_po_recv_qty, v_var_costs[v_v_pick]);

    IF v_po_recv_qty > 0 THEN
      INSERT INTO public.receipts (purchase_id, location_id, idempotency_key, notes, received_at)
      VALUES (v_po_id, v_loc, 'rcpt-demo-' || i, 'Demo goods receipt', NOW() - ((173 - i * 3) || ' days')::interval)
      RETURNING id INTO v_rcpt_id;

      INSERT INTO public.inventory_balances (variant_id, location_id, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise)
      VALUES (v_var_ids[v_v_pick], v_loc, v_po_recv_qty, 0, 5, v_var_costs[v_v_pick])
      ON CONFLICT (variant_id, location_id)
      DO UPDATE SET on_hand_qty = public.inventory_balances.on_hand_qty + v_po_recv_qty;

      INSERT INTO public.inventory_movements (
        variant_id, location_id, movement_type, qty_delta, unit_cost_paise,
        reference_type, reference_id, idempotency_key, reason, created_at
      )
      VALUES (
        v_var_ids[v_v_pick], v_loc, 'purchase_receipt', v_po_recv_qty, v_var_costs[v_v_pick],
        'receipt', v_rcpt_id::text, 'po-rcpt-' || i, 'PO-DEMO-2026-' || LPAD(i::text, 3, '0') || ' receipt',
        NOW() - ((173 - i * 3) || ' days')::interval
      );
    END IF;
  END LOOP;

  -- --------------------------------------------------------------------------
  -- D. 150 Fictional Indian Customers + Addresses + 15 B2B Business Accounts
  -- --------------------------------------------------------------------------
  FOR i IN 1..150 LOOP
    v_city_idx := 1 + ((i - 1) % array_length(v_cities, 1));
    IF i <= 15 THEN v_ctype := 'b2b';
    ELSIF i <= 140 THEN v_ctype := 'retail';
    ELSE v_ctype := 'guest';
    END IF;

    INSERT INTO public.customers (email, phone, full_name, customer_type, marketing_consent, status, created_at)
    VALUES (
      'demo.customer.' || LPAD(i::text, 3, '0') || '@demo.seekin.invalid',
      '98000' || LPAD(i::text, 5, '0'),
      v_first_names[1 + (i % array_length(v_first_names, 1))] || ' ' || v_last_names[1 + ((i * 3) % array_length(v_last_names, 1))] || ' (Demo)',
      v_ctype,
      (i % 3 = 0),
      CASE WHEN i = 139 THEN 'suspended' ELSE 'active' END,
      NOW() - ((180 - (i % 160)) || ' days')::interval
    )
    RETURNING id INTO v_cid;

    v_cust_ids := array_append(v_cust_ids, v_cid);
    v_cust_types := array_append(v_cust_types, v_ctype);
    v_cust_states := array_append(v_cust_states, v_states[v_city_idx]);

    IF v_ctype = 'b2b' THEN
      INSERT INTO public.business_accounts (customer_id, company_name, gstin, contact_phone, verification_status, default_discount_bps, reviewed_at)
      VALUES (
        v_cid,
        v_cities[v_city_idx] || ' Sports & Footwear Retail LLP #' || i || ' (Demo)',
        NULL,
        '98000' || LPAD(i::text, 5, '0'),
        CASE WHEN i <= 11 THEN 'approved' WHEN i <= 14 THEN 'pending' ELSE 'rejected' END,
        CASE WHEN i <= 11 THEN 1000 ELSE 0 END,
        CASE WHEN i <= 11 OR i = 15 THEN NOW() - INTERVAL '30 days' ELSE NULL END
      );
    END IF;
  END LOOP;

  -- --------------------------------------------------------------------------
  -- E. 300 Chronological Orders across 6 Months + Payments + Invoices + Ledgers
  -- --------------------------------------------------------------------------
  FOR i IN 1..300 LOOP
    v_ord_ts := NOW() - (((300 - i) * 180 / 300.0) || ' days')::interval;
    v_ord_num := 'SKN-DEMO-2026-' || LPAD((1000 + i)::text, 4, '0');
    k := 1 + ((i * 11) % 150);
    v_cid := v_cust_ids[k];
    v_ctype := v_cust_types[k];
    v_cstate := v_cust_states[k];
    v_is_intra := (v_cstate = 'Karnataka');
    v_city_idx := 1 + ((k - 1) % array_length(v_cities, 1));

    IF v_ctype = 'b2b' AND k <= 11 THEN
      v_pmode := 'b2b';
      v_channel := 'b2b';
    ELSE
      v_pmode := 'retail';
      v_channel := (ARRAY['website','instagram','whatsapp','manual_admin'])[1 + (i % 4)];
    END IF;

    -- Scenario status mix
    IF i % 20 = 1 THEN
      v_ord_status := 'pending_payment'; v_pay_status := 'pending'; v_ful_status := 'unfulfilled';
    ELSIF i % 20 = 2 THEN
      v_ord_status := 'confirmed'; v_pay_status := CASE WHEN i % 2 = 0 THEN 'cod_pending' ELSE 'captured' END; v_ful_status := 'unfulfilled';
    ELSIF i % 20 IN (3, 4) THEN
      v_ord_status := 'processing'; v_pay_status := 'captured'; v_ful_status := 'packed';
    ELSIF i % 20 = 5 THEN
      v_ord_status := 'partially_shipped'; v_pay_status := 'captured'; v_ful_status := 'dispatched';
    ELSIF i % 20 IN (6, 7) THEN
      v_ord_status := 'shipped'; v_pay_status := CASE WHEN i % 4 = 0 THEN 'cod_pending' ELSE 'captured' END; v_ful_status := 'in_transit';
    ELSIF i % 20 = 8 THEN
      v_ord_status := 'cancelled'; v_pay_status := 'failed'; v_ful_status := 'cancelled';
    ELSIF i % 20 = 9 AND i > 180 THEN
      v_ord_status := 'return_requested'; v_pay_status := 'captured'; v_ful_status := 'delivered';
    ELSIF i % 20 = 10 THEN
      v_ord_status := 'returned'; v_pay_status := 'refunded'; v_ful_status := 'returned';
    ELSE
      v_ord_status := 'delivered'; v_pay_status := CASE WHEN i % 5 = 0 THEN 'cod_collected' ELSE 'captured' END; v_ful_status := 'delivered';
    END IF;

    v_pmethod := CASE
      WHEN v_pay_status IN ('cod_pending','cod_collected') THEN 'cod'
      WHEN i % 4 = 0 THEN 'upi_demo'
      WHEN i % 4 = 1 THEN 'card_demo'
      WHEN i % 4 = 2 THEN 'bank_transfer'
      ELSE 'demo_manual'
    END;

    v_ship := CASE WHEN v_pmode = 'b2b' THEN 0 WHEN i % 3 = 0 THEN 7900 ELSE 0 END;

    -- Create order header (totals updated after lines)
    INSERT INTO public.orders (
      order_number, idempotency_key, customer_id, channel, pricing_mode,
      order_status, payment_status, fulfilment_status, place_of_supply_state, is_intra_state,
      tax_inclusive, subtotal_paise, discount_paise, shipping_paise, tax_paise, total_paise,
      is_demo_order, notes, created_at, updated_at
    )
    VALUES (
      v_ord_num, 'seed-ord-' || i, v_cid, v_channel, v_pmode,
      v_ord_status, v_pay_status, v_ful_status, v_cstate, v_is_intra,
      TRUE, 0, 0, v_ship, 0, 0,
      TRUE, 'Academic demo order #' || i, v_ord_ts, v_ord_ts
    )
    RETURNING id INTO v_ord_id;

    INSERT INTO public.order_addresses (order_id, address_type, recipient_name, phone, line1, city, state, pincode)
    VALUES (
      v_ord_id, 'shipping',
      'Demo Customer #' || k, '98000' || LPAD(k::text, 5, '0'),
      (10 + k) || ' Demo Street', v_cities[v_city_idx], v_cstate, v_pins[v_city_idx]
    );

    v_sub := 0;
    v_tax_sum := 0;
    v_lines := 1 + (i % 2); -- 1 or 2 line items per order (~450 items)

    FOR j IN 1..v_lines LOOP
      -- Pick from bestseller/healthy stock pool (first 400 variants)
      v_v_pick := 1 + (((i * 3) + j * 17) % 360);
      v_qty := CASE WHEN v_pmode = 'b2b' THEN 5 ELSE 1 + (j % 2) END;

      -- Ensure non-cancelled orders never go negative on stock at a single location
      IF v_ord_status <> 'cancelled' THEN
        SELECT location_id INTO v_loc
        FROM public.inventory_balances
        WHERE variant_id = v_var_ids[v_v_pick] AND (on_hand_qty - reserved_qty) >= v_qty
        LIMIT 1;

        IF v_loc IS NULL THEN
          -- Fallback to bestseller pool (variants 1..90 have 140 opening stock)
          v_v_pick := 1 + ((i + j) % 85);
          v_qty := 1;
          SELECT location_id INTO v_loc
          FROM public.inventory_balances
          WHERE variant_id = v_var_ids[v_v_pick] AND (on_hand_qty - reserved_qty) >= v_qty
          LIMIT 1;
        END IF;

        IF v_loc IS NOT NULL THEN
          UPDATE public.inventory_balances
          SET on_hand_qty = on_hand_qty - v_qty, updated_at = v_ord_ts
          WHERE variant_id = v_var_ids[v_v_pick] AND location_id = v_loc;

          INSERT INTO public.inventory_movements (
            variant_id, location_id, movement_type, qty_delta, unit_cost_paise,
            reference_type, reference_id, idempotency_key, reason, created_at
          )
          VALUES (
            v_var_ids[v_v_pick], v_loc, 'sale', -v_qty, v_var_costs[v_v_pick],
            'order', v_ord_id::text, 'sale-' || i || '-' || j, 'Demo order ' || v_ord_num, v_ord_ts
          );
        END IF;
      END IF;

      v_rate_bps := CASE WHEN v_var_hsns[v_v_pick] = '4202' THEN 1800 ELSE 1200 END;
      v_ltot := v_var_prices[v_v_pick] * v_qty;
      IF v_pmode = 'b2b' THEN
        v_ltot := (v_ltot * 90) / 100; -- 10% B2B tier snapshot
      END IF;

      v_taxable := ROUND((v_ltot::numeric * 10000) / (10000 + v_rate_bps))::bigint;
      v_ltax := v_ltot - v_taxable;
      IF v_is_intra THEN
        v_sgst := v_ltax / 2;
        v_cgst := v_ltax - v_sgst;
        v_igst := 0;
      ELSE
        v_cgst := 0; v_sgst := 0; v_igst := v_ltax;
      END IF;

      INSERT INTO public.order_items (
        order_id, product_id, variant_id, seller_id, sku_snapshot, product_title_snapshot,
        variant_label_snapshot, hsn_snapshot, qty, mrp_paise, unit_price_paise, discount_paise,
        cost_basis_paise, taxable_paise, tax_rate_bps, cgst_paise, sgst_paise, igst_paise,
        line_total_paise, commission_bps_snapshot, created_at
      )
      VALUES (
        v_ord_id, v_var_prod_ids[v_v_pick], v_var_ids[v_v_pick], v_var_sellers[v_v_pick],
        v_var_skus[v_v_pick], 'SEEKIN Demo Item (' || v_var_skus[v_v_pick] || ')',
        v_var_labels[v_v_pick], v_var_hsns[v_v_pick], v_qty,
        v_var_mrps[v_v_pick], v_var_prices[v_v_pick], 0,
        v_var_costs[v_v_pick], v_taxable, v_rate_bps, v_cgst, v_sgst, v_igst,
        v_ltot, CASE WHEN v_var_sellers[v_v_pick] IS NOT NULL THEN 1000 ELSE NULL END, v_ord_ts
      )
      RETURNING id INTO v_oi_id;

      IF v_var_sellers[v_v_pick] IS NOT NULL AND v_ord_status NOT IN ('cancelled','pending_payment') THEN
        v_comm_bps := 1000;
        v_comm_amt := (v_ltot * v_comm_bps) / 10000;
        INSERT INTO public.commission_entries (seller_id, order_id, order_item_id, entry_type, amount_paise, is_simulated, notes, created_at)
        VALUES
          (v_var_sellers[v_v_pick], v_ord_id, v_oi_id, 'gross_sale', v_ltot, TRUE, 'Simulated marketplace gross sale', v_ord_ts),
          (v_var_sellers[v_v_pick], v_ord_id, v_oi_id, 'commission_fee', -v_comm_amt, TRUE, 'Simulated 10% platform commission', v_ord_ts);
      END IF;

      v_sub := v_sub + v_ltot;
      v_tax_sum := v_tax_sum + v_ltax;

      IF j = 1 AND v_ord_status IN ('delivered','returned','return_requested') THEN
        v_delivered_orders := array_append(v_delivered_orders, v_ord_id);
        v_delivered_items := array_append(v_delivered_items, v_oi_id);
        v_delivered_custs := array_append(v_delivered_custs, v_cid);
        v_delivered_vars := array_append(v_delivered_vars, v_var_ids[v_v_pick]);
        v_delivered_prices := array_append(v_delivered_prices, v_ltot);
      END IF;
    END LOOP;

    -- Apply active coupon on ~20% of non-cancelled orders
    v_disc := 0;
    v_coupon_code := NULL;
    IF i % 5 = 0 AND v_ord_status <> 'cancelled' AND v_sub >= 150000 AND v_promo_ids IS NOT NULL THEN
      v_promo_idx := 1 + (i % array_length(v_promo_ids, 1));
      v_coupon_id := v_promo_ids[v_promo_idx];
      v_coupon_code := v_promo_codes[v_promo_idx];
      v_disc := LEAST(25000, v_sub / 10);
      INSERT INTO public.coupon_redemptions (promotion_id, order_id, customer_id, discount_paise, created_at)
      VALUES (v_coupon_id, v_ord_id, v_cid, v_disc, v_ord_ts) ON CONFLICT DO NOTHING;
      UPDATE public.promotions SET used_count = used_count + 1 WHERE id = v_coupon_id;
    END IF;

    v_tot := GREATEST(0, v_sub - v_disc + v_ship);

    UPDATE public.orders
    SET subtotal_paise = v_sub, discount_paise = v_disc, tax_paise = v_tax_sum, total_paise = v_tot, coupon_code = v_coupon_code
    WHERE id = v_ord_id;

    -- Status history
    INSERT INTO public.order_status_history (order_id, from_status, to_status, note, created_at)
    VALUES (v_ord_id, NULL, 'pending_payment', 'Demo order created', v_ord_ts);
    IF v_ord_status <> 'pending_payment' THEN
      INSERT INTO public.order_status_history (order_id, from_status, to_status, note, created_at)
      VALUES (v_ord_id, 'pending_payment', v_ord_status, 'Demo chronological transition', v_ord_ts + INTERVAL '4 hours');
    END IF;

    -- Payment record
    INSERT INTO public.payment_records (order_id, method, provider_ref, amount_paise, status, is_demo, recorded_at)
    VALUES (
      v_ord_id, v_pmethod, 'DEMO-TXN-' || LPAD(i::text, 5, '0'), v_tot, v_pay_status, TRUE, v_ord_ts
    )
    RETURNING id INTO v_pay_id;

    -- Shipment & tracking events for shipped/delivered/returned orders
    IF v_ful_status IN ('dispatched','in_transit','delivered','returned') THEN
      INSERT INTO public.shipments (order_id, carrier, awb_number, shipping_fee_paise, status, created_at)
      VALUES (
        v_ord_id,
        CASE WHEN i % 2 = 0 THEN 'manual_local' ELSE 'shiprocket_demo' END,
        'AWB-DEMO-' || LPAD(i::text, 6, '0'),
        v_ship,
        CASE WHEN v_ful_status = 'delivered' THEN 'delivered' WHEN v_ful_status = 'returned' THEN 'rto' ELSE 'in_transit' END,
        v_ord_ts + INTERVAL '1 day'
      )
      RETURNING id INTO v_ship_id;

      INSERT INTO public.tracking_events (shipment_id, status, location, description, occurred_at) VALUES
        (v_ship_id, 'dispatched', 'Bengaluru Hub', 'Dispatched from SEEKIN demo warehouse', v_ord_ts + INTERVAL '1 day');
      IF v_ful_status = 'delivered' THEN
        INSERT INTO public.tracking_events (shipment_id, status, location, description, occurred_at) VALUES
          (v_ship_id, 'delivered', v_cities[v_city_idx], 'Delivered to customer (DEMO)', v_ord_ts + INTERVAL '3 days');
      END IF;
    END IF;

    -- Issue ~220 DEMO Invoices for confirmed/processing/shipped/delivered/return orders
    IF v_ord_status NOT IN ('pending_payment', 'cancelled') THEN
      v_invoice_seq := v_invoice_seq + 1;
      v_inv_num := 'INV-DEMO-2026-' || v_invoice_seq;

      INSERT INTO public.invoices (
        invoice_number, order_id, issuer_name, place_of_supply_state,
        subtotal_paise, tax_paise, total_paise, is_demo_invoice, issued_at
      )
      VALUES (
        v_inv_num, v_ord_id, 'SEEKIN (DEMO Platform)', v_cstate,
        v_sub - v_tax_sum, v_tax_sum, v_tot, TRUE, v_ord_ts
      )
      RETURNING id INTO v_inv_id;

      INSERT INTO public.invoice_items (
        invoice_id, order_item_id, sku_snapshot, description_snapshot, hsn_snapshot, qty,
        taxable_paise, cgst_paise, sgst_paise, igst_paise, line_total_paise
      )
      SELECT
        v_inv_id, oi.id, oi.sku_snapshot,
        oi.product_title_snapshot || ' — ' || oi.variant_label_snapshot,
        oi.hsn_snapshot, oi.qty, oi.taxable_paise, oi.cgst_paise, oi.sgst_paise, oi.igst_paise, oi.line_total_paise
      FROM public.order_items oi
      WHERE oi.order_id = v_ord_id;

      IF v_pay_status = 'refunded' THEN
        INSERT INTO public.refunds (payment_id, order_id, amount_paise, reason, status, idempotency_key, created_at)
        VALUES (v_pay_id, v_ord_id, v_tot, 'Demo return/cancellation refund', 'recorded', 'ref-demo-' || i, v_ord_ts + INTERVAL '5 days');

        v_cn_seq := v_cn_seq + 1;
        INSERT INTO public.credit_notes (credit_note_number, invoice_id, order_id, amount_paise, tax_paise, reason, is_demo_note, issued_at)
        VALUES ('CN-DEMO-2026-' || v_cn_seq, v_inv_id, v_ord_id, v_tot, v_tax_sum, 'Demo return credit adjustment', TRUE, v_ord_ts + INTERVAL '5 days');
      END IF;
    END IF;
  END LOOP;

  -- --------------------------------------------------------------------------
  -- F. 25 Returns & Size Exchanges (referencing eligible delivered/returned orders)
  -- --------------------------------------------------------------------------
  FOR i IN 1..LEAST(25, array_length(v_delivered_orders, 1)) LOOP
    IF i <= 15 THEN v_ret_type := 'return_refund';
    ELSIF i <= 22 THEN v_ret_type := 'size_exchange';
    ELSE v_ret_type := 'exchange';
    END IF;

    IF i <= 5 THEN v_ret_status := 'requested';
    ELSIF i <= 9 THEN v_ret_status := 'approved';
    ELSIF i <= 13 THEN v_ret_status := 'received';
    ELSIF i <= 20 THEN v_ret_status := 'inspected_pass';
    ELSE v_ret_status := 'closed';
    END IF;

    INSERT INTO public.returns (order_id, customer_id, return_type, status, reason, decision_reason, created_at)
    VALUES (
      v_delivered_orders[i], v_delivered_custs[i], v_ret_type, v_ret_status,
      CASE WHEN v_ret_type = 'size_exchange' THEN 'Need one UK size up' ELSE 'Demo fit / preference return within 7 days' END,
      CASE WHEN v_ret_status IN ('inspected_pass','closed') THEN 'Passed demo QC inspection' ELSE NULL END,
      NOW() - ((i * 2) || ' days')::interval
    )
    RETURNING id INTO v_ret_id;

    INSERT INTO public.return_items (return_id, order_item_id, qty, inspection_outcome, restock_qty)
    VALUES (
      v_ret_id, v_delivered_items[i], 1,
      CASE WHEN v_ret_status IN ('inspected_pass','closed') THEN 'pass_restock' ELSE 'pending' END,
      CASE WHEN v_ret_status IN ('inspected_pass','closed') THEN 1 ELSE 0 END
    );

    IF v_ret_status IN ('inspected_pass','closed') THEN
      v_loc := v_loc_ids[1];
      INSERT INTO public.inventory_balances (variant_id, location_id, on_hand_qty, reserved_qty, low_stock_threshold)
      VALUES (v_delivered_vars[i], v_loc, 1, 0, 5)
      ON CONFLICT (variant_id, location_id)
      DO UPDATE SET on_hand_qty = public.inventory_balances.on_hand_qty + 1;

      INSERT INTO public.inventory_movements (
        variant_id, location_id, movement_type, qty_delta, reference_type, reference_id, idempotency_key, reason, created_at
      )
      VALUES (
        v_delivered_vars[i], v_loc, 'return_restock', 1, 'return', v_ret_id::text, 'ret-restock-' || i, 'Demo return QC pass restock',
        NOW() - ((i * 2) || ' days')::interval
      );
    END IF;

    IF v_ret_type IN ('size_exchange','exchange') THEN
      v_rep_vid := v_var_ids[1 + ((i * 3) % 50)];
      INSERT INTO public.exchanges (return_id, original_order_item_id, replacement_variant_id, qty, price_diff_paise)
      VALUES (v_ret_id, v_delivered_items[i], v_rep_vid, 1, 0);
    END IF;
  END LOOP;

  -- --------------------------------------------------------------------------
  -- G. 40 Business Expenses & Reconciliation Entries
  -- --------------------------------------------------------------------------
  FOR i IN 1..40 LOOP
    INSERT INTO public.expenses (category, description, amount_paise, incurred_on, created_at)
    VALUES (
      (ARRAY['warehouse_rent','packaging','local_logistics','marketing_demo','software_tools'])[1 + (i % 5)],
      'Demo operational expense #' || i,
      (1500 + (i % 10) * 750) * 100,
      (CURRENT_DATE - (i * 4)),
      NOW() - ((i * 4) || ' days')::interval
    );
  END LOOP;

  INSERT INTO public.reconciliation_records (source_type, reference_id, expected_paise, settled_paise, status, notes)
  SELECT
    CASE WHEN pr.method = 'cod' THEN 'cod' WHEN pr.method = 'bank_transfer' THEN 'bank_transfer' ELSE 'demo_payment' END,
    COALESCE(pr.provider_ref, pr.id::text),
    pr.amount_paise,
    CASE WHEN pr.status IN ('captured','cod_collected') THEN pr.amount_paise ELSE 0 END,
    CASE WHEN pr.status IN ('captured','cod_collected') THEN 'matched' ELSE 'pending' END,
    'Academic demo payment reconciliation'
  FROM public.payment_records pr
  LIMIT 40;

  -- --------------------------------------------------------------------------
  -- H. 200 Demonstration Product Reviews
  -- --------------------------------------------------------------------------
  FOR i IN 1..200 LOOP
    INSERT INTO public.reviews (
      product_id, customer_id, rating, title, body, is_verified_purchase, is_demo_review, moderation_status, created_at
    )
    VALUES (
      v_prod_ids[1 + ((i - 1) % array_length(v_prod_ids, 1))],
      v_cust_ids[1 + ((i - 1) % array_length(v_cust_ids, 1))],
      3 + (i % 3),
      (ARRAY['Great cushioning (Demo)','Solid daily runner (Demo)','Clean minimalist fit (Demo)','True to UK size (Demo)'])[1 + (i % 4)],
      'Synthetic academic product review #' || i || '. Comfortable fit and neat stitching for demonstration testing.',
      (i % 4 <> 0),
      TRUE,
      CASE WHEN i <= 155 THEN 'approved' WHEN i <= 185 THEN 'pending' ELSE 'rejected' END,
      NOW() - ((i % 150) || ' days')::interval
    );
  END LOOP;

  -- --------------------------------------------------------------------------
  -- I. 30 Notifications & Initial Demo Seed Audit Logs
  -- --------------------------------------------------------------------------
  FOR i IN 1..30 LOOP
    INSERT INTO public.notifications (category, title, message, entity_type, dedupe_key, channel, delivery_status, created_at)
    VALUES (
      (ARRAY['low_stock','order','return','seller','system'])[1 + (i % 5)],
      'Demo Alert #' || i,
      'Synthetic operational alert #' || i || ' generated for SEEKIN Admin inbox verification.',
      'system',
      'demo-notif-' || LPAD(i::text, 3, '0'),
      CASE WHEN i > 24 THEN 'email_outbox' ELSE 'in_app' END,
      CASE WHEN i <= 12 THEN 'unread' WHEN i <= 24 THEN 'read' ELSE 'queued_demo' END,
      NOW() - ((i * 2) || ' days')::interval
    )
    ON CONFLICT (dedupe_key) DO NOTHING;
  END LOOP;

  INSERT INTO public.audit_logs (action, entity_type, entity_id, reason, changes_redacted) VALUES
    ('demo_seed_executed', 'database', 'demo_seed.sql', 'Populated 100 products, 600 variants, 150 customers, 300 orders, 50 POs, 200 reviews', '{"is_demo":true}'::jsonb),
    ('catalogue_bulk_seeded', 'products', '100_products', 'Seeded across sneakers, shoes, sandals, t-shirts, accessories', '{"count":100}'::jsonb),
    ('seller_onboarding_seeded', 'sellers', '10_sellers', 'Seeded 7 approved, 2 pending, 1 suspended fictional sellers', '{"count":10}'::jsonb);

  -- Populate promotion_scopes for active promotions
  INSERT INTO public.promotion_scopes (promotion_id, scope_type, target_id)
  SELECT p.id, 'all', NULL
  FROM public.promotions p
  WHERE p.is_active = TRUE
    AND NOT EXISTS (SELECT 1 FROM public.promotion_scopes ps WHERE ps.promotion_id = p.id);

  -- Update demo_invoice_seq past seeded invoice numbers to prevent collisions on next Admin order
  PERFORM setval('public.demo_invoice_seq', GREATEST(nextval('public.demo_invoice_seq'), v_invoice_seq + 10));
  PERFORM setval('public.demo_credit_note_seq', GREATEST(nextval('public.demo_credit_note_seq'), v_cn_seq + 10));
END
$$;

COMMIT;
