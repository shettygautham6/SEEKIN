-- ============================================================================
-- SEEKIN — Phase 1 Consolidated Supabase / PostgreSQL Database Setup
-- File: database_setup.sql (Sole SQL setup deliverable)
-- Schema Version: 1.0.0-phase1
-- Target: Supabase Managed PostgreSQL (PG 15/16/17) with Auth & Storage
--
-- EXECUTION POLICY (READ BEFORE RUNNING):
-- 1. Designed for a FRESH development Supabase project (or schema without SEEKIN tables).
-- 2. Preflight below ABORTS safely if core SEEKIN tables already exist (no DROP CASCADE).
-- 3. Do NOT embed real GSTINs, credentials, or Auth user passwords here.
-- 4. After running Sections 1-17, follow DATABASE_SETUP_GUIDE.md to create the initial
--    Owner user in Supabase Auth, assign the 'owner' role, enroll TOTP MFA, and run
--    the read-only verification queries in Section 18.
-- ============================================================================

-- ============================================================================
-- SECTION 1: HEADER, PREFLIGHT & TRANSACTION BOUNDARIES
-- ============================================================================
DO $$
BEGIN
  IF to_regclass('public.schema_versions') IS NOT NULL
     OR to_regclass('public.profiles') IS NOT NULL THEN
    RAISE EXCEPTION
      'SEEKIN preflight failed: schema_versions or profiles already exists. Aborting to prevent overwriting an existing database. Review DATABASE_SETUP_GUIDE.md for upgrade/backup steps.';
  END IF;
END
$$;

BEGIN;

-- ============================================================================
-- SECTION 2: SUPPORTED EXTENSIONS & SCHEMAS
-- ============================================================================
-- Built-in gen_random_uuid() (PG 13+) is used for UUID primary keys.
CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA extensions;

-- ============================================================================
-- SECTION 3: ENUMS / DOMAIN LOOKUP HELPERS
-- ============================================================================
-- Domain status values are enforced via explicit CHECK constraints on tables
-- (easier to evolve cleanly in forward-only Supabase upgrades than ALTER TYPE).
CREATE TABLE schema_versions (
  version TEXT PRIMARY KEY,
  description TEXT NOT NULL,
  applied_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ============================================================================
-- SECTION 4: IDENTITY & RBAC TABLES
-- ============================================================================
-- Linked 1:1 to auth.users; never stores password hashes or exposes auth.users to client.
CREATE TABLE profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  email TEXT NOT NULL UNIQUE,
  full_name TEXT NOT NULL,
  phone TEXT,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  preferred_locale TEXT NOT NULL DEFAULT 'en' CHECK (preferred_locale IN ('en', 'hi', 'kn')),
  preferred_theme TEXT NOT NULL DEFAULT 'light' CHECK (preferred_theme IN ('light', 'dark')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE roles (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  code TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL,
  description TEXT,
  is_system BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE permissions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  code TEXT NOT NULL UNIQUE,
  description TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE role_permissions (
  role_id UUID NOT NULL REFERENCES roles(id) ON DELETE CASCADE,
  permission_id UUID NOT NULL REFERENCES permissions(id) ON DELETE CASCADE,
  PRIMARY KEY (role_id, permission_id)
);

CREATE TABLE user_roles (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  role_id UUID NOT NULL REFERENCES roles(id) ON DELETE CASCADE,
  assigned_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (user_id, role_id)
);

-- ============================================================================
-- SECTION 5: CATALOGUE & MEDIA
-- ============================================================================
CREATE TABLE brands (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  slug TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL UNIQUE,
  is_own_brand BOOLEAN NOT NULL DEFAULT FALSE,
  description TEXT,
  logo_path TEXT,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE categories (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  slug TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL,
  department TEXT NOT NULL CHECK (department IN ('men', 'women', 'kids', 'accessories', 'unisex')),
  parent_id UUID REFERENCES categories(id) ON DELETE RESTRICT,
  sort_order INTEGER NOT NULL DEFAULT 0,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CHECK (parent_id IS DISTINCT FROM id)
);

CREATE TABLE product_types (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  slug TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL UNIQUE,
  requires_shoe_size BOOLEAN NOT NULL DEFAULT FALSE,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE activities (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  slug TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL UNIQUE,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE size_charts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL UNIQUE,
  size_system TEXT NOT NULL DEFAULT 'UK' CHECK (size_system IN ('UK', 'US', 'EU', 'APPAREL', 'ONE_SIZE')),
  measurements_json JSONB NOT NULL DEFAULT '[]'::jsonb,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE option_types (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  code TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL UNIQUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE option_values (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  option_type_id UUID NOT NULL REFERENCES option_types(id) ON DELETE CASCADE,
  value TEXT NOT NULL,
  metadata_json JSONB NOT NULL DEFAULT '{}'::jsonb,
  sort_order INTEGER NOT NULL DEFAULT 0,
  UNIQUE (option_type_id, value)
);

CREATE TABLE tax_classes (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  code TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL UNIQUE,
  hsn_code TEXT NOT NULL,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Sellers declared before products due to products.seller_id FK
CREATE TABLE sellers (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_user_id UUID UNIQUE REFERENCES profiles(id) ON DELETE RESTRICT,
  business_name TEXT NOT NULL,
  slug TEXT NOT NULL UNIQUE,
  gstin TEXT,
  pan TEXT,
  support_email TEXT NOT NULL,
  support_phone TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected', 'suspended')),
  commission_bps INTEGER CHECK (commission_bps IS NULL OR (commission_bps >= 0 AND commission_bps <= 5000)),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE products (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  slug TEXT NOT NULL UNIQUE,
  title TEXT NOT NULL,
  subtitle TEXT,
  description TEXT NOT NULL,
  brand_id UUID NOT NULL REFERENCES brands(id) ON DELETE RESTRICT,
  product_type_id UUID NOT NULL REFERENCES product_types(id) ON DELETE RESTRICT,
  department TEXT NOT NULL CHECK (department IN ('men', 'women', 'kids', 'accessories', 'unisex')),
  ownership_mode TEXT NOT NULL DEFAULT 'retailer_owned' CHECK (ownership_mode IN ('retailer_owned', 'own_brand', 'seller_listed')),
  seller_id UUID REFERENCES sellers(id) ON DELETE RESTRICT,
  tax_class_id UUID REFERENCES tax_classes(id) ON DELETE RESTRICT,
  size_chart_id UUID REFERENCES size_charts(id) ON DELETE SET NULL,
  material TEXT,
  style_code TEXT,
  gender_target TEXT DEFAULT 'unisex' CHECK (gender_target IN ('men', 'women', 'kids', 'unisex')),
  listing_status TEXT NOT NULL DEFAULT 'draft' CHECK (listing_status IN ('draft', 'submitted', 'approved', 'rejected', 'published', 'archived')),
  specifications_json JSONB NOT NULL DEFAULT '{}'::jsonb,
  future_media_meta_json JSONB NOT NULL DEFAULT '{}'::jsonb,
  seo_title TEXT,
  seo_description TEXT,
  is_demo_data BOOLEAN NOT NULL DEFAULT TRUE,
  created_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CHECK (
    (ownership_mode = 'seller_listed' AND seller_id IS NOT NULL)
    OR (ownership_mode <> 'seller_listed')
  )
);

CREATE TABLE product_categories (
  product_id UUID NOT NULL REFERENCES products(id) ON DELETE CASCADE,
  category_id UUID NOT NULL REFERENCES categories(id) ON DELETE RESTRICT,
  PRIMARY KEY (product_id, category_id)
);

CREATE TABLE product_activities (
  product_id UUID NOT NULL REFERENCES products(id) ON DELETE CASCADE,
  activity_id UUID NOT NULL REFERENCES activities(id) ON DELETE RESTRICT,
  PRIMARY KEY (product_id, activity_id)
);

CREATE TABLE variants (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  product_id UUID NOT NULL REFERENCES products(id) ON DELETE CASCADE,
  sku TEXT NOT NULL UNIQUE,
  barcode TEXT UNIQUE,
  canonical_option_key TEXT NOT NULL,
  size_label TEXT,
  size_system TEXT CHECK (size_system IS NULL OR size_system IN ('UK', 'US', 'EU', 'APPAREL', 'ONE_SIZE')),
  color_name TEXT NOT NULL DEFAULT 'Default',
  color_hex TEXT NOT NULL DEFAULT '#161616' CHECK (color_hex ~ '^#[0-9A-Fa-f]{6}$'),
  mrp_paise BIGINT NOT NULL CHECK (mrp_paise > 0),
  selling_price_paise BIGINT NOT NULL CHECK (selling_price_paise > 0 AND selling_price_paise <= mrp_paise),
  cost_paise BIGINT CHECK (cost_paise IS NULL OR cost_paise >= 0),
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (product_id, canonical_option_key)
);

CREATE TABLE variant_options (
  variant_id UUID NOT NULL REFERENCES variants(id) ON DELETE CASCADE,
  option_value_id UUID NOT NULL REFERENCES option_values(id) ON DELETE RESTRICT,
  PRIMARY KEY (variant_id, option_value_id)
);

CREATE TABLE product_media (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  product_id UUID NOT NULL REFERENCES products(id) ON DELETE CASCADE,
  variant_id UUID REFERENCES variants(id) ON DELETE SET NULL,
  media_type TEXT NOT NULL DEFAULT 'image' CHECK (media_type IN ('image', 'video')),
  storage_bucket TEXT NOT NULL DEFAULT 'product-media',
  storage_path TEXT NOT NULL,
  alt_text TEXT NOT NULL,
  is_primary BOOLEAN NOT NULL DEFAULT FALSE,
  sort_order INTEGER NOT NULL DEFAULT 0,
  metadata_json JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ============================================================================
-- SECTION 6: SUPPLIERS, SELLERS & PURCHASES
-- ============================================================================
CREATE TABLE suppliers (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL UNIQUE,
  contact_name TEXT,
  email TEXT,
  phone TEXT,
  gstin TEXT,
  address_text TEXT,
  city TEXT,
  state TEXT,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE variant_suppliers (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  variant_id UUID NOT NULL REFERENCES variants(id) ON DELETE CASCADE,
  supplier_id UUID NOT NULL REFERENCES suppliers(id) ON DELETE RESTRICT,
  supplier_sku TEXT,
  unit_cost_paise BIGINT NOT NULL CHECK (unit_cost_paise >= 0),
  lead_time_days INTEGER CHECK (lead_time_days IS NULL OR lead_time_days >= 0),
  is_primary BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (variant_id, supplier_id)
);

CREATE TABLE stock_locations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  code TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL,
  city TEXT NOT NULL,
  state TEXT NOT NULL,
  pincode TEXT NOT NULL CHECK (pincode ~ '^[0-9]{6}$'),
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE purchases (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  po_number TEXT NOT NULL UNIQUE,
  supplier_id UUID NOT NULL REFERENCES suppliers(id) ON DELETE RESTRICT,
  location_id UUID NOT NULL REFERENCES stock_locations(id) ON DELETE RESTRICT,
  status TEXT NOT NULL DEFAULT 'draft' CHECK (status IN ('draft', 'ordered', 'partially_received', 'received', 'cancelled')),
  total_cost_paise BIGINT NOT NULL DEFAULT 0 CHECK (total_cost_paise >= 0),
  payable_status TEXT NOT NULL DEFAULT 'unpaid' CHECK (payable_status IN ('unpaid', 'partially_paid', 'paid')),
  paid_paise BIGINT NOT NULL DEFAULT 0 CHECK (paid_paise >= 0),
  notes TEXT,
  created_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE purchase_items (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  purchase_id UUID NOT NULL REFERENCES purchases(id) ON DELETE CASCADE,
  variant_id UUID NOT NULL REFERENCES variants(id) ON DELETE RESTRICT,
  ordered_qty INTEGER NOT NULL CHECK (ordered_qty > 0),
  received_qty INTEGER NOT NULL DEFAULT 0 CHECK (received_qty >= 0 AND received_qty <= ordered_qty),
  unit_cost_paise BIGINT NOT NULL CHECK (unit_cost_paise >= 0),
  UNIQUE (purchase_id, variant_id)
);

CREATE TABLE receipts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  purchase_id UUID NOT NULL REFERENCES purchases(id) ON DELETE RESTRICT,
  location_id UUID NOT NULL REFERENCES stock_locations(id) ON DELETE RESTRICT,
  idempotency_key TEXT UNIQUE,
  notes TEXT,
  received_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
  received_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE seller_applications (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  seller_id UUID REFERENCES sellers(id) ON DELETE SET NULL,
  applicant_user_id UUID REFERENCES profiles(id) ON DELETE SET NULL,
  business_name TEXT NOT NULL,
  contact_email TEXT NOT NULL,
  contact_phone TEXT NOT NULL,
  kyc_doc_path TEXT,
  notes TEXT,
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected')),
  reviewed_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
  review_reason TEXT,
  reviewed_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE listing_approvals (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  product_id UUID NOT NULL REFERENCES products(id) ON DELETE CASCADE,
  seller_id UUID NOT NULL REFERENCES sellers(id) ON DELETE CASCADE,
  decision TEXT NOT NULL CHECK (decision IN ('submitted', 'approved', 'rejected')),
  reason TEXT,
  reviewed_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE seller_disputes (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  seller_id UUID NOT NULL REFERENCES sellers(id) ON DELETE CASCADE,
  raised_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
  subject TEXT NOT NULL,
  description TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'under_review', 'resolved', 'closed')),
  resolution_notes TEXT,
  resolved_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ============================================================================
-- SECTION 7: INVENTORY (BALANCES, APPEND-ONLY LEDGER, RESERVATIONS)
-- ============================================================================
CREATE TABLE inventory_balances (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  variant_id UUID NOT NULL REFERENCES variants(id) ON DELETE CASCADE,
  location_id UUID NOT NULL REFERENCES stock_locations(id) ON DELETE RESTRICT,
  ownership_source TEXT NOT NULL DEFAULT 'retailer_owned' CHECK (ownership_source IN ('retailer_owned', 'own_brand', 'seller_listed')),
  on_hand_qty INTEGER NOT NULL DEFAULT 0 CHECK (on_hand_qty >= 0),
  reserved_qty INTEGER NOT NULL DEFAULT 0 CHECK (reserved_qty >= 0 AND reserved_qty <= on_hand_qty),
  low_stock_threshold INTEGER NOT NULL DEFAULT 5 CHECK (low_stock_threshold >= 0),
  avg_cost_paise BIGINT CHECK (avg_cost_paise IS NULL OR avg_cost_paise >= 0),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (variant_id, location_id)
);

CREATE TABLE inventory_movements (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  variant_id UUID NOT NULL REFERENCES variants(id) ON DELETE RESTRICT,
  location_id UUID NOT NULL REFERENCES stock_locations(id) ON DELETE RESTRICT,
  movement_type TEXT NOT NULL CHECK (movement_type IN ('opening', 'purchase_receipt', 'reserve', 'release', 'sale', 'return_restock', 'transfer_out', 'transfer_in', 'adjustment')),
  qty_delta INTEGER NOT NULL,
  unit_cost_paise BIGINT CHECK (unit_cost_paise IS NULL OR unit_cost_paise >= 0),
  reference_type TEXT,
  reference_id TEXT,
  idempotency_key TEXT UNIQUE,
  reason TEXT NOT NULL,
  actor_id UUID REFERENCES profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE reservations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  variant_id UUID NOT NULL REFERENCES variants(id) ON DELETE RESTRICT,
  location_id UUID NOT NULL REFERENCES stock_locations(id) ON DELETE RESTRICT,
  reference_key TEXT NOT NULL,
  qty INTEGER NOT NULL CHECK (qty > 0),
  status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'committed', 'released', 'expired')),
  expires_at TIMESTAMPTZ NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ============================================================================
-- SECTION 8: PRICING, TAX & PROMOTIONS
-- ============================================================================
CREATE TABLE price_tiers (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  product_id UUID NOT NULL REFERENCES products(id) ON DELETE CASCADE,
  variant_id UUID REFERENCES variants(id) ON DELETE CASCADE,
  min_qty INTEGER NOT NULL CHECK (min_qty >= 2),
  max_qty INTEGER CHECK (max_qty IS NULL OR max_qty >= min_qty),
  unit_price_paise BIGINT CHECK (unit_price_paise IS NULL OR unit_price_paise > 0),
  discount_bps INTEGER CHECK (discount_bps IS NULL OR (discount_bps >= 0 AND discount_bps <= 7000)),
  effective_from TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  effective_to TIMESTAMPTZ CHECK (effective_to IS NULL OR effective_to > effective_from),
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CHECK (unit_price_paise IS NOT NULL OR discount_bps IS NOT NULL)
);

CREATE TABLE tax_rates (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tax_class_id UUID NOT NULL REFERENCES tax_classes(id) ON DELETE RESTRICT,
  hsn_code TEXT NOT NULL,
  description TEXT NOT NULL,
  rate_bps INTEGER NOT NULL CHECK (rate_bps >= 0 AND rate_bps <= 4000),
  effective_from DATE NOT NULL,
  effective_to DATE CHECK (effective_to IS NULL OR effective_to >= effective_from),
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE promotions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  code TEXT UNIQUE,
  name TEXT NOT NULL,
  promo_type TEXT NOT NULL CHECK (promo_type IN ('coupon', 'flash_sale', 'bundle', 'seasonal')),
  discount_type TEXT NOT NULL CHECK (discount_type IN ('fixed_paise', 'percentage')),
  discount_value INTEGER NOT NULL CHECK (discount_value > 0),
  min_order_paise BIGINT NOT NULL DEFAULT 0 CHECK (min_order_paise >= 0),
  max_discount_paise BIGINT CHECK (max_discount_paise IS NULL OR max_discount_paise >= 0),
  usage_limit INTEGER CHECK (usage_limit IS NULL OR usage_limit > 0),
  used_count INTEGER NOT NULL DEFAULT 0 CHECK (used_count >= 0),
  b2b_eligible BOOLEAN NOT NULL DEFAULT FALSE,
  starts_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  ends_at TIMESTAMPTZ CHECK (ends_at IS NULL OR ends_at > starts_at),
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CHECK (discount_type <> 'percentage' OR discount_value <= 9000)
);

CREATE TABLE promotion_scopes (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  promotion_id UUID NOT NULL REFERENCES promotions(id) ON DELETE CASCADE,
  scope_type TEXT NOT NULL CHECK (scope_type IN ('all', 'product', 'category', 'brand', 'product_type')),
  target_id UUID
);

-- ============================================================================
-- SECTION 9: CUSTOMERS, ORDERS & FULFILMENT
-- ============================================================================
CREATE TABLE customers (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  profile_id UUID UNIQUE REFERENCES profiles(id) ON DELETE SET NULL,
  email TEXT NOT NULL UNIQUE,
  phone TEXT,
  full_name TEXT NOT NULL,
  customer_type TEXT NOT NULL DEFAULT 'retail' CHECK (customer_type IN ('retail', 'b2b', 'guest')),
  marketing_consent BOOLEAN NOT NULL DEFAULT FALSE,
  status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'suspended')),
  notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE addresses (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  customer_id UUID NOT NULL REFERENCES customers(id) ON DELETE CASCADE,
  label TEXT NOT NULL DEFAULT 'Home',
  recipient_name TEXT NOT NULL,
  phone TEXT NOT NULL,
  line1 TEXT NOT NULL,
  line2 TEXT,
  city TEXT NOT NULL,
  state TEXT NOT NULL,
  pincode TEXT NOT NULL CHECK (pincode ~ '^[0-9]{6}$'),
  is_default BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE business_accounts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  customer_id UUID NOT NULL UNIQUE REFERENCES customers(id) ON DELETE CASCADE,
  company_name TEXT NOT NULL,
  gstin TEXT,
  contact_phone TEXT NOT NULL,
  verification_status TEXT NOT NULL DEFAULT 'pending' CHECK (verification_status IN ('pending', 'approved', 'rejected', 'suspended')),
  default_discount_bps INTEGER NOT NULL DEFAULT 0 CHECK (default_discount_bps >= 0 AND default_discount_bps <= 5000),
  reviewed_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
  reviewed_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE orders (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_number TEXT NOT NULL UNIQUE,
  idempotency_key TEXT UNIQUE,
  customer_id UUID REFERENCES customers(id) ON DELETE RESTRICT,
  channel TEXT NOT NULL DEFAULT 'manual_admin' CHECK (channel IN ('website', 'instagram', 'whatsapp', 'manual_admin', 'b2b')),
  pricing_mode TEXT NOT NULL DEFAULT 'retail' CHECK (pricing_mode IN ('retail', 'b2b')),
  order_status TEXT NOT NULL DEFAULT 'pending_payment' CHECK (order_status IN ('pending_payment', 'confirmed', 'processing', 'partially_shipped', 'shipped', 'delivered', 'cancelled', 'return_requested', 'returned')),
  payment_status TEXT NOT NULL DEFAULT 'pending' CHECK (payment_status IN ('pending', 'authorized', 'captured', 'cod_pending', 'cod_collected', 'failed', 'partially_refunded', 'refunded')),
  fulfilment_status TEXT NOT NULL DEFAULT 'unfulfilled' CHECK (fulfilment_status IN ('unfulfilled', 'packed', 'dispatched', 'in_transit', 'delivered', 'cancelled', 'returned')),
  place_of_supply_state TEXT NOT NULL,
  is_intra_state BOOLEAN NOT NULL DEFAULT TRUE,
  tax_inclusive BOOLEAN NOT NULL DEFAULT TRUE,
  currency TEXT NOT NULL DEFAULT 'INR' CHECK (currency = 'INR'),
  subtotal_paise BIGINT NOT NULL CHECK (subtotal_paise >= 0),
  discount_paise BIGINT NOT NULL DEFAULT 0 CHECK (discount_paise >= 0),
  shipping_paise BIGINT NOT NULL DEFAULT 0 CHECK (shipping_paise >= 0),
  tax_paise BIGINT NOT NULL DEFAULT 0 CHECK (tax_paise >= 0),
  total_paise BIGINT NOT NULL CHECK (total_paise >= 0),
  coupon_code TEXT,
  billing_gstin TEXT,
  is_demo_order BOOLEAN NOT NULL DEFAULT TRUE,
  notes TEXT,
  created_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE order_addresses (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id UUID NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  address_type TEXT NOT NULL CHECK (address_type IN ('shipping', 'billing')),
  recipient_name TEXT NOT NULL,
  phone TEXT NOT NULL,
  line1 TEXT NOT NULL,
  line2 TEXT,
  city TEXT NOT NULL,
  state TEXT NOT NULL,
  pincode TEXT NOT NULL CHECK (pincode ~ '^[0-9]{6}$'),
  UNIQUE (order_id, address_type)
);

CREATE TABLE fulfilment_groups (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id UUID NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  seller_id UUID REFERENCES sellers(id) ON DELETE RESTRICT,
  ownership_mode TEXT NOT NULL CHECK (ownership_mode IN ('retailer_owned', 'own_brand', 'seller_listed')),
  status TEXT NOT NULL DEFAULT 'unfulfilled' CHECK (status IN ('unfulfilled', 'packed', 'dispatched', 'delivered', 'cancelled', 'returned')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE order_items (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id UUID NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  fulfilment_group_id UUID REFERENCES fulfilment_groups(id) ON DELETE SET NULL,
  product_id UUID NOT NULL REFERENCES products(id) ON DELETE RESTRICT,
  variant_id UUID NOT NULL REFERENCES variants(id) ON DELETE RESTRICT,
  seller_id UUID REFERENCES sellers(id) ON DELETE RESTRICT,
  sku_snapshot TEXT NOT NULL,
  product_title_snapshot TEXT NOT NULL,
  variant_label_snapshot TEXT NOT NULL,
  hsn_snapshot TEXT NOT NULL,
  qty INTEGER NOT NULL CHECK (qty > 0),
  mrp_paise BIGINT NOT NULL CHECK (mrp_paise >= 0),
  unit_price_paise BIGINT NOT NULL CHECK (unit_price_paise >= 0),
  discount_paise BIGINT NOT NULL DEFAULT 0 CHECK (discount_paise >= 0),
  cost_basis_paise BIGINT CHECK (cost_basis_paise IS NULL OR cost_basis_paise >= 0),
  taxable_paise BIGINT NOT NULL CHECK (taxable_paise >= 0),
  tax_rate_bps INTEGER NOT NULL CHECK (tax_rate_bps >= 0 AND tax_rate_bps <= 4000),
  cgst_paise BIGINT NOT NULL DEFAULT 0 CHECK (cgst_paise >= 0),
  sgst_paise BIGINT NOT NULL DEFAULT 0 CHECK (sgst_paise >= 0),
  igst_paise BIGINT NOT NULL DEFAULT 0 CHECK (igst_paise >= 0),
  line_total_paise BIGINT NOT NULL CHECK (line_total_paise >= 0),
  commission_bps_snapshot INTEGER CHECK (commission_bps_snapshot IS NULL OR commission_bps_snapshot >= 0),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE order_status_history (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id UUID NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  from_status TEXT,
  to_status TEXT NOT NULL,
  note TEXT,
  actor_id UUID REFERENCES profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE coupon_redemptions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  promotion_id UUID NOT NULL REFERENCES promotions(id) ON DELETE RESTRICT,
  order_id UUID NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  customer_id UUID REFERENCES customers(id) ON DELETE SET NULL,
  discount_paise BIGINT NOT NULL CHECK (discount_paise >= 0),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (promotion_id, order_id)
);

-- ============================================================================
-- SECTION 10: PAYMENTS, RETURNS, INVOICES & ACCOUNTING
-- ============================================================================
CREATE TABLE payment_records (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id UUID NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  method TEXT NOT NULL CHECK (method IN ('demo_manual', 'cod', 'bank_transfer', 'upi_demo', 'card_demo')),
  provider_ref TEXT,
  amount_paise BIGINT NOT NULL CHECK (amount_paise >= 0),
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'authorized', 'captured', 'cod_pending', 'cod_collected', 'failed', 'refunded')),
  is_demo BOOLEAN NOT NULL DEFAULT TRUE,
  recorded_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
  recorded_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE refunds (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  payment_id UUID NOT NULL REFERENCES payment_records(id) ON DELETE RESTRICT,
  order_id UUID NOT NULL REFERENCES orders(id) ON DELETE RESTRICT,
  amount_paise BIGINT NOT NULL CHECK (amount_paise > 0),
  reason TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'recorded' CHECK (status IN ('pending', 'recorded', 'failed')),
  idempotency_key TEXT UNIQUE,
  created_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE shipments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id UUID NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  fulfilment_group_id UUID REFERENCES fulfilment_groups(id) ON DELETE SET NULL,
  carrier TEXT NOT NULL DEFAULT 'manual_local',
  awb_number TEXT,
  tracking_url TEXT,
  shipping_fee_paise BIGINT NOT NULL DEFAULT 0 CHECK (shipping_fee_paise >= 0),
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'packed', 'dispatched', 'in_transit', 'delivered', 'rto', 'cancelled')),
  is_reverse_pickup BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE tracking_events (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  shipment_id UUID NOT NULL REFERENCES shipments(id) ON DELETE CASCADE,
  status TEXT NOT NULL,
  location TEXT,
  description TEXT,
  occurred_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE returns (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id UUID NOT NULL REFERENCES orders(id) ON DELETE RESTRICT,
  customer_id UUID REFERENCES customers(id) ON DELETE SET NULL,
  return_type TEXT NOT NULL CHECK (return_type IN ('return_refund', 'size_exchange', 'exchange')),
  status TEXT NOT NULL DEFAULT 'requested' CHECK (status IN ('requested', 'approved', 'rejected', 'pickup_scheduled', 'received', 'inspected_pass', 'inspected_fail', 'refunded', 'replaced', 'closed')),
  reason TEXT NOT NULL,
  decision_reason TEXT,
  reviewed_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE return_items (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  return_id UUID NOT NULL REFERENCES returns(id) ON DELETE CASCADE,
  order_item_id UUID NOT NULL REFERENCES order_items(id) ON DELETE RESTRICT,
  qty INTEGER NOT NULL CHECK (qty > 0),
  inspection_outcome TEXT DEFAULT 'pending' CHECK (inspection_outcome IN ('pending', 'pass_restock', 'fail_damaged')),
  restock_qty INTEGER NOT NULL DEFAULT 0 CHECK (restock_qty >= 0 AND restock_qty <= qty)
);

CREATE TABLE exchanges (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  return_id UUID NOT NULL REFERENCES returns(id) ON DELETE CASCADE,
  original_order_item_id UUID NOT NULL REFERENCES order_items(id) ON DELETE RESTRICT,
  replacement_variant_id UUID NOT NULL REFERENCES variants(id) ON DELETE RESTRICT,
  qty INTEGER NOT NULL CHECK (qty > 0),
  price_diff_paise BIGINT NOT NULL DEFAULT 0,
  reservation_id UUID REFERENCES reservations(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE SEQUENCE demo_invoice_seq START 1001;
CREATE SEQUENCE demo_credit_note_seq START 1001;

CREATE TABLE invoices (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  invoice_number TEXT NOT NULL UNIQUE,
  order_id UUID NOT NULL REFERENCES orders(id) ON DELETE RESTRICT,
  issuer_name TEXT NOT NULL,
  issuer_gstin TEXT,
  buyer_gstin TEXT,
  place_of_supply_state TEXT NOT NULL,
  subtotal_paise BIGINT NOT NULL CHECK (subtotal_paise >= 0),
  tax_paise BIGINT NOT NULL CHECK (tax_paise >= 0),
  total_paise BIGINT NOT NULL CHECK (total_paise >= 0),
  is_demo_invoice BOOLEAN NOT NULL DEFAULT TRUE,
  storage_path TEXT,
  issued_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE invoice_items (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  invoice_id UUID NOT NULL REFERENCES invoices(id) ON DELETE CASCADE,
  order_item_id UUID NOT NULL REFERENCES order_items(id) ON DELETE RESTRICT,
  sku_snapshot TEXT NOT NULL,
  description_snapshot TEXT NOT NULL,
  hsn_snapshot TEXT NOT NULL,
  qty INTEGER NOT NULL CHECK (qty > 0),
  taxable_paise BIGINT NOT NULL CHECK (taxable_paise >= 0),
  cgst_paise BIGINT NOT NULL DEFAULT 0,
  sgst_paise BIGINT NOT NULL DEFAULT 0,
  igst_paise BIGINT NOT NULL DEFAULT 0,
  line_total_paise BIGINT NOT NULL CHECK (line_total_paise >= 0)
);

CREATE TABLE credit_notes (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  credit_note_number TEXT NOT NULL UNIQUE,
  invoice_id UUID NOT NULL REFERENCES invoices(id) ON DELETE RESTRICT,
  order_id UUID NOT NULL REFERENCES orders(id) ON DELETE RESTRICT,
  amount_paise BIGINT NOT NULL CHECK (amount_paise > 0),
  tax_paise BIGINT NOT NULL DEFAULT 0 CHECK (tax_paise >= 0),
  reason TEXT NOT NULL,
  is_demo_note BOOLEAN NOT NULL DEFAULT TRUE,
  issued_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
  issued_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE commission_entries (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  seller_id UUID NOT NULL REFERENCES sellers(id) ON DELETE RESTRICT,
  order_id UUID NOT NULL REFERENCES orders(id) ON DELETE RESTRICT,
  order_item_id UUID REFERENCES order_items(id) ON DELETE SET NULL,
  entry_type TEXT NOT NULL CHECK (entry_type IN ('gross_sale', 'commission_fee', 'refund_reversal', 'simulated_settlement')),
  amount_paise BIGINT NOT NULL,
  is_simulated BOOLEAN NOT NULL DEFAULT TRUE,
  notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE expenses (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  category TEXT NOT NULL,
  description TEXT NOT NULL,
  amount_paise BIGINT NOT NULL CHECK (amount_paise > 0),
  incurred_on DATE NOT NULL,
  recorded_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE reconciliation_records (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  source_type TEXT NOT NULL CHECK (source_type IN ('demo_payment', 'cod', 'bank_transfer', 'supplier_payable', 'seller_liability')),
  reference_id TEXT NOT NULL,
  expected_paise BIGINT NOT NULL,
  settled_paise BIGINT NOT NULL,
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'matched', 'discrepancy')),
  notes TEXT,
  reconciled_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
  reconciled_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ============================================================================
-- SECTION 11: CONTENT, SETTINGS, NOTIFICATIONS & AUDIT
-- ============================================================================
CREATE TABLE reviews (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  product_id UUID NOT NULL REFERENCES products(id) ON DELETE CASCADE,
  customer_id UUID REFERENCES customers(id) ON DELETE SET NULL,
  rating INTEGER NOT NULL CHECK (rating >= 1 AND rating <= 5),
  title TEXT,
  body TEXT NOT NULL,
  is_verified_purchase BOOLEAN NOT NULL DEFAULT FALSE,
  is_demo_review BOOLEAN NOT NULL DEFAULT TRUE,
  moderation_status TEXT NOT NULL DEFAULT 'pending' CHECK (moderation_status IN ('pending', 'approved', 'rejected')),
  moderated_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE banners (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  title TEXT NOT NULL,
  subtitle TEXT,
  image_path TEXT NOT NULL,
  alt_text TEXT NOT NULL,
  target_url TEXT CHECK (target_url IS NULL OR target_url ~ '^(/|https://)'),
  sort_order INTEGER NOT NULL DEFAULT 0,
  starts_at TIMESTAMPTZ,
  ends_at TIMESTAMPTZ CHECK (ends_at IS NULL OR starts_at IS NULL OR ends_at > starts_at),
  is_active BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE content_sections (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  section_key TEXT NOT NULL UNIQUE,
  title TEXT NOT NULL,
  body TEXT NOT NULL,
  seo_title TEXT,
  seo_description TEXT,
  is_published BOOLEAN NOT NULL DEFAULT FALSE,
  updated_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE serviceable_pincodes (
  pincode TEXT PRIMARY KEY CHECK (pincode ~ '^[0-9]{6}$'),
  city TEXT NOT NULL,
  state TEXT NOT NULL,
  is_serviceable BOOLEAN NOT NULL DEFAULT TRUE,
  cod_available BOOLEAN NOT NULL DEFAULT TRUE,
  eta_min_days INTEGER NOT NULL DEFAULT 2 CHECK (eta_min_days >= 0),
  eta_max_days INTEGER NOT NULL DEFAULT 4 CHECK (eta_max_days >= eta_min_days),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE settings (
  key TEXT PRIMARY KEY,
  value_json JSONB NOT NULL,
  is_configured BOOLEAN NOT NULL DEFAULT FALSE,
  is_public_safe BOOLEAN NOT NULL DEFAULT FALSE,
  description TEXT,
  updated_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE notifications (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  category TEXT NOT NULL CHECK (category IN ('low_stock', 'order', 'return', 'seller', 'system')),
  title TEXT NOT NULL,
  message TEXT NOT NULL,
  entity_type TEXT,
  entity_id TEXT,
  dedupe_key TEXT UNIQUE,
  channel TEXT NOT NULL DEFAULT 'in_app' CHECK (channel IN ('in_app', 'email_outbox', 'whatsapp_outbox')),
  delivery_status TEXT NOT NULL DEFAULT 'unread' CHECK (delivery_status IN ('unread', 'read', 'queued_demo')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE audit_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  actor_id UUID REFERENCES profiles(id) ON DELETE SET NULL,
  action TEXT NOT NULL,
  entity_type TEXT NOT NULL,
  entity_id TEXT,
  reason TEXT,
  changes_redacted JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE import_jobs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  filename TEXT NOT NULL,
  total_rows INTEGER NOT NULL CHECK (total_rows >= 0),
  valid_rows INTEGER NOT NULL DEFAULT 0 CHECK (valid_rows >= 0),
  error_rows INTEGER NOT NULL DEFAULT 0 CHECK (error_rows >= 0),
  status TEXT NOT NULL DEFAULT 'previewed' CHECK (status IN ('previewed', 'committed', 'failed')),
  errors_json JSONB NOT NULL DEFAULT '[]'::jsonb,
  created_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ============================================================================
-- SECTION 12: REMAINING CONSTRAINTS & INDEXES
-- ============================================================================
CREATE INDEX idx_profiles_email_lower ON profiles (LOWER(email));
CREATE INDEX idx_user_roles_active ON user_roles (user_id) WHERE is_active = TRUE;
CREATE INDEX idx_categories_parent ON categories (parent_id);
CREATE INDEX idx_products_status_dept ON products (listing_status, department, product_type_id);
CREATE INDEX idx_products_brand ON products (brand_id);
CREATE INDEX idx_products_seller ON products (seller_id) WHERE seller_id IS NOT NULL;
CREATE INDEX idx_variants_product ON variants (product_id) WHERE is_active = TRUE;
CREATE INDEX idx_product_media_product ON product_media (product_id, sort_order);
CREATE INDEX idx_inventory_balances_variant ON inventory_balances (variant_id, location_id);
CREATE INDEX idx_inventory_movements_variant ON inventory_movements (variant_id, created_at DESC);
CREATE INDEX idx_reservations_active ON reservations (variant_id, status, expires_at);
CREATE INDEX idx_tax_rates_lookup ON tax_rates (tax_class_id, effective_from DESC) WHERE is_active = TRUE;
CREATE INDEX idx_orders_customer ON orders (customer_id, created_at DESC);
CREATE INDEX idx_orders_status ON orders (order_status, payment_status, created_at DESC);
CREATE INDEX idx_order_items_order ON order_items (order_id);
CREATE INDEX idx_order_items_seller ON order_items (seller_id) WHERE seller_id IS NOT NULL;
CREATE INDEX idx_commission_seller ON commission_entries (seller_id, created_at DESC);
CREATE INDEX idx_audit_logs_created ON audit_logs (created_at DESC);
CREATE INDEX idx_notifications_unread ON notifications (delivery_status, created_at DESC);

-- ============================================================================
-- SECTION 13: HELPER FUNCTIONS, TRIGGERS & TRANSACTIONAL RPCs
-- ============================================================================
CREATE OR REPLACE FUNCTION touch_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at := NOW();
  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_profiles_updated BEFORE UPDATE ON profiles FOR EACH ROW EXECUTE FUNCTION touch_updated_at();
CREATE TRIGGER trg_user_roles_updated BEFORE UPDATE ON user_roles FOR EACH ROW EXECUTE FUNCTION touch_updated_at();
CREATE TRIGGER trg_brands_updated BEFORE UPDATE ON brands FOR EACH ROW EXECUTE FUNCTION touch_updated_at();
CREATE TRIGGER trg_categories_updated BEFORE UPDATE ON categories FOR EACH ROW EXECUTE FUNCTION touch_updated_at();
CREATE TRIGGER trg_sellers_updated BEFORE UPDATE ON sellers FOR EACH ROW EXECUTE FUNCTION touch_updated_at();
CREATE TRIGGER trg_products_updated BEFORE UPDATE ON products FOR EACH ROW EXECUTE FUNCTION touch_updated_at();
CREATE TRIGGER trg_variants_updated BEFORE UPDATE ON variants FOR EACH ROW EXECUTE FUNCTION touch_updated_at();
CREATE TRIGGER trg_suppliers_updated BEFORE UPDATE ON suppliers FOR EACH ROW EXECUTE FUNCTION touch_updated_at();
CREATE TRIGGER trg_purchases_updated BEFORE UPDATE ON purchases FOR EACH ROW EXECUTE FUNCTION touch_updated_at();
CREATE TRIGGER trg_promotions_updated BEFORE UPDATE ON promotions FOR EACH ROW EXECUTE FUNCTION touch_updated_at();
CREATE TRIGGER trg_customers_updated BEFORE UPDATE ON customers FOR EACH ROW EXECUTE FUNCTION touch_updated_at();
CREATE TRIGGER trg_business_accounts_updated BEFORE UPDATE ON business_accounts FOR EACH ROW EXECUTE FUNCTION touch_updated_at();
CREATE TRIGGER trg_orders_updated BEFORE UPDATE ON orders FOR EACH ROW EXECUTE FUNCTION touch_updated_at();
CREATE TRIGGER trg_shipments_updated BEFORE UPDATE ON shipments FOR EACH ROW EXECUTE FUNCTION touch_updated_at();
CREATE TRIGGER trg_returns_updated BEFORE UPDATE ON returns FOR EACH ROW EXECUTE FUNCTION touch_updated_at();
CREATE TRIGGER trg_banners_updated BEFORE UPDATE ON banners FOR EACH ROW EXECUTE FUNCTION touch_updated_at();

-- Prevent category hierarchy cycles
CREATE OR REPLACE FUNCTION prevent_category_cycle()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
  v_cursor UUID := NEW.parent_id;
  v_depth INTEGER := 0;
BEGIN
  WHILE v_cursor IS NOT NULL LOOP
    IF v_cursor = NEW.id THEN
      RAISE EXCEPTION 'Category cycle detected for category %', NEW.id;
    END IF;
    SELECT parent_id INTO v_cursor FROM categories WHERE id = v_cursor;
    v_depth := v_depth + 1;
    IF v_depth > 25 THEN
      RAISE EXCEPTION 'Category nesting exceeds safe maximum depth';
    END IF;
  END LOOP;
  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_categories_no_cycle
  BEFORE INSERT OR UPDATE OF parent_id ON categories
  FOR EACH ROW EXECUTE FUNCTION prevent_category_cycle();

-- Prevent overlapping active B2B price tiers for same product/variant and quantity range
CREATE OR REPLACE FUNCTION prevent_price_tier_overlap()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  IF NEW.is_active = TRUE AND EXISTS (
    SELECT 1
    FROM price_tiers pt
    WHERE pt.id <> COALESCE(NEW.id, '00000000-0000-0000-0000-000000000000'::uuid)
      AND pt.is_active = TRUE
      AND pt.product_id = NEW.product_id
      AND pt.variant_id IS NOT DISTINCT FROM NEW.variant_id
      AND COALESCE(pt.max_qty, 2147483647) >= NEW.min_qty
      AND COALESCE(NEW.max_qty, 2147483647) >= pt.min_qty
      AND COALESCE(pt.effective_to, 'infinity'::timestamptz) > NEW.effective_from
      AND COALESCE(NEW.effective_to, 'infinity'::timestamptz) > pt.effective_from
  ) THEN
    RAISE EXCEPTION 'Overlapping active B2B price tier detected';
  END IF;
  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_price_tiers_no_overlap
  BEFORE INSERT OR UPDATE ON price_tiers
  FOR EACH ROW EXECUTE FUNCTION prevent_price_tier_overlap();

-- Enforce append-only immutability on audit_logs and inventory_movements
CREATE OR REPLACE FUNCTION prevent_immutable_ledger_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  RAISE EXCEPTION '% is an append-only immutable ledger and cannot be modified or deleted', TG_TABLE_NAME;
END;
$$;

CREATE TRIGGER trg_audit_logs_immutable
  BEFORE UPDATE OR DELETE ON audit_logs
  FOR EACH ROW EXECUTE FUNCTION prevent_immutable_ledger_mutation();

CREATE TRIGGER trg_inventory_movements_immutable
  BEFORE UPDATE OR DELETE ON inventory_movements
  FOR EACH ROW EXECUTE FUNCTION prevent_immutable_ledger_mutation();

-- Prevent removing/deactivating the last active owner
CREATE OR REPLACE FUNCTION prevent_last_owner_removal()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
  v_owner_role_id UUID;
  v_remaining_owners INTEGER;
BEGIN
  SELECT id INTO v_owner_role_id FROM roles WHERE code = 'owner';
  IF OLD.role_id = v_owner_role_id AND OLD.is_active = TRUE THEN
    IF TG_OP = 'DELETE' OR (TG_OP = 'UPDATE' AND (NEW.is_active = FALSE OR NEW.role_id <> v_owner_role_id)) THEN
      SELECT COUNT(*) INTO v_remaining_owners
      FROM user_roles ur
      JOIN profiles p ON p.id = ur.user_id
      WHERE ur.role_id = v_owner_role_id
        AND ur.is_active = TRUE
        AND p.is_active = TRUE
        AND ur.id <> OLD.id;
      IF v_remaining_owners = 0 THEN
        RAISE EXCEPTION 'Cannot remove or deactivate the last active owner';
      END IF;
    END IF;
  END IF;
  RETURN COALESCE(NEW, OLD);
END;
$$;

CREATE TRIGGER trg_protect_last_owner
  BEFORE UPDATE OR DELETE ON user_roles
  FOR EACH ROW EXECUTE FUNCTION prevent_last_owner_removal();

-- Prevent refunds exceeding captured/collected payment amount
CREATE OR REPLACE FUNCTION prevent_refund_over_captured()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
  v_payment RECORD;
  v_existing_refunds BIGINT;
BEGIN
  SELECT id, amount_paise, status INTO v_payment
  FROM payment_records WHERE id = NEW.payment_id FOR UPDATE;

  IF NOT FOUND OR v_payment.status NOT IN ('captured', 'cod_collected', 'refunded') THEN
    RAISE EXCEPTION 'Payment % is not eligible for refund', NEW.payment_id;
  END IF;

  SELECT COALESCE(SUM(amount_paise), 0) INTO v_existing_refunds
  FROM refunds
  WHERE payment_id = NEW.payment_id
    AND status IN ('pending', 'recorded')
    AND id <> COALESCE(NEW.id, '00000000-0000-0000-0000-000000000000'::uuid);

  IF (v_existing_refunds + NEW.amount_paise) > v_payment.amount_paise THEN
    RAISE EXCEPTION 'Refund total (% paise) exceeds recorded payment amount (% paise)',
      (v_existing_refunds + NEW.amount_paise), v_payment.amount_paise;
  END IF;
  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_refund_cap
  BEFORE INSERT OR UPDATE ON refunds
  FOR EACH ROW EXECUTE FUNCTION prevent_refund_over_captured();

-- Auth & RBAC Helper Functions (SECURITY DEFINER with fixed search_path)
CREATE OR REPLACE FUNCTION app_current_user_id()
RETURNS UUID
LANGUAGE sql
STABLE
AS $$
  SELECT auth.uid();
$$;

CREATE OR REPLACE FUNCTION app_is_mfa_verified()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
AS $$
  SELECT COALESCE((auth.jwt() ->> 'aal') = 'aal2', FALSE);
$$;

CREATE OR REPLACE FUNCTION app_has_role(p_role_code TEXT)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.user_roles ur
    JOIN public.roles r ON r.id = ur.role_id
    JOIN public.profiles p ON p.id = ur.user_id
    WHERE ur.user_id = auth.uid()
      AND ur.is_active = TRUE
      AND p.is_active = TRUE
      AND r.code = p_role_code
  );
$$;

CREATE OR REPLACE FUNCTION app_has_permission(p_perm_code TEXT)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.user_roles ur
    JOIN public.roles r ON r.id = ur.role_id
    JOIN public.profiles p ON p.id = ur.user_id
    LEFT JOIN public.role_permissions rp ON rp.role_id = r.id
    LEFT JOIN public.permissions perm ON perm.id = rp.permission_id
    WHERE ur.user_id = auth.uid()
      AND ur.is_active = TRUE
      AND p.is_active = TRUE
      AND (r.code = 'owner' OR perm.code = p_perm_code)
  );
$$;

CREATE OR REPLACE FUNCTION app_require_admin_perm(p_perm_code TEXT, p_require_mfa BOOLEAN DEFAULT TRUE)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_uid UUID := auth.uid();
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;
  IF NOT public.app_has_permission(p_perm_code) THEN
    RAISE EXCEPTION 'Forbidden: missing permission %', p_perm_code;
  END IF;
  IF p_require_mfa AND NOT public.app_is_mfa_verified() THEN
    RAISE EXCEPTION 'MFA verification (aal2) required for this operation';
  END IF;
  RETURN v_uid;
END;
$$;

CREATE OR REPLACE FUNCTION admin_get_my_access()
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_profile RECORD;
  v_roles TEXT[];
  v_perms TEXT[];
BEGIN
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('authenticated', FALSE);
  END IF;

  SELECT id, email, full_name, is_active, preferred_theme, preferred_locale
  INTO v_profile
  FROM public.profiles
  WHERE id = v_uid;

  SELECT COALESCE(array_agg(DISTINCT r.code), '{}'::text[])
  INTO v_roles
  FROM public.user_roles ur
  JOIN public.roles r ON r.id = ur.role_id
  WHERE ur.user_id = v_uid AND ur.is_active = TRUE;

  SELECT COALESCE(array_agg(DISTINCT perm.code), '{}'::text[])
  INTO v_perms
  FROM public.user_roles ur
  JOIN public.roles r ON r.id = ur.role_id
  LEFT JOIN public.role_permissions rp ON rp.role_id = r.id
  LEFT JOIN public.permissions perm ON perm.id = rp.permission_id
  WHERE ur.user_id = v_uid AND ur.is_active = TRUE AND perm.code IS NOT NULL;

  RETURN jsonb_build_object(
    'authenticated', TRUE,
    'user_id', v_uid,
    'profile', to_jsonb(v_profile),
    'roles', to_jsonb(v_roles),
    'permissions', to_jsonb(v_perms),
    'aal', COALESCE(auth.jwt() ->> 'aal', 'aal1'),
    'mfa_verified', public.app_is_mfa_verified()
  );
END;
$$;

-- Transactional Admin RPCs
CREATE OR REPLACE FUNCTION admin_assign_user_role(
  p_target_user_id UUID,
  p_role_code TEXT,
  p_active BOOLEAN,
  p_reason TEXT
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_actor UUID := public.app_require_admin_perm('governance:manage', TRUE);
  v_role_id UUID;
  v_assignment_id UUID;
BEGIN
  SELECT id INTO v_role_id FROM public.roles WHERE code = p_role_code;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Unknown role code: %', p_role_code;
  END IF;

  INSERT INTO public.user_roles (user_id, role_id, assigned_by, is_active)
  VALUES (p_target_user_id, v_role_id, v_actor, p_active)
  ON CONFLICT (user_id, role_id)
  DO UPDATE SET is_active = EXCLUDED.is_active, assigned_by = v_actor, updated_at = NOW()
  RETURNING id INTO v_assignment_id;

  INSERT INTO public.audit_logs (actor_id, action, entity_type, entity_id, reason, changes_redacted)
  VALUES (
    v_actor,
    'role_assignment_changed',
    'user_roles',
    v_assignment_id::text,
    COALESCE(NULLIF(trim(p_reason), ''), 'Admin governance update'),
    jsonb_build_object('target_user_id', p_target_user_id, 'role_code', p_role_code, 'is_active', p_active)
  );

  RETURN v_assignment_id;
END;
$$;

CREATE OR REPLACE FUNCTION admin_adjust_stock(
  p_variant_id UUID,
  p_location_id UUID,
  p_qty_delta INTEGER,
  p_reason TEXT,
  p_idempotency_key TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_actor UUID := public.app_require_admin_perm('inventory:write', TRUE);
  v_balance RECORD;
  v_mov_id UUID;
BEGIN
  IF p_qty_delta = 0 THEN
    RAISE EXCEPTION 'Stock adjustment delta cannot be zero';
  END IF;
  IF NULLIF(trim(COALESCE(p_reason, '')), '') IS NULL THEN
    RAISE EXCEPTION 'Stock adjustment reason is required';
  END IF;

  IF p_idempotency_key IS NOT NULL THEN
    SELECT id INTO v_mov_id FROM public.inventory_movements WHERE idempotency_key = p_idempotency_key;
    IF FOUND THEN
      RETURN v_mov_id;
    END IF;
  END IF;

  INSERT INTO public.inventory_balances (variant_id, location_id, on_hand_qty, reserved_qty)
  VALUES (p_variant_id, p_location_id, 0, 0)
  ON CONFLICT (variant_id, location_id) DO NOTHING;

  SELECT id, on_hand_qty, reserved_qty
  INTO v_balance
  FROM public.inventory_balances
  WHERE variant_id = p_variant_id AND location_id = p_location_id
  FOR UPDATE;

  IF (v_balance.on_hand_qty + p_qty_delta) < v_balance.reserved_qty THEN
    RAISE EXCEPTION 'Adjustment would drop on-hand stock below reserved quantity (% reserved)', v_balance.reserved_qty;
  END IF;

  UPDATE public.inventory_balances
  SET on_hand_qty = on_hand_qty + p_qty_delta, updated_at = NOW()
  WHERE id = v_balance.id;

  INSERT INTO public.inventory_movements (
    variant_id, location_id, movement_type, qty_delta, reference_type, idempotency_key, reason, actor_id
  )
  VALUES (
    p_variant_id, p_location_id, 'adjustment', p_qty_delta, 'admin_adjustment', p_idempotency_key, trim(p_reason), v_actor
  )
  RETURNING id INTO v_mov_id;

  INSERT INTO public.audit_logs (actor_id, action, entity_type, entity_id, reason, changes_redacted)
  VALUES (
    v_actor, 'inventory_adjusted', 'inventory_balances', v_balance.id::text, trim(p_reason),
    jsonb_build_object('variant_id', p_variant_id, 'location_id', p_location_id, 'qty_delta', p_qty_delta)
  );

  RETURN v_mov_id;
END;
$$;

CREATE OR REPLACE FUNCTION admin_transfer_stock(
  p_variant_id UUID,
  p_from_location_id UUID,
  p_to_location_id UUID,
  p_qty INTEGER,
  p_reason TEXT,
  p_idempotency_key TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_actor UUID := public.app_require_admin_perm('inventory:write', TRUE);
  v_first_loc UUID;
  v_second_loc UUID;
  v_from RECORD;
  v_out_id UUID;
BEGIN
  IF p_from_location_id = p_to_location_id THEN
    RAISE EXCEPTION 'Source and destination stock locations must differ';
  END IF;
  IF p_qty <= 0 THEN
    RAISE EXCEPTION 'Transfer quantity must be positive';
  END IF;
  IF NULLIF(trim(COALESCE(p_reason, '')), '') IS NULL THEN
    RAISE EXCEPTION 'Transfer reason is required';
  END IF;

  -- Deterministic lock ordering to avoid deadlocks
  v_first_loc := LEAST(p_from_location_id, p_to_location_id);
  v_second_loc := GREATEST(p_from_location_id, p_to_location_id);

  INSERT INTO public.inventory_balances (variant_id, location_id, on_hand_qty, reserved_qty)
  VALUES (p_variant_id, p_to_location_id, 0, 0)
  ON CONFLICT (variant_id, location_id) DO NOTHING;

  PERFORM 1 FROM public.inventory_balances WHERE variant_id = p_variant_id AND location_id = v_first_loc FOR UPDATE;
  PERFORM 1 FROM public.inventory_balances WHERE variant_id = p_variant_id AND location_id = v_second_loc FOR UPDATE;

  SELECT id, on_hand_qty, reserved_qty INTO v_from
  FROM public.inventory_balances
  WHERE variant_id = p_variant_id AND location_id = p_from_location_id;

  IF NOT FOUND OR (v_from.on_hand_qty - v_from.reserved_qty) < p_qty THEN
    RAISE EXCEPTION 'Insufficient available stock at source location';
  END IF;

  UPDATE public.inventory_balances SET on_hand_qty = on_hand_qty - p_qty, updated_at = NOW()
  WHERE variant_id = p_variant_id AND location_id = p_from_location_id;

  UPDATE public.inventory_balances SET on_hand_qty = on_hand_qty + p_qty, updated_at = NOW()
  WHERE variant_id = p_variant_id AND location_id = p_to_location_id;

  INSERT INTO public.inventory_movements (
    variant_id, location_id, movement_type, qty_delta, reference_type, idempotency_key, reason, actor_id
  )
  VALUES (
    p_variant_id, p_from_location_id, 'transfer_out', -p_qty, 'stock_transfer',
    CASE WHEN p_idempotency_key IS NOT NULL THEN p_idempotency_key || ':out' ELSE NULL END,
    trim(p_reason), v_actor
  )
  RETURNING id INTO v_out_id;

  INSERT INTO public.inventory_movements (
    variant_id, location_id, movement_type, qty_delta, reference_type, reference_id, idempotency_key, reason, actor_id
  )
  VALUES (
    p_variant_id, p_to_location_id, 'transfer_in', p_qty, 'stock_transfer', v_out_id::text,
    CASE WHEN p_idempotency_key IS NOT NULL THEN p_idempotency_key || ':in' ELSE NULL END,
    trim(p_reason), v_actor
  );

  RETURN v_out_id;
END;
$$;

CREATE OR REPLACE FUNCTION admin_receive_purchase(
  p_purchase_id UUID,
  p_items JSONB,
  p_notes TEXT DEFAULT NULL,
  p_idempotency_key TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_actor UUID := public.app_require_admin_perm('inventory:write', TRUE);
  v_po RECORD;
  v_receipt_id UUID;
  v_elem JSONB;
  v_variant_id UUID;
  v_receive_qty INTEGER;
  v_po_item RECORD;
  v_all_received BOOLEAN;
BEGIN
  IF p_idempotency_key IS NOT NULL THEN
    SELECT id INTO v_receipt_id FROM public.receipts WHERE idempotency_key = p_idempotency_key;
    IF FOUND THEN
      RETURN v_receipt_id;
    END IF;
  END IF;

  SELECT * INTO v_po FROM public.purchases WHERE id = p_purchase_id FOR UPDATE;
  IF NOT FOUND OR v_po.status IN ('received', 'cancelled') THEN
    RAISE EXCEPTION 'Purchase order % cannot receive items in status %', p_purchase_id, COALESCE(v_po.status, 'missing');
  END IF;

  INSERT INTO public.receipts (purchase_id, location_id, idempotency_key, notes, received_by)
  VALUES (p_purchase_id, v_po.location_id, p_idempotency_key, p_notes, v_actor)
  RETURNING id INTO v_receipt_id;

  FOR v_elem IN SELECT * FROM jsonb_array_elements(p_items)
  LOOP
    v_variant_id := (v_elem ->> 'variant_id')::uuid;
    v_receive_qty := (v_elem ->> 'qty')::integer;
    IF v_receive_qty <= 0 THEN
      RAISE EXCEPTION 'Receipt quantity must be positive';
    END IF;

    SELECT * INTO v_po_item
    FROM public.purchase_items
    WHERE purchase_id = p_purchase_id AND variant_id = v_variant_id
    FOR UPDATE;

    IF NOT FOUND OR (v_po_item.received_qty + v_receive_qty) > v_po_item.ordered_qty THEN
      RAISE EXCEPTION 'Receipt quantity exceeds ordered quantity for variant %', v_variant_id;
    END IF;

    UPDATE public.purchase_items
    SET received_qty = received_qty + v_receive_qty
    WHERE id = v_po_item.id;

    INSERT INTO public.inventory_balances (variant_id, location_id, on_hand_qty, reserved_qty, avg_cost_paise)
    VALUES (v_variant_id, v_po.location_id, 0, 0, v_po_item.unit_cost_paise)
    ON CONFLICT (variant_id, location_id) DO NOTHING;

    UPDATE public.inventory_balances
    SET on_hand_qty = on_hand_qty + v_receive_qty,
        avg_cost_paise = v_po_item.unit_cost_paise,
        updated_at = NOW()
    WHERE variant_id = v_variant_id AND location_id = v_po.location_id;

    INSERT INTO public.inventory_movements (
      variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, reference_id, reason, actor_id
    )
    VALUES (
      v_variant_id, v_po.location_id, 'purchase_receipt', v_receive_qty, v_po_item.unit_cost_paise,
      'receipt', v_receipt_id::text, 'PO ' || v_po.po_number || ' receipt', v_actor
    );
  END LOOP;

  SELECT NOT EXISTS (
    SELECT 1 FROM public.purchase_items WHERE purchase_id = p_purchase_id AND received_qty < ordered_qty
  ) INTO v_all_received;

  UPDATE public.purchases
  SET status = CASE WHEN v_all_received THEN 'received' ELSE 'partially_received' END,
      updated_at = NOW()
  WHERE id = p_purchase_id;

  RETURN v_receipt_id;
END;
$$;

CREATE OR REPLACE FUNCTION admin_transition_order(
  p_order_id UUID,
  p_new_order_status TEXT,
  p_note TEXT DEFAULT NULL
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_actor UUID := public.app_require_admin_perm('orders:write', TRUE);
  v_order RECORD;
BEGIN
  SELECT * INTO v_order FROM public.orders WHERE id = p_order_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Order % not found', p_order_id;
  END IF;

  IF v_order.order_status = 'cancelled' THEN
    RAISE EXCEPTION 'Cancelled order cannot transition to %', p_new_order_status;
  END IF;
  IF p_new_order_status = 'cancelled' AND v_order.order_status IN ('shipped', 'delivered', 'returned') THEN
    RAISE EXCEPTION 'Dispatched or delivered order cannot be cancelled directly; use returns workflow';
  END IF;

  UPDATE public.orders
  SET order_status = p_new_order_status, updated_at = NOW()
  WHERE id = p_order_id;

  INSERT INTO public.order_status_history (order_id, from_status, to_status, note, actor_id)
  VALUES (p_order_id, v_order.order_status, p_new_order_status, p_note, v_actor);

  INSERT INTO public.audit_logs (actor_id, action, entity_type, entity_id, reason, changes_redacted)
  VALUES (
    v_actor, 'order_status_transition', 'orders', p_order_id::text, p_note,
    jsonb_build_object('from_status', v_order.order_status, 'to_status', p_new_order_status)
  );
END;
$$;

CREATE OR REPLACE FUNCTION admin_record_refund(
  p_payment_id UUID,
  p_amount_paise BIGINT,
  p_reason TEXT,
  p_idempotency_key TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_actor UUID := public.app_require_admin_perm('orders:write', TRUE);
  v_payment RECORD;
  v_refund_id UUID;
BEGIN
  IF p_idempotency_key IS NOT NULL THEN
    SELECT id INTO v_refund_id FROM public.refunds WHERE idempotency_key = p_idempotency_key;
    IF FOUND THEN
      RETURN v_refund_id;
    END IF;
  END IF;

  SELECT * INTO v_payment FROM public.payment_records WHERE id = p_payment_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Payment record % not found', p_payment_id;
  END IF;

  INSERT INTO public.refunds (payment_id, order_id, amount_paise, reason, status, idempotency_key, created_by)
  VALUES (p_payment_id, v_payment.order_id, p_amount_paise, trim(p_reason), 'recorded', p_idempotency_key, v_actor)
  RETURNING id INTO v_refund_id;

  UPDATE public.orders
  SET payment_status = CASE
    WHEN (SELECT COALESCE(SUM(amount_paise), 0) FROM public.refunds WHERE order_id = v_payment.order_id AND status = 'recorded') >= v_payment.amount_paise
    THEN 'refunded' ELSE 'partially_refunded'
  END,
  updated_at = NOW()
  WHERE id = v_payment.order_id;

  INSERT INTO public.audit_logs (actor_id, action, entity_type, entity_id, reason, changes_redacted)
  VALUES (
    v_actor, 'refund_recorded', 'refunds', v_refund_id::text, trim(p_reason),
    jsonb_build_object('order_id', v_payment.order_id, 'amount_paise', p_amount_paise)
  );

  RETURN v_refund_id;
END;
$$;

CREATE OR REPLACE FUNCTION admin_process_return(
  p_return_id UUID,
  p_new_status TEXT,
  p_restock_location_id UUID DEFAULT NULL,
  p_decision_reason TEXT DEFAULT NULL
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_actor UUID := public.app_require_admin_perm('orders:write', TRUE);
  v_ret RECORD;
  v_item RECORD;
BEGIN
  SELECT * INTO v_ret FROM public.returns WHERE id = p_return_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Return % not found', p_return_id;
  END IF;

  IF p_new_status = 'inspected_pass' AND v_ret.status NOT IN ('received', 'approved') THEN
    RAISE EXCEPTION 'Return must be received before inspection pass';
  END IF;

  IF p_new_status = 'inspected_pass' AND p_restock_location_id IS NOT NULL THEN
    FOR v_item IN
      SELECT ri.id, ri.qty, ri.restock_qty, oi.variant_id
      FROM public.return_items ri
      JOIN public.order_items oi ON oi.id = ri.order_item_id
      WHERE ri.return_id = p_return_id AND ri.restock_qty = 0
      FOR UPDATE
    LOOP
      UPDATE public.return_items
      SET inspection_outcome = 'pass_restock', restock_qty = v_item.qty
      WHERE id = v_item.id;

      INSERT INTO public.inventory_balances (variant_id, location_id, on_hand_qty, reserved_qty)
      VALUES (v_item.variant_id, p_restock_location_id, 0, 0)
      ON CONFLICT (variant_id, location_id) DO NOTHING;

      UPDATE public.inventory_balances
      SET on_hand_qty = on_hand_qty + v_item.qty, updated_at = NOW()
      WHERE variant_id = v_item.variant_id AND location_id = p_restock_location_id;

      INSERT INTO public.inventory_movements (
        variant_id, location_id, movement_type, qty_delta, reference_type, reference_id, reason, actor_id
      )
      VALUES (
        v_item.variant_id, p_restock_location_id, 'return_restock', v_item.qty,
        'return', p_return_id::text, COALESCE(p_decision_reason, 'Return inspection passed'), v_actor
      );
    END LOOP;
  END IF;

  UPDATE public.returns
  SET status = p_new_status,
      decision_reason = COALESCE(p_decision_reason, decision_reason),
      reviewed_by = v_actor,
      updated_at = NOW()
  WHERE id = p_return_id;

  INSERT INTO public.audit_logs (actor_id, action, entity_type, entity_id, reason, changes_redacted)
  VALUES (
    v_actor, 'return_processed', 'returns', p_return_id::text, p_decision_reason,
    jsonb_build_object('from_status', v_ret.status, 'to_status', p_new_status)
  );
END;
$$;

CREATE OR REPLACE FUNCTION admin_upsert_product_bundle(p_payload JSONB)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_actor UUID := public.app_require_admin_perm('catalogue:write', TRUE);
  v_product_id UUID := NULLIF(p_payload ->> 'id', '')::uuid;
  v_var JSONB;
  v_cat_id UUID;
  v_act_id UUID;
BEGIN
  IF v_product_id IS NULL THEN
    INSERT INTO public.products (
      slug, title, subtitle, description, brand_id, product_type_id, department,
      ownership_mode, seller_id, tax_class_id, size_chart_id, material, style_code,
      gender_target, listing_status, seo_title, seo_description, is_demo_data, created_by
    )
    VALUES (
      p_payload ->> 'slug',
      p_payload ->> 'title',
      p_payload ->> 'subtitle',
      p_payload ->> 'description',
      (p_payload ->> 'brand_id')::uuid,
      (p_payload ->> 'product_type_id')::uuid,
      p_payload ->> 'department',
      COALESCE(p_payload ->> 'ownership_mode', 'retailer_owned'),
      NULLIF(p_payload ->> 'seller_id', '')::uuid,
      NULLIF(p_payload ->> 'tax_class_id', '')::uuid,
      NULLIF(p_payload ->> 'size_chart_id', '')::uuid,
      p_payload ->> 'material',
      p_payload ->> 'style_code',
      COALESCE(p_payload ->> 'gender_target', 'unisex'),
      COALESCE(p_payload ->> 'listing_status', 'draft'),
      p_payload ->> 'seo_title',
      p_payload ->> 'seo_description',
      COALESCE((p_payload ->> 'is_demo_data')::boolean, TRUE),
      v_actor
    )
    RETURNING id INTO v_product_id;
  ELSE
    UPDATE public.products
    SET slug = p_payload ->> 'slug',
        title = p_payload ->> 'title',
        subtitle = p_payload ->> 'subtitle',
        description = p_payload ->> 'description',
        brand_id = (p_payload ->> 'brand_id')::uuid,
        product_type_id = (p_payload ->> 'product_type_id')::uuid,
        department = p_payload ->> 'department',
        ownership_mode = COALESCE(p_payload ->> 'ownership_mode', ownership_mode),
        seller_id = NULLIF(p_payload ->> 'seller_id', '')::uuid,
        tax_class_id = NULLIF(p_payload ->> 'tax_class_id', '')::uuid,
        size_chart_id = NULLIF(p_payload ->> 'size_chart_id', '')::uuid,
        material = p_payload ->> 'material',
        style_code = p_payload ->> 'style_code',
        gender_target = COALESCE(p_payload ->> 'gender_target', gender_target),
        listing_status = COALESCE(p_payload ->> 'listing_status', listing_status),
        seo_title = p_payload ->> 'seo_title',
        seo_description = p_payload ->> 'seo_description'
    WHERE id = v_product_id;
  END IF;

  IF p_payload ? 'category_ids' THEN
    DELETE FROM public.product_categories WHERE product_id = v_product_id;
    FOR v_cat_id IN SELECT (value #>> '{}')::uuid FROM jsonb_array_elements(p_payload -> 'category_ids')
    LOOP
      INSERT INTO public.product_categories (product_id, category_id) VALUES (v_product_id, v_cat_id) ON CONFLICT DO NOTHING;
    END LOOP;
  END IF;

  IF p_payload ? 'activity_ids' THEN
    DELETE FROM public.product_activities WHERE product_id = v_product_id;
    FOR v_act_id IN SELECT (value #>> '{}')::uuid FROM jsonb_array_elements(p_payload -> 'activity_ids')
    LOOP
      INSERT INTO public.product_activities (product_id, activity_id) VALUES (v_product_id, v_act_id) ON CONFLICT DO NOTHING;
    END LOOP;
  END IF;

  IF p_payload ? 'variants' THEN
    FOR v_var IN SELECT * FROM jsonb_array_elements(p_payload -> 'variants')
    LOOP
      INSERT INTO public.variants (
        id, product_id, sku, barcode, canonical_option_key, size_label, size_system,
        color_name, color_hex, mrp_paise, selling_price_paise, cost_paise, is_active
      )
      VALUES (
        COALESCE(NULLIF(v_var ->> 'id', '')::uuid, gen_random_uuid()),
        v_product_id,
        v_var ->> 'sku',
        NULLIF(v_var ->> 'barcode', ''),
        v_var ->> 'canonical_option_key',
        NULLIF(v_var ->> 'size_label', ''),
        NULLIF(v_var ->> 'size_system', ''),
        COALESCE(v_var ->> 'color_name', 'Default'),
        COALESCE(v_var ->> 'color_hex', '#161616'),
        (v_var ->> 'mrp_paise')::bigint,
        (v_var ->> 'selling_price_paise')::bigint,
        NULLIF(v_var ->> 'cost_paise', '')::bigint,
        COALESCE((v_var ->> 'is_active')::boolean, TRUE)
      )
      ON CONFLICT (id) DO UPDATE SET
        sku = EXCLUDED.sku,
        barcode = EXCLUDED.barcode,
        canonical_option_key = EXCLUDED.canonical_option_key,
        size_label = EXCLUDED.size_label,
        size_system = EXCLUDED.size_system,
        color_name = EXCLUDED.color_name,
        color_hex = EXCLUDED.color_hex,
        mrp_paise = EXCLUDED.mrp_paise,
        selling_price_paise = EXCLUDED.selling_price_paise,
        cost_paise = EXCLUDED.cost_paise,
        is_active = EXCLUDED.is_active;
    END LOOP;
  END IF;

  INSERT INTO public.audit_logs (actor_id, action, entity_type, entity_id, reason, changes_redacted)
  VALUES (v_actor, 'product_bundle_upserted', 'products', v_product_id::text, 'Admin catalogue save', jsonb_build_object('slug', p_payload ->> 'slug'));

  RETURN v_product_id;
END;
$$;

CREATE OR REPLACE FUNCTION admin_commit_import_batch(p_filename TEXT, p_rows JSONB)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_actor UUID := public.app_require_admin_perm('catalogue:write', TRUE);
  v_row_count INTEGER := jsonb_array_length(p_rows);
  v_job_id UUID;
  v_row JSONB;
BEGIN
  IF v_row_count IS NULL OR v_row_count = 0 OR v_row_count > 200 THEN
    RAISE EXCEPTION 'Import batch must contain between 1 and 200 rows';
  END IF;

  FOR v_row IN SELECT * FROM jsonb_array_elements(p_rows)
  LOOP
    PERFORM public.admin_upsert_product_bundle(v_row);
  END LOOP;

  INSERT INTO public.import_jobs (filename, total_rows, valid_rows, error_rows, status, created_by)
  VALUES (p_filename, v_row_count, v_row_count, 0, 'committed', v_actor)
  RETURNING id INTO v_job_id;

  INSERT INTO public.audit_logs (actor_id, action, entity_type, entity_id, reason, changes_redacted)
  VALUES (v_actor, 'catalogue_import_committed', 'import_jobs', v_job_id::text, p_filename, jsonb_build_object('rows', v_row_count));

  RETURN v_job_id;
END;
$$;

CREATE OR REPLACE FUNCTION admin_create_demo_order(p_payload JSONB)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_actor UUID := public.app_require_admin_perm('orders:write', TRUE);
  v_idemp TEXT := NULLIF(p_payload ->> 'idempotency_key', '');
  v_order_id UUID;
  v_gst_ok BOOLEAN;
  v_ship_ok BOOLEAN;
  v_location_id UUID := (p_payload ->> 'location_id')::uuid;
  v_customer_id UUID := NULLIF(p_payload ->> 'customer_id', '')::uuid;
  v_item JSONB;
  v_variant RECORD;
  v_bal RECORD;
  v_qty INTEGER;
  v_subtotal BIGINT := 0;
  v_tax_total BIGINT := 0;
  v_shipping BIGINT := COALESCE((p_payload ->> 'shipping_paise')::bigint, 0);
  v_discount BIGINT := COALESCE((p_payload ->> 'discount_paise')::bigint, 0);
  v_rate_bps INTEGER := COALESCE((p_payload ->> 'tax_rate_bps')::integer, 0);
  v_is_intra BOOLEAN := COALESCE((p_payload ->> 'is_intra_state')::boolean, TRUE);
  v_line_total BIGINT;
  v_taxable BIGINT;
  v_line_tax BIGINT;
  v_cgst BIGINT;
  v_sgst BIGINT;
  v_igst BIGINT;
  v_order_number TEXT;
  v_inv_number TEXT;
  v_inv_id UUID;
  v_oi_id UUID;
BEGIN
  IF v_idemp IS NOT NULL THEN
    SELECT id INTO v_order_id FROM public.orders WHERE idempotency_key = v_idemp;
    IF FOUND THEN
      RETURN v_order_id;
    END IF;
  END IF;

  SELECT is_configured INTO v_gst_ok FROM public.settings WHERE key = 'gst_config';
  SELECT is_configured INTO v_ship_ok FROM public.settings WHERE key = 'shipping_config';
  IF NOT COALESCE(v_gst_ok, FALSE) OR NOT COALESCE(v_ship_ok, FALSE) THEN
    RAISE EXCEPTION 'Cannot create order: gst_config and shipping_config must be confirmed in Admin Settings first';
  END IF;

  v_order_number := 'SKN-DEMO-' || to_char(NOW(), 'YYYY') || '-' || LPAD((floor(random() * 90000) + 10000)::text, 5, '0');

  INSERT INTO public.orders (
    order_number, idempotency_key, customer_id, channel, pricing_mode,
    order_status, payment_status, fulfilment_status, place_of_supply_state, is_intra_state,
    tax_inclusive, subtotal_paise, discount_paise, shipping_paise, tax_paise, total_paise,
    is_demo_order, notes, created_by
  )
  VALUES (
    v_order_number, v_idemp, v_customer_id,
    COALESCE(p_payload ->> 'channel', 'manual_admin'),
    COALESCE(p_payload ->> 'pricing_mode', 'retail'),
    'confirmed',
    COALESCE(p_payload ->> 'payment_status', 'cod_pending'),
    'unfulfilled',
    p_payload ->> 'place_of_supply_state',
    v_is_intra,
    TRUE, 0, v_discount, v_shipping, 0, 0,
    TRUE, p_payload ->> 'notes', v_actor
  )
  RETURNING id INTO v_order_id;

  INSERT INTO public.order_addresses (order_id, address_type, recipient_name, phone, line1, city, state, pincode)
  VALUES (
    v_order_id, 'shipping',
    p_payload -> 'shipping_address' ->> 'recipient_name',
    p_payload -> 'shipping_address' ->> 'phone',
    p_payload -> 'shipping_address' ->> 'line1',
    p_payload -> 'shipping_address' ->> 'city',
    p_payload -> 'shipping_address' ->> 'state',
    p_payload -> 'shipping_address' ->> 'pincode'
  );

  FOR v_item IN
    SELECT value FROM jsonb_array_elements(p_payload -> 'items') ORDER BY value ->> 'variant_id'
  LOOP
    v_qty := (v_item ->> 'qty')::integer;
    IF v_qty <= 0 THEN
      RAISE EXCEPTION 'Order item quantity must be positive';
    END IF;

    SELECT v.*, p.title AS product_title, p.seller_id, COALESCE(tc.hsn_code, '6404') AS hsn_code
    INTO v_variant
    FROM public.variants v
    JOIN public.products p ON p.id = v.product_id
    LEFT JOIN public.tax_classes tc ON tc.id = p.tax_class_id
    WHERE v.id = (v_item ->> 'variant_id')::uuid AND v.is_active = TRUE;

    IF NOT FOUND THEN
      RAISE EXCEPTION 'Variant % not found or inactive', v_item ->> 'variant_id';
    END IF;

    SELECT id, on_hand_qty, reserved_qty, avg_cost_paise
    INTO v_bal
    FROM public.inventory_balances
    WHERE variant_id = v_variant.id AND location_id = v_location_id
    FOR UPDATE;

    IF NOT FOUND OR (v_bal.on_hand_qty - v_bal.reserved_qty) < v_qty THEN
      RAISE EXCEPTION 'Insufficient available stock for SKU %', v_variant.sku;
    END IF;

    UPDATE public.inventory_balances
    SET on_hand_qty = on_hand_qty - v_qty, updated_at = NOW()
    WHERE id = v_bal.id;

    INSERT INTO public.inventory_movements (
      variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, reference_id, reason, actor_id
    )
    VALUES (
      v_variant.id, v_location_id, 'sale', -v_qty, COALESCE(v_bal.avg_cost_paise, v_variant.cost_paise),
      'order', v_order_id::text, 'Demo order ' || v_order_number, v_actor
    );

    v_line_total := v_variant.selling_price_paise * v_qty;
    v_taxable := ROUND((v_line_total::numeric * 10000) / (10000 + v_rate_bps))::bigint;
    v_line_tax := v_line_total - v_taxable;
    IF v_is_intra THEN
      v_sgst := v_line_tax / 2;
      v_cgst := v_line_tax - v_sgst;
      v_igst := 0;
    ELSE
      v_cgst := 0;
      v_sgst := 0;
      v_igst := v_line_tax;
    END IF;

    INSERT INTO public.order_items (
      order_id, product_id, variant_id, seller_id, sku_snapshot, product_title_snapshot,
      variant_label_snapshot, hsn_snapshot, qty, mrp_paise, unit_price_paise, discount_paise,
      cost_basis_paise, taxable_paise, tax_rate_bps, cgst_paise, sgst_paise, igst_paise, line_total_paise
    )
    VALUES (
      v_order_id, v_variant.product_id, v_variant.id, v_variant.seller_id, v_variant.sku, v_variant.product_title,
      COALESCE(v_variant.size_label || ' / ', '') || v_variant.color_name, v_variant.hsn_code,
      v_qty, v_variant.mrp_paise, v_variant.selling_price_paise, 0,
      COALESCE(v_bal.avg_cost_paise, v_variant.cost_paise), v_taxable, v_rate_bps,
      v_cgst, v_sgst, v_igst, v_line_total
    )
    RETURNING id INTO v_oi_id;

    v_subtotal := v_subtotal + v_line_total;
    v_tax_total := v_tax_total + v_line_tax;
  END LOOP;

  UPDATE public.orders
  SET subtotal_paise = v_subtotal,
      tax_paise = v_tax_total,
      total_paise = GREATEST(0, v_subtotal - v_discount + v_shipping)
  WHERE id = v_order_id;

  INSERT INTO public.payment_records (order_id, method, amount_paise, status, is_demo, recorded_by)
  VALUES (
    v_order_id,
    COALESCE(p_payload ->> 'payment_method', 'cod'),
    GREATEST(0, v_subtotal - v_discount + v_shipping),
    COALESCE(p_payload ->> 'payment_status', 'cod_pending'),
    TRUE,
    v_actor
  );

  v_inv_number := 'INV-DEMO-' || to_char(NOW(), 'YYYY') || '-' || nextval('public.demo_invoice_seq')::text;
  INSERT INTO public.invoices (
    invoice_number, order_id, issuer_name, place_of_supply_state, subtotal_paise, tax_paise, total_paise, is_demo_invoice
  )
  VALUES (
    v_inv_number, v_order_id, 'SEEKIN (DEMO Platform)', p_payload ->> 'place_of_supply_state',
    v_subtotal - v_tax_total, v_tax_total, GREATEST(0, v_subtotal - v_discount + v_shipping), TRUE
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
  WHERE oi.order_id = v_order_id;

  INSERT INTO public.order_status_history (order_id, from_status, to_status, note, actor_id)
  VALUES (v_order_id, NULL, 'confirmed', 'Created via Admin Demo Order RPC', v_actor);

  INSERT INTO public.audit_logs (actor_id, action, entity_type, entity_id, reason, changes_redacted)
  VALUES (v_actor, 'demo_order_created', 'orders', v_order_id::text, v_order_number, jsonb_build_object('total_paise', GREATEST(0, v_subtotal - v_discount + v_shipping)));

  RETURN v_order_id;
END;
$$;

-- ============================================================================
-- SECTION 14: GRANTS & ROW LEVEL SECURITY (DENY BY DEFAULT)
-- ============================================================================
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA public FROM PUBLIC;

GRANT USAGE ON SCHEMA public TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO authenticated;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO authenticated;

-- Least-privilege execution grants: authenticated only (subject to internal perm + MFA checks)
GRANT EXECUTE ON FUNCTION public.app_current_user_id() TO authenticated;
GRANT EXECUTE ON FUNCTION public.app_is_mfa_verified() TO authenticated;
GRANT EXECUTE ON FUNCTION public.app_has_role(TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.app_has_permission(TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_get_my_access() TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_assign_user_role(UUID, TEXT, BOOLEAN, TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_adjust_stock(UUID, UUID, INTEGER, TEXT, TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_transfer_stock(UUID, UUID, UUID, INTEGER, TEXT, TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_receive_purchase(UUID, JSONB, TEXT, TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_transition_order(UUID, TEXT, TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_record_refund(UUID, BIGINT, TEXT, TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_process_return(UUID, TEXT, UUID, TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_upsert_product_bundle(JSONB) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_commit_import_batch(TEXT, JSONB) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_create_demo_order(JSONB) TO authenticated;

-- Enable RLS on EVERY exposed application table (anon gets zero policies -> denied by default)
ALTER TABLE schema_versions ENABLE ROW LEVEL SECURITY;
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE roles ENABLE ROW LEVEL SECURITY;
ALTER TABLE permissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE role_permissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_roles ENABLE ROW LEVEL SECURITY;
ALTER TABLE brands ENABLE ROW LEVEL SECURITY;
ALTER TABLE categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE product_types ENABLE ROW LEVEL SECURITY;
ALTER TABLE activities ENABLE ROW LEVEL SECURITY;
ALTER TABLE size_charts ENABLE ROW LEVEL SECURITY;
ALTER TABLE option_types ENABLE ROW LEVEL SECURITY;
ALTER TABLE option_values ENABLE ROW LEVEL SECURITY;
ALTER TABLE tax_classes ENABLE ROW LEVEL SECURITY;
ALTER TABLE sellers ENABLE ROW LEVEL SECURITY;
ALTER TABLE products ENABLE ROW LEVEL SECURITY;
ALTER TABLE product_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE product_activities ENABLE ROW LEVEL SECURITY;
ALTER TABLE variants ENABLE ROW LEVEL SECURITY;
ALTER TABLE variant_options ENABLE ROW LEVEL SECURITY;
ALTER TABLE product_media ENABLE ROW LEVEL SECURITY;
ALTER TABLE suppliers ENABLE ROW LEVEL SECURITY;
ALTER TABLE variant_suppliers ENABLE ROW LEVEL SECURITY;
ALTER TABLE stock_locations ENABLE ROW LEVEL SECURITY;
ALTER TABLE purchases ENABLE ROW LEVEL SECURITY;
ALTER TABLE purchase_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE receipts ENABLE ROW LEVEL SECURITY;
ALTER TABLE seller_applications ENABLE ROW LEVEL SECURITY;
ALTER TABLE listing_approvals ENABLE ROW LEVEL SECURITY;
ALTER TABLE seller_disputes ENABLE ROW LEVEL SECURITY;
ALTER TABLE inventory_balances ENABLE ROW LEVEL SECURITY;
ALTER TABLE inventory_movements ENABLE ROW LEVEL SECURITY;
ALTER TABLE reservations ENABLE ROW LEVEL SECURITY;
ALTER TABLE price_tiers ENABLE ROW LEVEL SECURITY;
ALTER TABLE tax_rates ENABLE ROW LEVEL SECURITY;
ALTER TABLE promotions ENABLE ROW LEVEL SECURITY;
ALTER TABLE promotion_scopes ENABLE ROW LEVEL SECURITY;
ALTER TABLE customers ENABLE ROW LEVEL SECURITY;
ALTER TABLE addresses ENABLE ROW LEVEL SECURITY;
ALTER TABLE business_accounts ENABLE ROW LEVEL SECURITY;
ALTER TABLE orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE order_addresses ENABLE ROW LEVEL SECURITY;
ALTER TABLE fulfilment_groups ENABLE ROW LEVEL SECURITY;
ALTER TABLE order_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE order_status_history ENABLE ROW LEVEL SECURITY;
ALTER TABLE coupon_redemptions ENABLE ROW LEVEL SECURITY;
ALTER TABLE payment_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE refunds ENABLE ROW LEVEL SECURITY;
ALTER TABLE shipments ENABLE ROW LEVEL SECURITY;
ALTER TABLE tracking_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE returns ENABLE ROW LEVEL SECURITY;
ALTER TABLE return_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE exchanges ENABLE ROW LEVEL SECURITY;
ALTER TABLE invoices ENABLE ROW LEVEL SECURITY;
ALTER TABLE invoice_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE credit_notes ENABLE ROW LEVEL SECURITY;
ALTER TABLE commission_entries ENABLE ROW LEVEL SECURITY;
ALTER TABLE expenses ENABLE ROW LEVEL SECURITY;
ALTER TABLE reconciliation_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE reviews ENABLE ROW LEVEL SECURITY;
ALTER TABLE banners ENABLE ROW LEVEL SECURITY;
ALTER TABLE content_sections ENABLE ROW LEVEL SECURITY;
ALTER TABLE serviceable_pincodes ENABLE ROW LEVEL SECURITY;
ALTER TABLE settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE audit_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE import_jobs ENABLE ROW LEVEL SECURITY;

-- Profiles & RBAC policies
CREATE POLICY profiles_self_or_admin_select ON profiles
  FOR SELECT TO authenticated
  USING (id = auth.uid() OR app_has_permission('governance:manage') OR app_has_permission('customers:read'));
CREATE POLICY profiles_self_update ON profiles
  FOR UPDATE TO authenticated
  USING (id = auth.uid())
  WITH CHECK (id = auth.uid());

CREATE POLICY roles_admin_select ON roles FOR SELECT TO authenticated USING (app_has_permission('governance:manage') OR app_has_role('owner'));
CREATE POLICY permissions_admin_select ON permissions FOR SELECT TO authenticated USING (app_has_permission('governance:manage') OR app_has_role('owner'));
CREATE POLICY role_permissions_admin_select ON role_permissions FOR SELECT TO authenticated USING (app_has_permission('governance:manage') OR app_has_role('owner'));
CREATE POLICY user_roles_self_or_admin_select ON user_roles FOR SELECT TO authenticated USING (user_id = auth.uid() OR app_has_permission('governance:manage'));

-- Admin-scoped policies across Phase 1 tables (require active permission + MFA aal2 for writes)
CREATE POLICY schema_versions_admin_read ON schema_versions FOR SELECT TO authenticated USING (app_has_role('owner') OR app_has_permission('settings:read'));

CREATE POLICY brands_admin_all ON brands FOR ALL TO authenticated
  USING (app_has_permission('catalogue:read')) WITH CHECK (app_has_permission('catalogue:write') AND app_is_mfa_verified());
CREATE POLICY categories_admin_all ON categories FOR ALL TO authenticated
  USING (app_has_permission('catalogue:read')) WITH CHECK (app_has_permission('catalogue:write') AND app_is_mfa_verified());
CREATE POLICY product_types_admin_all ON product_types FOR ALL TO authenticated
  USING (app_has_permission('catalogue:read')) WITH CHECK (app_has_permission('catalogue:write') AND app_is_mfa_verified());
CREATE POLICY activities_admin_all ON activities FOR ALL TO authenticated
  USING (app_has_permission('catalogue:read')) WITH CHECK (app_has_permission('catalogue:write') AND app_is_mfa_verified());
CREATE POLICY size_charts_admin_all ON size_charts FOR ALL TO authenticated
  USING (app_has_permission('catalogue:read')) WITH CHECK (app_has_permission('catalogue:write') AND app_is_mfa_verified());
CREATE POLICY option_types_admin_all ON option_types FOR ALL TO authenticated
  USING (app_has_permission('catalogue:read')) WITH CHECK (app_has_permission('catalogue:write') AND app_is_mfa_verified());
CREATE POLICY option_values_admin_all ON option_values FOR ALL TO authenticated
  USING (app_has_permission('catalogue:read')) WITH CHECK (app_has_permission('catalogue:write') AND app_is_mfa_verified());
CREATE POLICY products_admin_all ON products FOR ALL TO authenticated
  USING (app_has_permission('catalogue:read')) WITH CHECK (app_has_permission('catalogue:write') AND app_is_mfa_verified());
CREATE POLICY product_categories_admin_all ON product_categories FOR ALL TO authenticated
  USING (app_has_permission('catalogue:read')) WITH CHECK (app_has_permission('catalogue:write') AND app_is_mfa_verified());
CREATE POLICY product_activities_admin_all ON product_activities FOR ALL TO authenticated
  USING (app_has_permission('catalogue:read')) WITH CHECK (app_has_permission('catalogue:write') AND app_is_mfa_verified());
CREATE POLICY variants_admin_all ON variants FOR ALL TO authenticated
  USING (app_has_permission('catalogue:read')) WITH CHECK (app_has_permission('catalogue:write') AND app_is_mfa_verified());
CREATE POLICY variant_options_admin_all ON variant_options FOR ALL TO authenticated
  USING (app_has_permission('catalogue:read')) WITH CHECK (app_has_permission('catalogue:write') AND app_is_mfa_verified());
CREATE POLICY product_media_admin_all ON product_media FOR ALL TO authenticated
  USING (app_has_permission('catalogue:read')) WITH CHECK (app_has_permission('catalogue:write') AND app_is_mfa_verified());
CREATE POLICY import_jobs_admin_all ON import_jobs FOR ALL TO authenticated
  USING (app_has_permission('catalogue:read')) WITH CHECK (app_has_permission('catalogue:write') AND app_is_mfa_verified());

CREATE POLICY suppliers_admin_all ON suppliers FOR ALL TO authenticated
  USING (app_has_permission('inventory:read')) WITH CHECK (app_has_permission('inventory:write') AND app_is_mfa_verified());
CREATE POLICY variant_suppliers_admin_all ON variant_suppliers FOR ALL TO authenticated
  USING (app_has_permission('inventory:read')) WITH CHECK (app_has_permission('inventory:write') AND app_is_mfa_verified());
CREATE POLICY stock_locations_admin_all ON stock_locations FOR ALL TO authenticated
  USING (app_has_permission('inventory:read')) WITH CHECK (app_has_permission('inventory:write') AND app_is_mfa_verified());
CREATE POLICY purchases_admin_all ON purchases FOR ALL TO authenticated
  USING (app_has_permission('inventory:read')) WITH CHECK (app_has_permission('inventory:write') AND app_is_mfa_verified());
CREATE POLICY purchase_items_admin_all ON purchase_items FOR ALL TO authenticated
  USING (app_has_permission('inventory:read')) WITH CHECK (app_has_permission('inventory:write') AND app_is_mfa_verified());
CREATE POLICY receipts_admin_select ON receipts FOR SELECT TO authenticated USING (app_has_permission('inventory:read'));
CREATE POLICY inventory_balances_admin_select ON inventory_balances FOR SELECT TO authenticated USING (app_has_permission('inventory:read'));
CREATE POLICY inventory_movements_admin_select ON inventory_movements FOR SELECT TO authenticated USING (app_has_permission('inventory:read'));
CREATE POLICY reservations_admin_select ON reservations FOR SELECT TO authenticated USING (app_has_permission('inventory:read'));

CREATE POLICY tax_classes_admin_all ON tax_classes FOR ALL TO authenticated
  USING (app_has_permission('pricing:read') OR app_has_permission('catalogue:read'))
  WITH CHECK (app_has_permission('pricing:write') AND app_is_mfa_verified());
CREATE POLICY tax_rates_admin_all ON tax_rates FOR ALL TO authenticated
  USING (app_has_permission('pricing:read') OR app_has_permission('finance:read'))
  WITH CHECK (app_has_permission('pricing:write') AND app_is_mfa_verified());
CREATE POLICY price_tiers_admin_all ON price_tiers FOR ALL TO authenticated
  USING (app_has_permission('pricing:read')) WITH CHECK (app_has_permission('pricing:write') AND app_is_mfa_verified());
CREATE POLICY promotions_admin_all ON promotions FOR ALL TO authenticated
  USING (app_has_permission('pricing:read')) WITH CHECK (app_has_permission('pricing:write') AND app_is_mfa_verified());
CREATE POLICY promotion_scopes_admin_all ON promotion_scopes FOR ALL TO authenticated
  USING (app_has_permission('pricing:read')) WITH CHECK (app_has_permission('pricing:write') AND app_is_mfa_verified());

CREATE POLICY customers_admin_all ON customers FOR ALL TO authenticated
  USING (app_has_permission('customers:read')) WITH CHECK (app_has_permission('customers:write') AND app_is_mfa_verified());
CREATE POLICY addresses_admin_all ON addresses FOR ALL TO authenticated
  USING (app_has_permission('customers:read')) WITH CHECK (app_has_permission('customers:write') AND app_is_mfa_verified());
CREATE POLICY business_accounts_admin_all ON business_accounts FOR ALL TO authenticated
  USING (app_has_permission('customers:read')) WITH CHECK (app_has_permission('customers:write') AND app_is_mfa_verified());

CREATE POLICY orders_admin_all ON orders FOR ALL TO authenticated
  USING (app_has_permission('orders:read')) WITH CHECK (app_has_permission('orders:write') AND app_is_mfa_verified());
CREATE POLICY order_addresses_admin_all ON order_addresses FOR ALL TO authenticated
  USING (app_has_permission('orders:read')) WITH CHECK (app_has_permission('orders:write') AND app_is_mfa_verified());
CREATE POLICY fulfilment_groups_admin_all ON fulfilment_groups FOR ALL TO authenticated
  USING (app_has_permission('orders:read')) WITH CHECK (app_has_permission('orders:write') AND app_is_mfa_verified());
CREATE POLICY order_items_admin_all ON order_items FOR ALL TO authenticated
  USING (app_has_permission('orders:read')) WITH CHECK (app_has_permission('orders:write') AND app_is_mfa_verified());
CREATE POLICY order_status_history_admin_select ON order_status_history FOR SELECT TO authenticated USING (app_has_permission('orders:read'));
CREATE POLICY coupon_redemptions_admin_select ON coupon_redemptions FOR SELECT TO authenticated USING (app_has_permission('orders:read'));

CREATE POLICY payment_records_admin_all ON payment_records FOR ALL TO authenticated
  USING (app_has_permission('orders:read') OR app_has_permission('finance:read'))
  WITH CHECK (app_has_permission('orders:write') AND app_is_mfa_verified());
CREATE POLICY refunds_admin_select ON refunds FOR SELECT TO authenticated USING (app_has_permission('orders:read') OR app_has_permission('finance:read'));
CREATE POLICY shipments_admin_all ON shipments FOR ALL TO authenticated
  USING (app_has_permission('orders:read')) WITH CHECK (app_has_permission('orders:write') AND app_is_mfa_verified());
CREATE POLICY tracking_events_admin_all ON tracking_events FOR ALL TO authenticated
  USING (app_has_permission('orders:read')) WITH CHECK (app_has_permission('orders:write') AND app_is_mfa_verified());
CREATE POLICY returns_admin_all ON returns FOR ALL TO authenticated
  USING (app_has_permission('orders:read')) WITH CHECK (app_has_permission('orders:write') AND app_is_mfa_verified());
CREATE POLICY return_items_admin_all ON return_items FOR ALL TO authenticated
  USING (app_has_permission('orders:read')) WITH CHECK (app_has_permission('orders:write') AND app_is_mfa_verified());
CREATE POLICY exchanges_admin_all ON exchanges FOR ALL TO authenticated
  USING (app_has_permission('orders:read')) WITH CHECK (app_has_permission('orders:write') AND app_is_mfa_verified());

CREATE POLICY invoices_admin_all ON invoices FOR ALL TO authenticated
  USING (app_has_permission('finance:read') OR app_has_permission('orders:read'))
  WITH CHECK (app_has_permission('orders:write') AND app_is_mfa_verified());
CREATE POLICY invoice_items_admin_all ON invoice_items FOR ALL TO authenticated
  USING (app_has_permission('finance:read') OR app_has_permission('orders:read'))
  WITH CHECK (app_has_permission('orders:write') AND app_is_mfa_verified());
CREATE POLICY credit_notes_admin_all ON credit_notes FOR ALL TO authenticated
  USING (app_has_permission('finance:read')) WITH CHECK (app_has_permission('orders:write') AND app_is_mfa_verified());
CREATE POLICY expenses_admin_all ON expenses FOR ALL TO authenticated
  USING (app_has_permission('finance:read')) WITH CHECK (app_has_permission('finance:write') AND app_is_mfa_verified());
CREATE POLICY reconciliation_records_admin_all ON reconciliation_records FOR ALL TO authenticated
  USING (app_has_permission('finance:read')) WITH CHECK (app_has_permission('finance:write') AND app_is_mfa_verified());

CREATE POLICY sellers_admin_all ON sellers FOR ALL TO authenticated
  USING (app_has_permission('sellers:read')) WITH CHECK (app_has_permission('sellers:write') AND app_is_mfa_verified());
CREATE POLICY seller_applications_admin_all ON seller_applications FOR ALL TO authenticated
  USING (app_has_permission('sellers:read')) WITH CHECK (app_has_permission('sellers:write') AND app_is_mfa_verified());
CREATE POLICY listing_approvals_admin_all ON listing_approvals FOR ALL TO authenticated
  USING (app_has_permission('sellers:read')) WITH CHECK (app_has_permission('sellers:write') AND app_is_mfa_verified());
CREATE POLICY seller_disputes_admin_all ON seller_disputes FOR ALL TO authenticated
  USING (app_has_permission('sellers:read')) WITH CHECK (app_has_permission('sellers:write') AND app_is_mfa_verified());
CREATE POLICY commission_entries_admin_select ON commission_entries FOR SELECT TO authenticated
  USING (app_has_permission('sellers:read') OR app_has_permission('finance:read'));

CREATE POLICY reviews_admin_all ON reviews FOR ALL TO authenticated
  USING (app_has_permission('reviews:moderate') OR app_has_permission('catalogue:read'))
  WITH CHECK (app_has_permission('reviews:moderate') AND app_is_mfa_verified());
CREATE POLICY banners_admin_all ON banners FOR ALL TO authenticated
  USING (app_has_permission('content:write') OR app_has_permission('settings:read'))
  WITH CHECK (app_has_permission('content:write') AND app_is_mfa_verified());
CREATE POLICY content_sections_admin_all ON content_sections FOR ALL TO authenticated
  USING (app_has_permission('content:write') OR app_has_permission('settings:read'))
  WITH CHECK (app_has_permission('content:write') AND app_is_mfa_verified());
CREATE POLICY serviceable_pincodes_admin_all ON serviceable_pincodes FOR ALL TO authenticated
  USING (app_has_permission('settings:read')) WITH CHECK (app_has_permission('settings:write') AND app_is_mfa_verified());
CREATE POLICY settings_admin_all ON settings FOR ALL TO authenticated
  USING (app_has_permission('settings:read')) WITH CHECK (app_has_permission('settings:write') AND app_is_mfa_verified());
CREATE POLICY notifications_admin_all ON notifications FOR ALL TO authenticated
  USING (app_has_permission('orders:read') OR app_has_permission('inventory:read'))
  WITH CHECK (app_has_permission('orders:write') OR app_has_permission('inventory:write'));
CREATE POLICY audit_logs_admin_select ON audit_logs FOR SELECT TO authenticated
  USING (app_has_permission('audit:read') OR app_has_role('owner'));

-- ============================================================================
-- SECTION 15: STORAGE BUCKETS & OBJECT POLICIES
-- ============================================================================
-- Note: storage.objects already has RLS enabled in Supabase. Do NOT ALTER storage.objects.
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES
  (
    'product-media',
    'product-media',
    TRUE,
    10485760,
    ARRAY['image/jpeg', 'image/png', 'image/webp', 'image/avif', 'video/mp4']
  ),
  (
    'private-documents',
    'private-documents',
    FALSE,
    10485760,
    ARRAY['application/pdf', 'image/jpeg', 'image/png', 'text/csv']
  )
ON CONFLICT (id) DO NOTHING;

CREATE POLICY seekin_product_media_public_read
  ON storage.objects FOR SELECT
  USING (bucket_id = 'product-media');

CREATE POLICY seekin_product_media_admin_write
  ON storage.objects FOR INSERT TO authenticated
  WITH CHECK (bucket_id = 'product-media' AND public.app_has_permission('catalogue:write') AND public.app_is_mfa_verified());

CREATE POLICY seekin_product_media_admin_update
  ON storage.objects FOR UPDATE TO authenticated
  USING (bucket_id = 'product-media' AND public.app_has_permission('catalogue:write') AND public.app_is_mfa_verified());

CREATE POLICY seekin_product_media_admin_delete
  ON storage.objects FOR DELETE TO authenticated
  USING (bucket_id = 'product-media' AND public.app_has_permission('catalogue:write') AND public.app_is_mfa_verified());

CREATE POLICY seekin_private_docs_admin_all
  ON storage.objects FOR ALL TO authenticated
  USING (bucket_id = 'private-documents' AND (public.app_has_role('owner') OR public.app_has_permission('sellers:read') OR public.app_has_permission('finance:read')))
  WITH CHECK (bucket_id = 'private-documents' AND public.app_is_mfa_verified() AND (public.app_has_role('owner') OR public.app_has_permission('sellers:write') OR public.app_has_permission('finance:write')));

-- ============================================================================
-- SECTION 16: ESSENTIAL CONFIGURATION SEEDS (+ OPT-IN DEMO DATA)
-- ============================================================================
-- 16A. Essential RBAC, Taxonomy, Brands, and Explicitly Unconfigured Settings Placeholders
INSERT INTO roles (code, name, description, is_system) VALUES
  ('owner', 'Owner (Super Admin)', 'Full administrative authority with MFA required for writes', TRUE),
  ('staff_manager', 'Store Manager', 'Catalogue, inventory, orders, pricing, sellers, and content', TRUE),
  ('staff_inventory', 'Inventory Clerk', 'Stock adjustments, suppliers, and purchase order receipts', TRUE),
  ('staff_orders', 'Orders & Returns Staff', 'Order processing, demo refunds, and returns inspection', TRUE),
  ('staff_support', 'Customer Support', 'Read-only orders, customer lookup, and review moderation', TRUE),
  ('seller', 'Independent Seller', 'Tenant-scoped marketplace seller (portal deferred beyond Phase 1)', TRUE),
  ('b2b_buyer', 'Verified B2B Buyer', 'Wholesale buyer identity (portal deferred beyond Phase 1)', TRUE),
  ('customer', 'Customer', 'Retail shopper identity (storefront deferred beyond Phase 1)', TRUE);

INSERT INTO permissions (code, description) VALUES
  ('governance:manage', 'Manage staff role assignments and activation'),
  ('analytics:read', 'View admin dashboard and reports'),
  ('catalogue:read', 'View products, variants, media, and taxonomy'),
  ('catalogue:write', 'Create/edit/archive products, variants, media, and bulk imports'),
  ('inventory:read', 'View stock balances, movements, suppliers, and POs'),
  ('inventory:write', 'Adjust stock, transfer stock, and receive purchase orders'),
  ('pricing:read', 'View B2B price tiers, HSN tax rates, and promotions'),
  ('pricing:write', 'Manage pricing tiers, tax rates, and promotions'),
  ('orders:read', 'View orders, returns, shipments, and invoices'),
  ('orders:write', 'Create manual demo orders, transition orders, process returns/refunds'),
  ('customers:read', 'View customer directory and B2B accounts'),
  ('customers:write', 'Update customer status and B2B verification'),
  ('sellers:read', 'View seller applications, listings, disputes, and commission ledger'),
  ('sellers:write', 'Approve/suspend sellers and moderate seller listings/disputes'),
  ('finance:read', 'View financial/GST reports, expenses, and reconciliation'),
  ('finance:write', 'Record expenses and reconciliation entries'),
  ('reviews:moderate', 'Approve or reject product reviews'),
  ('content:write', 'Manage banners, CMS content, and SEO metadata'),
  ('settings:read', 'View shipping PINs and store configuration'),
  ('settings:write', 'Modify shipping rules and store settings'),
  ('audit:read', 'Read immutable audit logs');

-- Assign default role_permissions for staff roles (owner bypasses in helper + gets all)
INSERT INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id FROM roles r CROSS JOIN permissions p WHERE r.code = 'owner';

INSERT INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id FROM roles r JOIN permissions p ON p.code IN (
  'analytics:read','catalogue:read','catalogue:write','inventory:read','inventory:write',
  'pricing:read','pricing:write','orders:read','orders:write','customers:read','customers:write',
  'sellers:read','sellers:write','finance:read','reviews:moderate','content:write','settings:read'
) WHERE r.code = 'staff_manager';

INSERT INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id FROM roles r JOIN permissions p ON p.code IN (
  'catalogue:read','catalogue:write','inventory:read','inventory:write'
) WHERE r.code = 'staff_inventory';

INSERT INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id FROM roles r JOIN permissions p ON p.code IN (
  'orders:read','orders:write','customers:read','finance:read'
) WHERE r.code = 'staff_orders';

INSERT INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id FROM roles r JOIN permissions p ON p.code IN (
  'orders:read','customers:read','reviews:moderate'
) WHERE r.code = 'staff_support';

-- Confirmed Brands (PROJECT_OVERVIEW.md §5) + SEEKIN Own-Brand
INSERT INTO brands (slug, name, is_own_brand, description) VALUES
  ('seekin', 'SEEKIN', TRUE, 'SEEKIN own-brand footwear and apparel (Best or Nothing)'),
  ('nike', 'Nike', FALSE, 'Multi-brand catalogue label (synthetic academic data only)'),
  ('adidas', 'Adidas', FALSE, 'Multi-brand catalogue label (synthetic academic data only)'),
  ('puma', 'Puma', FALSE, 'Multi-brand catalogue label (synthetic academic data only)'),
  ('comet', 'Comet', FALSE, 'Multi-brand catalogue label (synthetic academic data only)'),
  ('gully-labs', 'Gully Labs', FALSE, 'Multi-brand catalogue label (synthetic academic data only)'),
  ('new-balance', 'New Balance', FALSE, 'Multi-brand catalogue label (synthetic academic data only)'),
  ('vans', 'Vans', FALSE, 'Multi-brand catalogue label (synthetic academic data only)'),
  ('reebok', 'Reebok', FALSE, 'Multi-brand catalogue label (synthetic academic data only)');

INSERT INTO product_types (slug, name, requires_shoe_size) VALUES
  ('sneakers', 'Sneakers', TRUE),
  ('shoes', 'Shoes', TRUE),
  ('sandals', 'Sandals', TRUE),
  ('t-shirts', 'T-Shirts', FALSE),
  ('accessories', 'Accessories', FALSE);

INSERT INTO activities (slug, name) VALUES
  ('running', 'Running'),
  ('walking', 'Walking'),
  ('lifestyle', 'Lifestyle'),
  ('training', 'Training'),
  ('basketball', 'Basketball'),
  ('dailywear', 'Dailywear');

INSERT INTO categories (slug, name, department, sort_order) VALUES
  ('men-footwear', 'Men Footwear', 'men', 1),
  ('women-footwear', 'Women Footwear', 'women', 2),
  ('kids-footwear', 'Kids Footwear', 'kids', 3),
  ('accessories-gear', 'Accessories & Care', 'accessories', 4);

INSERT INTO option_types (code, name) VALUES ('size', 'Size'), ('color', 'Color');

INSERT INTO size_charts (name, size_system, measurements_json) VALUES
  ('SEEKIN Footwear UK Standard', 'UK', '[{"size":"UK 7","cm":25.4},{"size":"UK 8","cm":26.2},{"size":"UK 9","cm":27.1},{"size":"UK 10","cm":27.9}]'::jsonb),
  ('SEEKIN Apparel Unisex', 'APPAREL', '[{"size":"S","chest_in":38},{"size":"M","chest_in":40},{"size":"L","chest_in":42},{"size":"XL","chest_in":44}]'::jsonb);

INSERT INTO tax_classes (code, name, hsn_code) VALUES
  ('FOOTWEAR_UNCONFIGURED', 'Footwear Tax Class (Configure rate in Admin)', '6404'),
  ('APPAREL_UNCONFIGURED', 'Apparel Tax Class (Configure rate in Admin)', '6109');

-- Explicitly incomplete commercial settings until Owner confirms/saves in Admin Settings (§3)
INSERT INTO settings (key, value_json, is_configured, is_public_safe, description) VALUES
  ('store_identity', '{"brand":"SEEKIN","tagline":"Best or Nothing","currency":"INR","country":"India","locale":"en-IN","timezone":"Asia/Kolkata"}'::jsonb, TRUE, TRUE, 'Core brand identity'),
  ('gst_config', '{"currency":"INR","country":"India","is_gst_registered":false,"gstin":null,"origin_state":null,"tax_inclusive":true,"demo_mode":true,"rounding_mode":"half_up","invoice_prefix":"INV-DEMO","multi_seller_issuer":"platform_demo"}'::jsonb, FALSE, FALSE, 'Requires owner confirmation before tax/invoice issuance'),
  ('shipping_config', '{"currency":"INR","country":"India","shipping_type":"fixed","fixed_fee_paise":null,"per_order_basis":true,"free_threshold_paise":null,"eta_min_days":null,"eta_max_days":null,"pickup_address":null,"cod_enabled":true,"manual_upi_enabled":true,"live_razorpay_enabled":false,"demo_mode":true}'::jsonb, FALSE, FALSE, 'Requires fixed fee, delivery window, payment modes & pickup confirmation before checkout'),
  ('return_policy', '{"window_days":7,"unused_with_tags":true,"exclusions_confirmed":false,"exchange_supported":true,"demo_mode":true}'::jsonb, FALSE, TRUE, '7-day base policy; exclusions require owner confirmation'),
  ('commercial_rules', '{"coupon_stacking":false,"default_seller_commission_bps":null,"b2b_enabled":false,"cost_method":"weighted_avg","demo_mode":true}'::jsonb, FALSE, FALSE, 'Commission & B2B rules require owner confirmation');

-- 16B. OPT-IN ACADEMIC DEMO DATA (Toggle v_load_demo_samples := FALSE to skip sample records)
DO $$
DECLARE
  v_load_demo_samples BOOLEAN := TRUE;
  v_brand_seekin UUID;
  v_type_sneakers UUID;
  v_type_acc UUID;
  v_act_running UUID;
  v_cat_men UUID;
  v_tc_footwear UUID;
  v_loc_blr UUID;
  v_sup_id UUID;
  v_prod_shoe UUID;
  v_prod_laces UUID;
  v_var_shoe_8 UUID;
  v_var_shoe_9 UUID;
  v_var_laces UUID;
  v_cust_id UUID;
  v_order_id UUID;
  v_order_item_id UUID;
  v_pay_id UUID;
  v_inv_id UUID;
BEGIN
  IF NOT v_load_demo_samples THEN
    RETURN;
  END IF;

  SELECT id INTO v_brand_seekin FROM brands WHERE slug = 'seekin';
  SELECT id INTO v_type_sneakers FROM product_types WHERE slug = 'sneakers';
  SELECT id INTO v_type_acc FROM product_types WHERE slug = 'accessories';
  SELECT id INTO v_act_running FROM activities WHERE slug = 'running';
  SELECT id INTO v_cat_men FROM categories WHERE slug = 'men-footwear';
  SELECT id INTO v_tc_footwear FROM tax_classes WHERE code = 'FOOTWEAR_UNCONFIGURED';

  INSERT INTO stock_locations (code, name, city, state, pincode)
  VALUES ('BLR-DEMO-01', 'SEEKIN Demo Hub (Bengaluru)', 'Bengaluru', 'Karnataka', '560001')
  RETURNING id INTO v_loc_blr;

  INSERT INTO suppliers (name, contact_name, email, phone, city, state)
  VALUES ('Deccan Demo Footwear Supply', 'R. Rao (Demo)', 'supplier-demo@seekin.invalid', '9000000001', 'Bengaluru', 'Karnataka')
  RETURNING id INTO v_sup_id;

  INSERT INTO serviceable_pincodes (pincode, city, state, is_serviceable, cod_available, eta_min_days, eta_max_days) VALUES
    ('560001', 'Bengaluru', 'Karnataka', TRUE, TRUE, 1, 3),
    ('560034', 'Bengaluru', 'Karnataka', TRUE, TRUE, 2, 4);

  INSERT INTO products (slug, title, subtitle, description, brand_id, product_type_id, department, ownership_mode, tax_class_id, listing_status, is_demo_data)
  VALUES (
    'seekin-apex-runner-demo',
    'SEEKIN Apex Runner (DEMO)',
    'Lightweight Kinetic Mesh',
    'Synthetic academic demonstration footwear listing with variant stock and cost basis.',
    v_brand_seekin, v_type_sneakers, 'men', 'own_brand', v_tc_footwear, 'published', TRUE
  )
  RETURNING id INTO v_prod_shoe;

  INSERT INTO products (slug, title, subtitle, description, brand_id, product_type_id, department, ownership_mode, tax_class_id, listing_status, is_demo_data)
  VALUES (
    'seekin-pro-laces-demo',
    'SEEKIN Reflective Laces (DEMO)',
    'Flat-weave 120 cm',
    'Synthetic accessory demonstration listing (no shoe size required).',
    v_brand_seekin, v_type_acc, 'accessories', 'own_brand', v_tc_footwear, 'published', TRUE
  )
  RETURNING id INTO v_prod_laces;

  INSERT INTO product_categories (product_id, category_id) VALUES (v_prod_shoe, v_cat_men);
  INSERT INTO product_activities (product_id, activity_id) VALUES (v_prod_shoe, v_act_running);

  INSERT INTO variants (product_id, sku, canonical_option_key, size_label, size_system, color_name, color_hex, mrp_paise, selling_price_paise, cost_paise)
  VALUES (v_prod_shoe, 'SKN-APX-UK8-BLK', 'UK8|Obsidian', 'UK 8', 'UK', 'Obsidian', '#161616', 549900, 499900, 280000)
  RETURNING id INTO v_var_shoe_8;

  INSERT INTO variants (product_id, sku, canonical_option_key, size_label, size_system, color_name, color_hex, mrp_paise, selling_price_paise, cost_paise)
  VALUES (v_prod_shoe, 'SKN-APX-UK9-PNK', 'UK9|EnergyPink', 'UK 9', 'UK', 'Energy Pink', '#F04485', 549900, 499900, 280000)
  RETURNING id INTO v_var_shoe_9;

  INSERT INTO variants (product_id, sku, canonical_option_key, size_label, size_system, color_name, color_hex, mrp_paise, selling_price_paise, cost_paise)
  VALUES (v_prod_laces, 'SKN-LAC-OS-WHT', 'ONE_SIZE|White', 'One Size', 'ONE_SIZE', 'White', '#FFFFFF', 29900, 24900, 9000)
  RETURNING id INTO v_var_laces;

  INSERT INTO inventory_balances (variant_id, location_id, ownership_source, on_hand_qty, reserved_qty, low_stock_threshold, avg_cost_paise) VALUES
    (v_var_shoe_8, v_loc_blr, 'own_brand', 18, 0, 5, 280000),
    (v_var_shoe_9, v_loc_blr, 'own_brand', 3, 0, 5, 280000),
    (v_var_laces, v_loc_blr, 'own_brand', 40, 0, 10, 9000);

  INSERT INTO inventory_movements (variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, reason) VALUES
    (v_var_shoe_8, v_loc_blr, 'opening', 18, 280000, 'demo_seed', 'Initial synthetic demo opening balance'),
    (v_var_shoe_9, v_loc_blr, 'opening', 3, 280000, 'demo_seed', 'Initial synthetic demo opening balance (low stock alert test)'),
    (v_var_laces, v_loc_blr, 'opening', 40, 9000, 'demo_seed', 'Initial synthetic demo opening balance');

  INSERT INTO customers (email, phone, full_name, customer_type, marketing_consent)
  VALUES ('demo-buyer@seekin.invalid', '9000000002', 'Aarav Nair (Demo)', 'retail', FALSE)
  RETURNING id INTO v_cust_id;

  INSERT INTO orders (
    order_number, idempotency_key, customer_id, channel, pricing_mode,
    order_status, payment_status, fulfilment_status, place_of_supply_state, is_intra_state,
    tax_inclusive, subtotal_paise, discount_paise, shipping_paise, tax_paise, total_paise, is_demo_order, notes
  )
  VALUES (
    'SKN-DEMO-2026-0001', 'seed-demo-order-1', v_cust_id, 'manual_admin', 'retail',
    'delivered', 'captured', 'delivered', 'Karnataka', TRUE,
    TRUE, 499900, 0, 0, 53561, 499900, TRUE, 'Synthetic academic demo order for dashboard & invoice reconciliation'
  )
  RETURNING id INTO v_order_id;

  INSERT INTO order_addresses (order_id, address_type, recipient_name, phone, line1, city, state, pincode)
  VALUES (v_order_id, 'shipping', 'Aarav Nair (Demo)', '9000000002', '100 MG Road (Demo)', 'Bengaluru', 'Karnataka', '560001');

  INSERT INTO order_items (
    order_id, product_id, variant_id, sku_snapshot, product_title_snapshot, variant_label_snapshot,
    hsn_snapshot, qty, mrp_paise, unit_price_paise, discount_paise, cost_basis_paise,
    taxable_paise, tax_rate_bps, cgst_paise, sgst_paise, igst_paise, line_total_paise
  )
  VALUES (
    v_order_id, v_prod_shoe, v_var_shoe_8, 'SKN-APX-UK8-BLK', 'SEEKIN Apex Runner (DEMO)', 'UK 8 / Obsidian',
    '6404', 1, 549900, 499900, 0, 280000,
    446339, 1200, 26781, 26780, 0, 499900
  )
  RETURNING id INTO v_order_item_id;

  INSERT INTO payment_records (order_id, method, provider_ref, amount_paise, status, is_demo)
  VALUES (v_order_id, 'demo_manual', 'DEMO-PAY-0001', 499900, 'captured', TRUE)
  RETURNING id INTO v_pay_id;

  INSERT INTO invoices (invoice_number, order_id, issuer_name, place_of_supply_state, subtotal_paise, tax_paise, total_paise, is_demo_invoice)
  VALUES ('INV-DEMO-2026-1000', v_order_id, 'SEEKIN (DEMO Platform)', 'Karnataka', 446339, 53561, 499900, TRUE)
  RETURNING id INTO v_inv_id;

  INSERT INTO invoice_items (invoice_id, order_item_id, sku_snapshot, description_snapshot, hsn_snapshot, qty, taxable_paise, cgst_paise, sgst_paise, igst_paise, line_total_paise)
  VALUES (v_inv_id, v_order_item_id, 'SKN-APX-UK8-BLK', 'SEEKIN Apex Runner (DEMO) — UK 8 / Obsidian', '6404', 1, 446339, 26781, 26780, 0, 499900);

  INSERT INTO notifications (category, title, message, entity_type, entity_id, dedupe_key)
  VALUES ('low_stock', 'Low Stock Alert (DEMO)', 'SKN-APX-UK9-PNK has 3 units remaining (threshold 5).', 'variant', v_var_shoe_9::text, 'low-stock-' || v_var_shoe_9::text);
END
$$;

-- ============================================================================
-- SECTION 17: SCHEMA VERSION & COMMIT
-- ============================================================================
INSERT INTO schema_versions (version, description)
VALUES ('1.0.0-phase1', 'SEEKIN Phase 1 consolidated admin panel & Supabase database baseline');

-- ============================================================================
-- SECTION 17B: SYNCHRONIZED PHASE 2 STOREFRONT & MANUAL UPI EXTENSIONS
-- ============================================================================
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
-- SECTION 18: READ-ONLY VERIFICATION QUERIES (RUN MANUALLY AFTER SETUP)
-- ============================================================================
-- Copy and run each block below in Supabase SQL Editor after assigning your Owner role.

-- 18.1 Verify schema version:
-- SELECT version, description, applied_at FROM public.schema_versions;

-- 18.2 Verify all public tables & Row Level Security (rowsecurity MUST be true for every table):
-- SELECT tablename, rowsecurity FROM pg_tables WHERE schemaname = 'public' ORDER BY tablename;

-- 18.3 Verify column count per table:
-- SELECT table_name, COUNT(*) AS column_count FROM information_schema.columns WHERE table_schema = 'public' GROUP BY table_name ORDER BY table_name;

-- 18.4 Verify CHECK and FOREIGN KEY constraints:
-- SELECT conrelid::regclass AS table_name, conname, contype FROM pg_constraint WHERE connamespace = 'public'::regnamespace ORDER BY table_name, contype, conname;

-- 18.5 Verify indexes:
-- SELECT tablename, indexname FROM pg_indexes WHERE schemaname = 'public' ORDER BY tablename, indexname;

-- 18.6 Verify RLS policies:
-- SELECT tablename, policyname, cmd, roles FROM pg_policies WHERE schemaname = 'public' ORDER BY tablename, policyname;

-- 18.7 Verify RPC signatures & SECURITY DEFINER functions:
-- SELECT p.proname, pg_get_function_identity_arguments(p.oid) AS args, p.prosecdef AS security_definer
-- FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
-- WHERE n.nspname = 'public' AND (p.proname LIKE 'app_%' OR p.proname LIKE 'admin_%') ORDER BY p.proname;

-- 18.8 Verify function EXECUTE grants (anon should NOT appear):
-- SELECT routine_name, grantee, privilege_type FROM information_schema.routine_privileges
-- WHERE specific_schema = 'public' AND (routine_name LIKE 'app_%' OR routine_name LIKE 'admin_%') ORDER BY routine_name, grantee;

-- 18.9 Verify Storage buckets:
-- SELECT id, name, public, file_size_limit, allowed_mime_types FROM storage.buckets WHERE id IN ('product-media', 'private-documents');

-- 18.10 Verify essential seed counts:
-- SELECT
--   (SELECT COUNT(*) FROM public.roles) AS roles_count,
--   (SELECT COUNT(*) FROM public.permissions) AS permissions_count,
--   (SELECT COUNT(*) FROM public.brands) AS brands_count,
--   (SELECT COUNT(*) FROM public.product_types) AS product_types_count,
--   (SELECT COUNT(*) FROM public.activities) AS activities_count,
--   (SELECT COUNT(*) FROM public.settings) AS settings_count,
--   (SELECT COUNT(*) FROM public.products) AS demo_products_count,
--   (SELECT COUNT(*) FROM public.orders) AS demo_orders_count;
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
-- SECTION 18: READ-ONLY VERIFICATION QUERIES (RUN MANUALLY AFTER SETUP)
-- ============================================================================
-- Copy and run each block below in Supabase SQL Editor after assigning your Owner role.

-- 18.1 Verify schema version:
-- SELECT version, description, applied_at FROM public.schema_versions;

-- 18.2 Verify all public tables & Row Level Security (rowsecurity MUST be true for every table):
-- SELECT tablename, rowsecurity FROM pg_tables WHERE schemaname = 'public' ORDER BY tablename;

-- 18.3 Verify column count per table:
-- SELECT table_name, COUNT(*) AS column_count FROM information_schema.columns WHERE table_schema = 'public' GROUP BY table_name ORDER BY table_name;

-- 18.4 Verify CHECK and FOREIGN KEY constraints:
-- SELECT conrelid::regclass AS table_name, conname, contype FROM pg_constraint WHERE connamespace = 'public'::regnamespace ORDER BY table_name, contype, conname;

-- 18.5 Verify indexes:
-- SELECT tablename, indexname FROM pg_indexes WHERE schemaname = 'public' ORDER BY tablename, indexname;

-- 18.6 Verify RLS policies:
-- SELECT tablename, policyname, cmd, roles FROM pg_policies WHERE schemaname = 'public' ORDER BY tablename, policyname;

-- 18.7 Verify RPC signatures & SECURITY DEFINER functions:
-- SELECT p.proname, pg_get_function_identity_arguments(p.oid) AS args, p.prosecdef AS security_definer
-- FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
-- WHERE n.nspname = 'public' AND (p.proname LIKE 'app_%' OR p.proname LIKE 'admin_%') ORDER BY p.proname;

-- 18.8 Verify function EXECUTE grants (anon should NOT appear):
-- SELECT routine_name, grantee, privilege_type FROM information_schema.routine_privileges
-- WHERE specific_schema = 'public' AND (routine_name LIKE 'app_%' OR routine_name LIKE 'admin_%') ORDER BY routine_name, grantee;

-- 18.9 Verify Storage buckets:
-- SELECT id, name, public, file_size_limit, allowed_mime_types FROM storage.buckets WHERE id IN ('product-media', 'private-documents');

-- 18.10 Verify essential seed counts:
-- SELECT
--   (SELECT COUNT(*) FROM public.roles) AS roles_count,
--   (SELECT COUNT(*) FROM public.permissions) AS permissions_count,
--   (SELECT COUNT(*) FROM public.brands) AS brands_count,
--   (SELECT COUNT(*) FROM public.product_types) AS product_types_count,
--   (SELECT COUNT(*) FROM public.activities) AS activities_count,
--   (SELECT COUNT(*) FROM public.settings) AS settings_count,
--   (SELECT COUNT(*) FROM public.products) AS demo_products_count,
--   (SELECT COUNT(*) FROM public.orders) AS demo_orders_count;
