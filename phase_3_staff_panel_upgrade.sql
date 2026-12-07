-- ============================================================================
-- SEEKIN — Phase 3: Staff Panel & Security Hardening Upgrade
-- File: phase_3_staff_panel_upgrade.sql
-- Version: 3.0.0-phase3
-- Target: Existing Supabase PostgreSQL (Phase 1 + Phase 2 baseline)
-- Safety: Non-destructive, idempotent, zero demo/order/product deletion
-- ============================================================================

-- ----------------------------------------------------------------------------
-- SECTION 0: PREFLIGHT & BASELINE DEPENDENCY CHECKS
-- ----------------------------------------------------------------------------
DO $$
DECLARE
  v_missing TEXT[] := ARRAY[]::TEXT[];
  v_tbl TEXT;
BEGIN
  FOREACH v_tbl IN ARRAY ARRAY[
    'profiles', 'roles', 'permissions', 'role_permissions', 'user_roles',
    'products', 'variants', 'stock_locations', 'inventory_balances',
    'inventory_movements', 'purchases', 'orders', 'order_items',
    'shipments', 'tracking_events', 'returns', 'return_items',
    'customers', 'payment_records', 'refunds', 'notifications',
    'audit_logs', 'settings', 'schema_versions'
  ]
  LOOP
    IF NOT EXISTS (
      SELECT 1 FROM information_schema.tables
      WHERE table_schema = 'public' AND table_name = v_tbl
    ) THEN
      v_missing := array_append(v_missing, v_tbl);
    END IF;
  END LOOP;

  IF array_length(v_missing, 1) IS NOT NULL THEN
    RAISE EXCEPTION 'Phase 3 preflight failed. Missing baseline tables: %', array_to_string(v_missing, ', ');
  END IF;
END;
$$;

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- ----------------------------------------------------------------------------
-- SECTION 1: ADDITIVE STAFF, TASK & SUPPORT TICKET TABLES (+ NOTIFICATION SCOPE)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.staff_profiles (
  user_id UUID PRIMARY KEY REFERENCES public.profiles(id) ON DELETE CASCADE,
  staff_code TEXT NOT NULL UNIQUE,
  first_name TEXT NOT NULL DEFAULT '',
  last_name TEXT NOT NULL DEFAULT '',
  mobile TEXT,
  avatar_url TEXT,
  designation TEXT NOT NULL DEFAULT 'Staff Member',
  department TEXT NOT NULL DEFAULT 'operations',
  manager_user_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  enforce_location_scope BOOLEAN NOT NULL DEFAULT FALSE,
  joining_date DATE DEFAULT CURRENT_DATE,
  status TEXT NOT NULL DEFAULT 'pending_activation'
    CHECK (status IN ('invited', 'pending_activation', 'active', 'suspended', 'deactivated')),
  last_activity_at TIMESTAMPTZ,
  admin_notes TEXT,
  created_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.staff_invitations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  staff_code TEXT NOT NULL,
  email TEXT NOT NULL,
  first_name TEXT NOT NULL DEFAULT '',
  last_name TEXT NOT NULL DEFAULT '',
  mobile TEXT,
  designation TEXT NOT NULL DEFAULT 'Staff Member',
  department TEXT NOT NULL DEFAULT 'operations',
  role_code TEXT NOT NULL REFERENCES public.roles(code) ON UPDATE CASCADE,
  location_ids UUID[] NOT NULL DEFAULT ARRAY[]::UUID[],
  permission_overrides JSONB NOT NULL DEFAULT '[]'::jsonb,
  admin_notes TEXT,
  token_hash TEXT NOT NULL UNIQUE,
  status TEXT NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'accepted', 'revoked', 'expired')),
  invited_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  accepted_user_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  expires_at TIMESTAMPTZ NOT NULL DEFAULT (NOW() + INTERVAL '7 days'),
  accepted_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.staff_permission_overrides (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  permission_id UUID NOT NULL REFERENCES public.permissions(id) ON DELETE CASCADE,
  effect TEXT NOT NULL CHECK (effect IN ('allow', 'deny')),
  reason TEXT NOT NULL DEFAULT '',
  updated_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (user_id, permission_id)
);

CREATE TABLE IF NOT EXISTS public.staff_location_assignments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  location_id UUID NOT NULL REFERENCES public.stock_locations(id) ON DELETE CASCADE,
  is_primary BOOLEAN NOT NULL DEFAULT FALSE,
  assigned_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (user_id, location_id)
);

CREATE TABLE IF NOT EXISTS public.staff_order_assignments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id UUID NOT NULL REFERENCES public.orders(id) ON DELETE CASCADE,
  assigned_to UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  assigned_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  stage TEXT NOT NULL DEFAULT 'processing'
    CHECK (stage IN ('processing', 'packing', 'dispatch', 'return_inspection', 'support', 'completed')),
  priority TEXT NOT NULL DEFAULT 'normal'
    CHECK (priority IN ('low', 'normal', 'high', 'urgent')),
  packing_checklist JSONB NOT NULL DEFAULT '[]'::jsonb,
  operational_notes TEXT,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  assigned_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  completed_at TIMESTAMPTZ,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_staff_order_active_unique
  ON public.staff_order_assignments (order_id) WHERE is_active = TRUE;

CREATE TABLE IF NOT EXISTS public.staff_tasks (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  task_ref TEXT NOT NULL UNIQUE,
  title TEXT NOT NULL,
  description TEXT NOT NULL DEFAULT '',
  category TEXT NOT NULL DEFAULT 'general'
    CHECK (category IN (
      'order_processing', 'product_packing', 'inventory_check', 'stock_receiving',
      'product_update', 'customer_support', 'shipment_prep', 'return_inspection', 'general'
    )),
  priority TEXT NOT NULL DEFAULT 'normal'
    CHECK (priority IN ('low', 'normal', 'high', 'urgent')),
  status TEXT NOT NULL DEFAULT 'assigned'
    CHECK (status IN ('pending', 'assigned', 'in_progress', 'blocked', 'completed', 'cancelled')),
  department TEXT NOT NULL DEFAULT 'operations',
  assigned_to UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  assigned_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  related_type TEXT CHECK (related_type IN ('order', 'product', 'inventory_movement', 'support_ticket', 'return', 'shipment')),
  related_id TEXT,
  due_at TIMESTAMPTZ,
  completed_at TIMESTAMPTZ,
  completion_notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.staff_task_history (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  task_id UUID NOT NULL REFERENCES public.staff_tasks(id) ON DELETE CASCADE,
  actor_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  from_status TEXT,
  to_status TEXT NOT NULL,
  note TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.support_tickets (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  ticket_ref TEXT NOT NULL UNIQUE,
  customer_id UUID REFERENCES public.customers(id) ON DELETE SET NULL,
  order_id UUID REFERENCES public.orders(id) ON DELETE SET NULL,
  subject TEXT NOT NULL,
  description TEXT NOT NULL,
  category TEXT NOT NULL DEFAULT 'general_enquiry'
    CHECK (category IN (
      'order_enquiry', 'delivery_issue', 'product_issue', 'payment_enquiry',
      'cancellation_request', 'return_request', 'exchange_request', 'general_enquiry'
    )),
  priority TEXT NOT NULL DEFAULT 'normal'
    CHECK (priority IN ('low', 'normal', 'high', 'urgent')),
  status TEXT NOT NULL DEFAULT 'open'
    CHECK (status IN ('open', 'assigned', 'in_progress', 'waiting_customer', 'escalated', 'resolved', 'closed')),
  assigned_to UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  resolution_summary TEXT,
  is_demo BOOLEAN NOT NULL DEFAULT FALSE,
  first_response_at TIMESTAMPTZ,
  resolved_at TIMESTAMPTZ,
  created_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.support_ticket_messages (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  ticket_id UUID NOT NULL REFERENCES public.support_tickets(id) ON DELETE CASCADE,
  sender_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  sender_type TEXT NOT NULL CHECK (sender_type IN ('customer', 'staff', 'owner', 'system')),
  is_internal_note BOOLEAN NOT NULL DEFAULT FALSE,
  body TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.support_ticket_history (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  ticket_id UUID NOT NULL REFERENCES public.support_tickets(id) ON DELETE CASCADE,
  actor_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  action TEXT NOT NULL,
  from_status TEXT,
  to_status TEXT,
  note TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS avatar_url TEXT;

ALTER TABLE public.roles
  ADD COLUMN IF NOT EXISTS is_active BOOLEAN NOT NULL DEFAULT TRUE;

ALTER TABLE public.notifications DROP CONSTRAINT IF EXISTS notifications_category_check;
ALTER TABLE public.notifications ADD CONSTRAINT notifications_category_check
  CHECK (category IN ('low_stock', 'order', 'return', 'seller', 'system', 'security', 'task', 'support'));

ALTER TABLE public.notifications
  ADD COLUMN IF NOT EXISTS recipient_user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE,
  ADD COLUMN IF NOT EXISTS is_read BOOLEAN NOT NULL DEFAULT FALSE,
  ADD COLUMN IF NOT EXISTS read_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS action_url TEXT;

CREATE INDEX IF NOT EXISTS idx_staff_profiles_status ON public.staff_profiles(status, department);
CREATE INDEX IF NOT EXISTS idx_staff_tasks_assigned ON public.staff_tasks(assigned_to, status, due_at);
CREATE INDEX IF NOT EXISTS idx_support_tickets_status ON public.support_tickets(status, assigned_to, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_support_ticket_msgs_ticket ON public.support_ticket_messages(ticket_id, created_at);
CREATE INDEX IF NOT EXISTS idx_notifications_recipient ON public.notifications(recipient_user_id, is_read, created_at DESC);

DROP TRIGGER IF EXISTS trg_staff_profiles_updated ON public.staff_profiles;
CREATE TRIGGER trg_staff_profiles_updated BEFORE UPDATE ON public.staff_profiles FOR EACH ROW EXECUTE FUNCTION public.touch_updated_at();
DROP TRIGGER IF EXISTS trg_staff_invitations_updated ON public.staff_invitations;
CREATE TRIGGER trg_staff_invitations_updated BEFORE UPDATE ON public.staff_invitations FOR EACH ROW EXECUTE FUNCTION public.touch_updated_at();
DROP TRIGGER IF EXISTS trg_staff_perm_overrides_updated ON public.staff_permission_overrides;
CREATE TRIGGER trg_staff_perm_overrides_updated BEFORE UPDATE ON public.staff_permission_overrides FOR EACH ROW EXECUTE FUNCTION public.touch_updated_at();
DROP TRIGGER IF EXISTS trg_staff_order_assign_updated ON public.staff_order_assignments;
CREATE TRIGGER trg_staff_order_assign_updated BEFORE UPDATE ON public.staff_order_assignments FOR EACH ROW EXECUTE FUNCTION public.touch_updated_at();
DROP TRIGGER IF EXISTS trg_staff_tasks_updated ON public.staff_tasks;
CREATE TRIGGER trg_staff_tasks_updated BEFORE UPDATE ON public.staff_tasks FOR EACH ROW EXECUTE FUNCTION public.touch_updated_at();
DROP TRIGGER IF EXISTS trg_support_tickets_updated ON public.support_tickets;
CREATE TRIGGER trg_support_tickets_updated BEFORE UPDATE ON public.support_tickets FOR EACH ROW EXECUTE FUNCTION public.touch_updated_at();

-- ----------------------------------------------------------------------------
-- SECTION 2: GRANULAR PERMISSIONS SEED & BACKFILL EXISTING STAFF PROFILES
-- ----------------------------------------------------------------------------
INSERT INTO public.permissions (code, description) VALUES
  ('dashboard:read', 'View personalised staff dashboard'),
  ('catalogue:create', 'Create draft products and variants'),
  ('catalogue:edit', 'Edit product descriptions, categories and media'),
  ('catalogue:publish', 'Publish approved products to the storefront'),
  ('catalogue:archive', 'Archive products safely without deleting history'),
  ('catalogue:cost_read', 'View supplier costs and purchase margin fields'),
  ('inventory:adjust', 'Record stock adjustments, physical counts and damage reports'),
  ('inventory:transfer', 'Transfer stock atomically across warehouse locations'),
  ('inventory:receive', 'Receive purchase orders into stock locations'),
  ('inventory:approve', 'Approve high-variance stock adjustments'),
  ('orders:process', 'Begin processing and pick items for confirmed orders'),
  ('orders:assign', 'Assign or reassign orders to staff members'),
  ('orders:pack', 'Complete packing checklists and mark ready for dispatch'),
  ('orders:cancel', 'Cancel eligible pre-dispatch orders with audit reason'),
  ('shipments:read', 'View dispatch queue, shipments and tracking history'),
  ('shipments:create', 'Create manual shipments for packed eligible orders'),
  ('shipments:update', 'Update tracking events and delivery statuses'),
  ('customers:contact_read', 'View unmasked customer email, phone and delivery contacts'),
  ('customers:edit', 'Update non-sensitive customer operational notes'),
  ('support:read', 'View support tickets and customer-staff conversation history'),
  ('support:create', 'Create support tickets for customer enquiries'),
  ('support:respond', 'Reply to customers and add internal staff notes on tickets'),
  ('support:resolve', 'Resolve, close or escalate support tickets'),
  ('returns:read', 'View return and exchange requests'),
  ('returns:inspect', 'Record physical receipt and return item inspection condition'),
  ('returns:approve', 'Approve or reject operational return eligibility'),
  ('tasks:read', 'View assigned operational tasks'),
  ('tasks:assign', 'Create and assign/reassign operational tasks'),
  ('tasks:update', 'Update status and completion notes on assigned tasks'),
  ('reports:self_read', 'View own operational performance metrics'),
  ('reports:team_read', 'View team operational workload and performance summaries'),
  ('reports:export', 'Export formula-safe operational CSV summaries'),
  ('staff:manage', 'Create staff invitations, edit staff details and set overrides'),
  ('finance:verify_payment', 'Owner-only approval/rejection of manual UPI UTR submissions'),
  ('finance:refund', 'Owner-only refund authorization and credit notes')
ON CONFLICT (code) DO NOTHING;

-- Assign owner all permissions
INSERT INTO public.role_permissions (role_id, permission_id)
SELECT r.id, p.id FROM public.roles r CROSS JOIN public.permissions p WHERE r.code = 'owner'
ON CONFLICT DO NOTHING;

-- Harden staff_orders: remove financial mutation rights if previously relying on broad orders:write
-- Grant granular non-financial operational permissions per staff role (additive & non-destructive)
INSERT INTO public.role_permissions (role_id, permission_id)
SELECT r.id, p.id FROM public.roles r JOIN public.permissions p ON p.code IN (
  'dashboard:read','catalogue:read','catalogue:create','catalogue:edit','catalogue:publish','catalogue:archive',
  'inventory:read','inventory:adjust','inventory:transfer','inventory:receive','inventory:approve',
  'orders:read','orders:process','orders:assign','orders:pack','orders:cancel',
  'shipments:read','shipments:create','shipments:update',
  'customers:read','customers:contact_read','customers:edit',
  'support:read','support:create','support:respond','support:resolve',
  'returns:read','returns:inspect','returns:approve',
  'tasks:read','tasks:assign','tasks:update',
  'reports:self_read','reports:team_read','reports:export','reviews:moderate'
) WHERE r.code = 'staff_manager'
ON CONFLICT DO NOTHING;

INSERT INTO public.role_permissions (role_id, permission_id)
SELECT r.id, p.id FROM public.roles r JOIN public.permissions p ON p.code IN (
  'dashboard:read','catalogue:read','catalogue:create','catalogue:edit',
  'inventory:read','inventory:adjust','inventory:transfer','inventory:receive',
  'tasks:read','tasks:update','reports:self_read'
) WHERE r.code = 'staff_inventory'
ON CONFLICT DO NOTHING;

INSERT INTO public.role_permissions (role_id, permission_id)
SELECT r.id, p.id FROM public.roles r JOIN public.permissions p ON p.code IN (
  'dashboard:read','catalogue:read','inventory:read',
  'orders:read','orders:process','orders:pack',
  'shipments:read','shipments:create','shipments:update',
  'customers:read','returns:read','returns:inspect',
  'tasks:read','tasks:update','reports:self_read'
) WHERE r.code = 'staff_orders'
ON CONFLICT DO NOTHING;

INSERT INTO public.role_permissions (role_id, permission_id)
SELECT r.id, p.id FROM public.roles r JOIN public.permissions p ON p.code IN (
  'dashboard:read','catalogue:read','orders:read','shipments:read',
  'customers:read','customers:contact_read',
  'support:read','support:create','support:respond','support:resolve',
  'returns:read','tasks:read','tasks:update','reports:self_read','reviews:moderate'
) WHERE r.code = 'staff_support'
ON CONFLICT DO NOTHING;

-- Backfill active staff_profiles for existing owner/staff users so Phase 1/2 access stays unbroken
INSERT INTO public.staff_profiles (user_id, staff_code, first_name, last_name, designation, department, status)
SELECT
  p.id,
  'STF-' || UPPER(SUBSTRING(REPLACE(p.id::text, '-', ''), 1, 6)),
  COALESCE(NULLIF(split_part(p.full_name, ' ', 1), ''), 'SEEKIN'),
  COALESCE(NULLIF(trim(substring(p.full_name FROM length(split_part(p.full_name, ' ', 1)) + 2)), ''), 'Staff'),
  CASE WHEN EXISTS (SELECT 1 FROM public.user_roles ur2 JOIN public.roles r2 ON r2.id = ur2.role_id WHERE ur2.user_id = p.id AND r2.code = 'owner' AND ur2.is_active)
    THEN 'Founder & Store Owner' ELSE 'Operations Staff' END,
  'operations',
  CASE WHEN p.is_active THEN 'active' ELSE 'suspended' END
FROM public.profiles p
WHERE EXISTS (
  SELECT 1 FROM public.user_roles ur
  JOIN public.roles r ON r.id = ur.role_id
  WHERE ur.user_id = p.id AND ur.is_active = TRUE
    AND (r.code IN ('owner','staff_manager','staff_inventory','staff_orders','staff_support') OR r.is_system = FALSE)
)
ON CONFLICT (user_id) DO NOTHING;

-- ----------------------------------------------------------------------------
-- SECTION 3: RBAC HARDENING, PROFILE COLUMN PROTECTION & OVERRIDE EVALUATOR
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.protect_profile_privileged_columns()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
BEGIN
  IF current_setting('app.bypass_profile_guard', TRUE) = 'true' THEN
    RETURN NEW;
  END IF;

  IF NEW.is_active IS DISTINCT FROM OLD.is_active OR NEW.email IS DISTINCT FROM OLD.email THEN
    IF NOT (public.app_has_role('owner') OR auth.role() = 'service_role') THEN
      RAISE EXCEPTION 'Forbidden: only Owner may modify profile active status or account email';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_protect_profile_privileged_columns ON public.profiles;
CREATE TRIGGER trg_protect_profile_privileged_columns
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.protect_profile_privileged_columns();

REVOKE UPDATE ON public.profiles FROM authenticated;
GRANT UPDATE (full_name, phone, avatar_url, preferred_theme, preferred_locale) ON public.profiles TO authenticated;

CREATE OR REPLACE FUNCTION public.app_is_staff_active(p_uid UUID DEFAULT auth.uid())
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.profiles p
    JOIN public.user_roles ur ON ur.user_id = p.id AND ur.is_active = TRUE
    JOIN public.roles r ON r.id = ur.role_id
    LEFT JOIN public.staff_profiles sp ON sp.user_id = p.id
    WHERE p.id = p_uid
      AND p.is_active = TRUE
      AND (
        r.code = 'owner'
        OR (
          (r.code LIKE 'staff_%' OR r.is_system = FALSE)
          AND (sp.user_id IS NULL OR sp.status = 'active')
        )
      )
  );
$$;

CREATE OR REPLACE FUNCTION public.app_has_role(p_role_code TEXT)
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
    LEFT JOIN public.staff_profiles sp ON sp.user_id = p.id
    WHERE ur.user_id = auth.uid()
      AND ur.is_active = TRUE
      AND p.is_active = TRUE
      AND r.code = p_role_code
      AND (
        r.code IN ('owner', 'customer', 'seller', 'b2b_buyer')
        OR sp.user_id IS NULL
        OR sp.status = 'active'
      )
  );
$$;

CREATE OR REPLACE FUNCTION public.app_has_permission(p_perm_code TEXT)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_is_active BOOLEAN := FALSE;
  v_sp_status TEXT;
  v_is_owner BOOLEAN := FALSE;
  v_override TEXT;
  v_role_has BOOLEAN := FALSE;
  v_owner_only BOOLEAN := p_perm_code IN (
    'governance:manage', 'settings:write', 'finance:verify_payment', 'finance:refund', 'staff:manage'
  );
BEGIN
  IF v_uid IS NULL OR p_perm_code IS NULL THEN
    RETURN FALSE;
  END IF;

  SELECT p.is_active, sp.status
  INTO v_is_active, v_sp_status
  FROM public.profiles p
  LEFT JOIN public.staff_profiles sp ON sp.user_id = p.id
  WHERE p.id = v_uid;

  IF NOT COALESCE(v_is_active, FALSE) THEN
    RETURN FALSE;
  END IF;

  SELECT EXISTS (
    SELECT 1 FROM public.user_roles ur
    JOIN public.roles r ON r.id = ur.role_id
    WHERE ur.user_id = v_uid AND ur.is_active = TRUE AND r.code = 'owner'
  ) INTO v_is_owner;

  IF v_is_owner THEN
    RETURN TRUE;
  END IF;

  -- Non-owner staff lifecycle block
  IF v_sp_status IS NOT NULL AND v_sp_status <> 'active' THEN
    RETURN FALSE;
  END IF;

  -- Protected owner-only capabilities cannot be granted by overrides to non-owners
  IF v_owner_only THEN
    RETURN FALSE;
  END IF;

  -- Explicit per-user override takes precedence (deny overrides allow & role)
  SELECT spo.effect INTO v_override
  FROM public.staff_permission_overrides spo
  JOIN public.permissions perm ON perm.id = spo.permission_id
  WHERE spo.user_id = v_uid AND perm.code = p_perm_code;

  IF v_override = 'deny' THEN
    RETURN FALSE;
  ELSIF v_override = 'allow' THEN
    RETURN TRUE;
  END IF;

  SELECT EXISTS (
    SELECT 1
    FROM public.user_roles ur
    JOIN public.roles r ON r.id = ur.role_id
    JOIN public.role_permissions rp ON rp.role_id = r.id
    JOIN public.permissions perm ON perm.id = rp.permission_id
    WHERE ur.user_id = v_uid
      AND ur.is_active = TRUE
      AND perm.code = p_perm_code
      AND (r.code LIKE 'staff_%' OR r.is_system = FALSE)
  ) INTO v_role_has;

  RETURN COALESCE(v_role_has, FALSE);
END;
$$;

-- ----------------------------------------------------------------------------
-- SECTION 4: RLS HARDENING (SPLIT FOR ALL -> EXPLICIT SELECT/INSERT/UPDATE/DELETE)
-- ----------------------------------------------------------------------------
-- Replace vulnerable FOR ALL policies where USING checked ':read' (allowing DELETE)
DROP POLICY IF EXISTS brands_admin_all ON public.brands;
DROP POLICY IF EXISTS categories_admin_all ON public.categories;
DROP POLICY IF EXISTS product_types_admin_all ON public.product_types;
DROP POLICY IF EXISTS activities_admin_all ON public.activities;
DROP POLICY IF EXISTS size_charts_admin_all ON public.size_charts;
DROP POLICY IF EXISTS option_types_admin_all ON public.option_types;
DROP POLICY IF EXISTS option_values_admin_all ON public.option_values;
DROP POLICY IF EXISTS products_admin_all ON public.products;
DROP POLICY IF EXISTS product_categories_admin_all ON public.product_categories;
DROP POLICY IF EXISTS product_activities_admin_all ON public.product_activities;
DROP POLICY IF EXISTS variants_admin_all ON public.variants;
DROP POLICY IF EXISTS variant_options_admin_all ON public.variant_options;
DROP POLICY IF EXISTS product_media_admin_all ON public.product_media;
DROP POLICY IF EXISTS import_jobs_admin_all ON public.import_jobs;
DROP POLICY IF EXISTS suppliers_admin_all ON public.suppliers;
DROP POLICY IF EXISTS variant_suppliers_admin_all ON public.variant_suppliers;
DROP POLICY IF EXISTS stock_locations_admin_all ON public.stock_locations;
DROP POLICY IF EXISTS purchases_admin_all ON public.purchases;
DROP POLICY IF EXISTS purchase_items_admin_all ON public.purchase_items;
DROP POLICY IF EXISTS tax_classes_admin_all ON public.tax_classes;
DROP POLICY IF EXISTS tax_rates_admin_all ON public.tax_rates;
DROP POLICY IF EXISTS price_tiers_admin_all ON public.price_tiers;
DROP POLICY IF EXISTS promotions_admin_all ON public.promotions;
DROP POLICY IF EXISTS promotion_scopes_admin_all ON public.promotion_scopes;
DROP POLICY IF EXISTS customers_admin_all ON public.customers;
DROP POLICY IF EXISTS addresses_admin_all ON public.addresses;
DROP POLICY IF EXISTS business_accounts_admin_all ON public.business_accounts;
DROP POLICY IF EXISTS orders_admin_all ON public.orders;
DROP POLICY IF EXISTS order_addresses_admin_all ON public.order_addresses;
DROP POLICY IF EXISTS fulfilment_groups_admin_all ON public.fulfilment_groups;
DROP POLICY IF EXISTS order_items_admin_all ON public.order_items;
DROP POLICY IF EXISTS payment_records_admin_all ON public.payment_records;
DROP POLICY IF EXISTS shipments_admin_all ON public.shipments;
DROP POLICY IF EXISTS tracking_events_admin_all ON public.tracking_events;
DROP POLICY IF EXISTS returns_admin_all ON public.returns;
DROP POLICY IF EXISTS return_items_admin_all ON public.return_items;
DROP POLICY IF EXISTS exchanges_admin_all ON public.exchanges;
DROP POLICY IF EXISTS invoices_admin_all ON public.invoices;
DROP POLICY IF EXISTS invoice_items_admin_all ON public.invoice_items;
DROP POLICY IF EXISTS credit_notes_admin_all ON public.credit_notes;
DROP POLICY IF EXISTS expenses_admin_all ON public.expenses;
DROP POLICY IF EXISTS reconciliation_records_admin_all ON public.reconciliation_records;
DROP POLICY IF EXISTS sellers_admin_all ON public.sellers;
DROP POLICY IF EXISTS seller_applications_admin_all ON public.seller_applications;
DROP POLICY IF EXISTS listing_approvals_admin_all ON public.listing_approvals;
DROP POLICY IF EXISTS seller_disputes_admin_all ON public.seller_disputes;
DROP POLICY IF EXISTS reviews_admin_all ON public.reviews;
DROP POLICY IF EXISTS banners_admin_all ON public.banners;
DROP POLICY IF EXISTS content_sections_admin_all ON public.content_sections;
DROP POLICY IF EXISTS serviceable_pincodes_admin_all ON public.serviceable_pincodes;
DROP POLICY IF EXISTS settings_admin_all ON public.settings;
DROP POLICY IF EXISTS notifications_admin_all ON public.notifications;
DROP POLICY IF EXISTS seekin_private_docs_admin_all ON storage.objects;

-- Helper block: create split SELECT / INSERT / UPDATE / DELETE policies cleanly
DO $$
DECLARE
  v_cat TEXT;
BEGIN
  FOREACH v_cat IN ARRAY ARRAY[
    'brands','categories','product_types','activities','size_charts',
    'option_types','option_values','products','product_categories',
    'product_activities','variants','variant_options','product_media','import_jobs'
  ]
  LOOP
    EXECUTE format('DROP POLICY IF EXISTS %I ON public.%I', v_cat || '_staff_select', v_cat);
    EXECUTE format('CREATE POLICY %I ON public.%I FOR SELECT TO authenticated USING (public.app_has_permission(''catalogue:read''))', v_cat || '_staff_select', v_cat);
    EXECUTE format('DROP POLICY IF EXISTS %I ON public.%I', v_cat || '_staff_insert', v_cat);
    EXECUTE format('CREATE POLICY %I ON public.%I FOR INSERT TO authenticated WITH CHECK ((public.app_has_permission(''catalogue:write'') OR public.app_has_permission(''catalogue:create'') OR public.app_has_permission(''catalogue:edit'')) AND public.app_is_mfa_verified())', v_cat || '_staff_insert', v_cat);
    EXECUTE format('DROP POLICY IF EXISTS %I ON public.%I', v_cat || '_staff_update', v_cat);
    EXECUTE format('CREATE POLICY %I ON public.%I FOR UPDATE TO authenticated USING ((public.app_has_permission(''catalogue:write'') OR public.app_has_permission(''catalogue:edit'') OR public.app_has_permission(''catalogue:publish'') OR public.app_has_permission(''catalogue:archive'')) AND public.app_is_mfa_verified()) WITH CHECK ((public.app_has_permission(''catalogue:write'') OR public.app_has_permission(''catalogue:edit'') OR public.app_has_permission(''catalogue:publish'') OR public.app_has_permission(''catalogue:archive'')) AND public.app_is_mfa_verified())', v_cat || '_staff_update', v_cat);
    -- Direct DELETE restricted to Owner only
    EXECUTE format('DROP POLICY IF EXISTS %I ON public.%I', v_cat || '_owner_delete', v_cat);
    EXECUTE format('CREATE POLICY %I ON public.%I FOR DELETE TO authenticated USING (public.app_has_role(''owner'') AND public.app_is_mfa_verified())', v_cat || '_owner_delete', v_cat);
  END LOOP;
END;
$$;

-- Inventory tables (read + owner/write separated; no direct DELETE)
DROP POLICY IF EXISTS stock_locations_staff_select ON public.stock_locations;
CREATE POLICY stock_locations_staff_select ON public.stock_locations FOR SELECT TO authenticated USING (public.app_has_permission('inventory:read'));
DROP POLICY IF EXISTS stock_locations_admin_write ON public.stock_locations;
CREATE POLICY stock_locations_admin_write ON public.stock_locations FOR INSERT TO authenticated WITH CHECK (public.app_has_permission('inventory:write') AND public.app_is_mfa_verified());
DROP POLICY IF EXISTS stock_locations_admin_update ON public.stock_locations;
CREATE POLICY stock_locations_admin_update ON public.stock_locations FOR UPDATE TO authenticated USING (public.app_has_permission('inventory:write') AND public.app_is_mfa_verified()) WITH CHECK (public.app_has_permission('inventory:write') AND public.app_is_mfa_verified());

DROP POLICY IF EXISTS suppliers_owner_or_cost_select ON public.suppliers;
CREATE POLICY suppliers_owner_or_cost_select ON public.suppliers FOR SELECT TO authenticated USING (public.app_has_role('owner') OR public.app_has_permission('catalogue:cost_read'));
DROP POLICY IF EXISTS suppliers_admin_insert ON public.suppliers;
CREATE POLICY suppliers_admin_insert ON public.suppliers FOR INSERT TO authenticated WITH CHECK (public.app_has_role('owner') AND public.app_is_mfa_verified());
DROP POLICY IF EXISTS suppliers_admin_update ON public.suppliers;
CREATE POLICY suppliers_admin_update ON public.suppliers FOR UPDATE TO authenticated USING (public.app_has_role('owner') AND public.app_is_mfa_verified()) WITH CHECK (public.app_has_role('owner') AND public.app_is_mfa_verified());

DROP POLICY IF EXISTS variant_suppliers_cost_select ON public.variant_suppliers;
CREATE POLICY variant_suppliers_cost_select ON public.variant_suppliers FOR SELECT TO authenticated USING (public.app_has_role('owner') OR public.app_has_permission('catalogue:cost_read'));
DROP POLICY IF EXISTS variant_suppliers_admin_insert ON public.variant_suppliers;
CREATE POLICY variant_suppliers_admin_insert ON public.variant_suppliers FOR INSERT TO authenticated WITH CHECK (public.app_has_role('owner') AND public.app_is_mfa_verified());
DROP POLICY IF EXISTS variant_suppliers_admin_update ON public.variant_suppliers;
CREATE POLICY variant_suppliers_admin_update ON public.variant_suppliers FOR UPDATE TO authenticated USING (public.app_has_role('owner') AND public.app_is_mfa_verified()) WITH CHECK (public.app_has_role('owner') AND public.app_is_mfa_verified());

DROP POLICY IF EXISTS purchases_staff_select ON public.purchases;
CREATE POLICY purchases_staff_select ON public.purchases FOR SELECT TO authenticated USING (public.app_has_permission('inventory:read') OR public.app_has_permission('inventory:receive'));
DROP POLICY IF EXISTS purchases_admin_insert ON public.purchases;
CREATE POLICY purchases_admin_insert ON public.purchases FOR INSERT TO authenticated WITH CHECK (public.app_has_permission('inventory:write') AND public.app_is_mfa_verified());
DROP POLICY IF EXISTS purchases_admin_update ON public.purchases;
CREATE POLICY purchases_admin_update ON public.purchases FOR UPDATE TO authenticated USING ((public.app_has_permission('inventory:write') OR public.app_has_permission('inventory:receive')) AND public.app_is_mfa_verified()) WITH CHECK ((public.app_has_permission('inventory:write') OR public.app_has_permission('inventory:receive')) AND public.app_is_mfa_verified());

DROP POLICY IF EXISTS purchase_items_staff_select ON public.purchase_items;
CREATE POLICY purchase_items_staff_select ON public.purchase_items FOR SELECT TO authenticated USING (public.app_has_permission('inventory:read') OR public.app_has_permission('inventory:receive'));
DROP POLICY IF EXISTS purchase_items_admin_insert ON public.purchase_items;
CREATE POLICY purchase_items_admin_insert ON public.purchase_items FOR INSERT TO authenticated WITH CHECK (public.app_has_permission('inventory:write') AND public.app_is_mfa_verified());
DROP POLICY IF EXISTS purchase_items_admin_update ON public.purchase_items;
CREATE POLICY purchase_items_admin_update ON public.purchase_items FOR UPDATE TO authenticated USING ((public.app_has_permission('inventory:write') OR public.app_has_permission('inventory:receive')) AND public.app_is_mfa_verified()) WITH CHECK ((public.app_has_permission('inventory:write') OR public.app_has_permission('inventory:receive')) AND public.app_is_mfa_verified());

-- Pricing & tax (read separated from write; no direct DELETE by non-owner)
DROP POLICY IF EXISTS tax_classes_admin_select ON public.tax_classes;
CREATE POLICY tax_classes_admin_select ON public.tax_classes FOR SELECT TO authenticated USING (public.app_has_permission('pricing:read') OR public.app_has_permission('catalogue:read'));
DROP POLICY IF EXISTS tax_classes_admin_write ON public.tax_classes;
CREATE POLICY tax_classes_admin_write ON public.tax_classes FOR INSERT TO authenticated WITH CHECK (public.app_has_permission('pricing:write') AND public.app_is_mfa_verified());
DROP POLICY IF EXISTS tax_classes_admin_update ON public.tax_classes;
CREATE POLICY tax_classes_admin_update ON public.tax_classes FOR UPDATE TO authenticated USING (public.app_has_permission('pricing:write') AND public.app_is_mfa_verified()) WITH CHECK (public.app_has_permission('pricing:write') AND public.app_is_mfa_verified());

DROP POLICY IF EXISTS tax_rates_admin_select ON public.tax_rates;
CREATE POLICY tax_rates_admin_select ON public.tax_rates FOR SELECT TO authenticated USING (public.app_has_permission('pricing:read') OR public.app_has_permission('finance:read'));
DROP POLICY IF EXISTS tax_rates_admin_write ON public.tax_rates;
CREATE POLICY tax_rates_admin_write ON public.tax_rates FOR INSERT TO authenticated WITH CHECK (public.app_has_permission('pricing:write') AND public.app_is_mfa_verified());
DROP POLICY IF EXISTS tax_rates_admin_update ON public.tax_rates;
CREATE POLICY tax_rates_admin_update ON public.tax_rates FOR UPDATE TO authenticated USING (public.app_has_permission('pricing:write') AND public.app_is_mfa_verified()) WITH CHECK (public.app_has_permission('pricing:write') AND public.app_is_mfa_verified());

DROP POLICY IF EXISTS price_tiers_admin_select ON public.price_tiers;
CREATE POLICY price_tiers_admin_select ON public.price_tiers FOR SELECT TO authenticated USING (public.app_has_permission('pricing:read') OR public.app_has_permission('catalogue:read'));
DROP POLICY IF EXISTS price_tiers_admin_write ON public.price_tiers;
CREATE POLICY price_tiers_admin_write ON public.price_tiers FOR INSERT TO authenticated WITH CHECK (public.app_has_permission('pricing:write') AND public.app_is_mfa_verified());
DROP POLICY IF EXISTS price_tiers_admin_update ON public.price_tiers;
CREATE POLICY price_tiers_admin_update ON public.price_tiers FOR UPDATE TO authenticated USING (public.app_has_permission('pricing:write') AND public.app_is_mfa_verified()) WITH CHECK (public.app_has_permission('pricing:write') AND public.app_is_mfa_verified());

DROP POLICY IF EXISTS promotions_admin_select ON public.promotions;
CREATE POLICY promotions_admin_select ON public.promotions FOR SELECT TO authenticated USING (public.app_has_permission('pricing:read') OR public.app_has_permission('orders:read'));
DROP POLICY IF EXISTS promotions_admin_write ON public.promotions;
CREATE POLICY promotions_admin_write ON public.promotions FOR INSERT TO authenticated WITH CHECK (public.app_has_permission('pricing:write') AND public.app_is_mfa_verified());
DROP POLICY IF EXISTS promotions_admin_update ON public.promotions;
CREATE POLICY promotions_admin_update ON public.promotions FOR UPDATE TO authenticated USING (public.app_has_permission('pricing:write') AND public.app_is_mfa_verified()) WITH CHECK (public.app_has_permission('pricing:write') AND public.app_is_mfa_verified());

DROP POLICY IF EXISTS promotion_scopes_admin_select ON public.promotion_scopes;
CREATE POLICY promotion_scopes_admin_select ON public.promotion_scopes FOR SELECT TO authenticated USING (public.app_has_permission('pricing:read'));
DROP POLICY IF EXISTS promotion_scopes_admin_write ON public.promotion_scopes;
CREATE POLICY promotion_scopes_admin_write ON public.promotion_scopes FOR INSERT TO authenticated WITH CHECK (public.app_has_permission('pricing:write') AND public.app_is_mfa_verified());
DROP POLICY IF EXISTS promotion_scopes_admin_update ON public.promotion_scopes;
CREATE POLICY promotion_scopes_admin_update ON public.promotion_scopes FOR UPDATE TO authenticated USING (public.app_has_permission('pricing:write') AND public.app_is_mfa_verified()) WITH CHECK (public.app_has_permission('pricing:write') AND public.app_is_mfa_verified());

-- Customers (masked via RPCs; unmasked contact select requires customers:contact_read or owner)
DROP POLICY IF EXISTS customers_staff_select ON public.customers;
CREATE POLICY customers_staff_select ON public.customers FOR SELECT TO authenticated USING (public.app_has_role('owner') OR public.app_has_permission('customers:contact_read'));
DROP POLICY IF EXISTS customers_admin_update ON public.customers;
CREATE POLICY customers_admin_update ON public.customers FOR UPDATE TO authenticated USING ((public.app_has_permission('customers:write') OR public.app_has_permission('customers:edit')) AND public.app_is_mfa_verified()) WITH CHECK ((public.app_has_permission('customers:write') OR public.app_has_permission('customers:edit')) AND public.app_is_mfa_verified());
DROP POLICY IF EXISTS addresses_staff_select ON public.addresses;
CREATE POLICY addresses_staff_select ON public.addresses FOR SELECT TO authenticated USING (public.app_has_role('owner') OR public.app_has_permission('customers:contact_read') OR public.app_has_permission('orders:read'));
DROP POLICY IF EXISTS business_accounts_staff_select ON public.business_accounts;
CREATE POLICY business_accounts_staff_select ON public.business_accounts FOR SELECT TO authenticated USING (public.app_has_role('owner') OR public.app_has_permission('customers:read'));
DROP POLICY IF EXISTS business_accounts_admin_update ON public.business_accounts;
CREATE POLICY business_accounts_admin_update ON public.business_accounts FOR UPDATE TO authenticated USING (public.app_has_permission('customers:write') AND public.app_is_mfa_verified()) WITH CHECK (public.app_has_permission('customers:write') AND public.app_is_mfa_verified());

-- Orders, shipments, returns (separated SELECT / INSERT / UPDATE; ZERO DELETE allowed)
DROP POLICY IF EXISTS orders_staff_select ON public.orders;
CREATE POLICY orders_staff_select ON public.orders FOR SELECT TO authenticated USING (public.app_has_permission('orders:read'));
DROP POLICY IF EXISTS orders_admin_update ON public.orders;
CREATE POLICY orders_admin_update ON public.orders FOR UPDATE TO authenticated USING ((public.app_has_permission('orders:write') OR public.app_has_permission('orders:process') OR public.app_has_permission('orders:pack') OR public.app_has_permission('orders:cancel')) AND public.app_is_mfa_verified()) WITH CHECK ((public.app_has_permission('orders:write') OR public.app_has_permission('orders:process') OR public.app_has_permission('orders:pack') OR public.app_has_permission('orders:cancel')) AND public.app_is_mfa_verified());
DROP POLICY IF EXISTS order_addresses_staff_select ON public.order_addresses;
CREATE POLICY order_addresses_staff_select ON public.order_addresses FOR SELECT TO authenticated USING (public.app_has_permission('orders:read'));
DROP POLICY IF EXISTS fulfilment_groups_staff_select ON public.fulfilment_groups;
CREATE POLICY fulfilment_groups_staff_select ON public.fulfilment_groups FOR SELECT TO authenticated USING (public.app_has_permission('orders:read'));
DROP POLICY IF EXISTS order_items_staff_select ON public.order_items;
CREATE POLICY order_items_staff_select ON public.order_items FOR SELECT TO authenticated USING (public.app_has_permission('orders:read'));

DROP POLICY IF EXISTS shipments_staff_select ON public.shipments;
CREATE POLICY shipments_staff_select ON public.shipments FOR SELECT TO authenticated USING (public.app_has_permission('orders:read') OR public.app_has_permission('shipments:read'));
DROP POLICY IF EXISTS shipments_staff_insert ON public.shipments;
CREATE POLICY shipments_staff_insert ON public.shipments FOR INSERT TO authenticated WITH CHECK ((public.app_has_permission('shipments:create') OR public.app_has_permission('orders:write')) AND public.app_is_mfa_verified());
DROP POLICY IF EXISTS shipments_staff_update ON public.shipments;
CREATE POLICY shipments_staff_update ON public.shipments FOR UPDATE TO authenticated USING ((public.app_has_permission('shipments:update') OR public.app_has_permission('orders:write')) AND public.app_is_mfa_verified()) WITH CHECK ((public.app_has_permission('shipments:update') OR public.app_has_permission('orders:write')) AND public.app_is_mfa_verified());

DROP POLICY IF EXISTS tracking_events_staff_select ON public.tracking_events;
CREATE POLICY tracking_events_staff_select ON public.tracking_events FOR SELECT TO authenticated USING (public.app_has_permission('orders:read') OR public.app_has_permission('shipments:read'));
DROP POLICY IF EXISTS tracking_events_staff_insert ON public.tracking_events;
CREATE POLICY tracking_events_staff_insert ON public.tracking_events FOR INSERT TO authenticated WITH CHECK ((public.app_has_permission('shipments:update') OR public.app_has_permission('orders:write')) AND public.app_is_mfa_verified());

DROP POLICY IF EXISTS returns_staff_select ON public.returns;
CREATE POLICY returns_staff_select ON public.returns FOR SELECT TO authenticated USING (public.app_has_permission('returns:read') OR public.app_has_permission('orders:read'));
DROP POLICY IF EXISTS returns_staff_update ON public.returns;
CREATE POLICY returns_staff_update ON public.returns FOR UPDATE TO authenticated USING ((public.app_has_permission('returns:inspect') OR public.app_has_permission('returns:approve') OR public.app_has_permission('orders:write')) AND public.app_is_mfa_verified()) WITH CHECK ((public.app_has_permission('returns:inspect') OR public.app_has_permission('returns:approve') OR public.app_has_permission('orders:write')) AND public.app_is_mfa_verified());
DROP POLICY IF EXISTS return_items_staff_select ON public.return_items;
CREATE POLICY return_items_staff_select ON public.return_items FOR SELECT TO authenticated USING (public.app_has_permission('returns:read') OR public.app_has_permission('orders:read'));
DROP POLICY IF EXISTS return_items_staff_update ON public.return_items;
CREATE POLICY return_items_staff_update ON public.return_items FOR UPDATE TO authenticated USING ((public.app_has_permission('returns:inspect') OR public.app_has_permission('returns:approve') OR public.app_has_permission('orders:write')) AND public.app_is_mfa_verified()) WITH CHECK ((public.app_has_permission('returns:inspect') OR public.app_has_permission('returns:approve') OR public.app_has_permission('orders:write')) AND public.app_is_mfa_verified());
DROP POLICY IF EXISTS exchanges_staff_select ON public.exchanges;
CREATE POLICY exchanges_staff_select ON public.exchanges FOR SELECT TO authenticated USING (public.app_has_permission('returns:read') OR public.app_has_permission('orders:read'));
DROP POLICY IF EXISTS exchanges_staff_update ON public.exchanges;
CREATE POLICY exchanges_staff_update ON public.exchanges FOR UPDATE TO authenticated USING ((public.app_has_permission('returns:inspect') OR public.app_has_permission('returns:approve') OR public.app_has_permission('orders:write')) AND public.app_is_mfa_verified()) WITH CHECK ((public.app_has_permission('returns:inspect') OR public.app_has_permission('returns:approve') OR public.app_has_permission('orders:write')) AND public.app_is_mfa_verified());

-- Financial & payment tables strictly separated from staff order processing
DROP POLICY IF EXISTS payment_records_finance_select ON public.payment_records;
CREATE POLICY payment_records_finance_select ON public.payment_records FOR SELECT TO authenticated USING (public.app_has_role('owner') OR public.app_has_permission('finance:read') OR public.app_has_permission('finance:verify_payment'));
DROP POLICY IF EXISTS payment_records_owner_update ON public.payment_records;
CREATE POLICY payment_records_owner_update ON public.payment_records FOR UPDATE TO authenticated USING ((public.app_has_role('owner') OR public.app_has_permission('finance:verify_payment')) AND public.app_is_mfa_verified()) WITH CHECK ((public.app_has_role('owner') OR public.app_has_permission('finance:verify_payment')) AND public.app_is_mfa_verified());
DROP POLICY IF EXISTS invoices_admin_select ON public.invoices;
CREATE POLICY invoices_admin_select ON public.invoices FOR SELECT TO authenticated USING (public.app_has_permission('finance:read') OR public.app_has_permission('orders:read'));
DROP POLICY IF EXISTS invoice_items_admin_select ON public.invoice_items;
CREATE POLICY invoice_items_admin_select ON public.invoice_items FOR SELECT TO authenticated USING (public.app_has_permission('finance:read') OR public.app_has_permission('orders:read'));
DROP POLICY IF EXISTS credit_notes_finance_select ON public.credit_notes;
CREATE POLICY credit_notes_finance_select ON public.credit_notes FOR SELECT TO authenticated USING (public.app_has_role('owner') OR public.app_has_permission('finance:read'));
DROP POLICY IF EXISTS expenses_finance_select ON public.expenses;
CREATE POLICY expenses_finance_select ON public.expenses FOR SELECT TO authenticated USING (public.app_has_role('owner') OR public.app_has_permission('finance:read'));
DROP POLICY IF EXISTS expenses_finance_write ON public.expenses;
CREATE POLICY expenses_finance_write ON public.expenses FOR INSERT TO authenticated WITH CHECK (public.app_has_permission('finance:write') AND public.app_is_mfa_verified());
DROP POLICY IF EXISTS expenses_finance_update ON public.expenses;
CREATE POLICY expenses_finance_update ON public.expenses FOR UPDATE TO authenticated USING (public.app_has_permission('finance:write') AND public.app_is_mfa_verified()) WITH CHECK (public.app_has_permission('finance:write') AND public.app_is_mfa_verified());
DROP POLICY IF EXISTS reconciliation_records_finance_select ON public.reconciliation_records;
CREATE POLICY reconciliation_records_finance_select ON public.reconciliation_records FOR SELECT TO authenticated USING (public.app_has_role('owner') OR public.app_has_permission('finance:read'));
DROP POLICY IF EXISTS reconciliation_records_finance_write ON public.reconciliation_records;
CREATE POLICY reconciliation_records_finance_write ON public.reconciliation_records FOR INSERT TO authenticated WITH CHECK (public.app_has_permission('finance:write') AND public.app_is_mfa_verified());

-- Sellers, reviews, CMS, settings, notifications (explicit separated policies)
DROP POLICY IF EXISTS sellers_admin_select ON public.sellers;
CREATE POLICY sellers_admin_select ON public.sellers FOR SELECT TO authenticated USING (public.app_has_permission('sellers:read'));
DROP POLICY IF EXISTS sellers_admin_update ON public.sellers;
CREATE POLICY sellers_admin_update ON public.sellers FOR UPDATE TO authenticated USING (public.app_has_permission('sellers:write') AND public.app_is_mfa_verified()) WITH CHECK (public.app_has_permission('sellers:write') AND public.app_is_mfa_verified());
DROP POLICY IF EXISTS seller_applications_admin_select ON public.seller_applications;
CREATE POLICY seller_applications_admin_select ON public.seller_applications FOR SELECT TO authenticated USING (public.app_has_permission('sellers:read'));
DROP POLICY IF EXISTS seller_applications_admin_update ON public.seller_applications;
CREATE POLICY seller_applications_admin_update ON public.seller_applications FOR UPDATE TO authenticated USING (public.app_has_permission('sellers:write') AND public.app_is_mfa_verified()) WITH CHECK (public.app_has_permission('sellers:write') AND public.app_is_mfa_verified());
DROP POLICY IF EXISTS listing_approvals_admin_select ON public.listing_approvals;
CREATE POLICY listing_approvals_admin_select ON public.listing_approvals FOR SELECT TO authenticated USING (public.app_has_permission('sellers:read'));
DROP POLICY IF EXISTS listing_approvals_admin_update ON public.listing_approvals;
CREATE POLICY listing_approvals_admin_update ON public.listing_approvals FOR UPDATE TO authenticated USING (public.app_has_permission('sellers:write') AND public.app_is_mfa_verified()) WITH CHECK (public.app_has_permission('sellers:write') AND public.app_is_mfa_verified());
DROP POLICY IF EXISTS seller_disputes_admin_select ON public.seller_disputes;
CREATE POLICY seller_disputes_admin_select ON public.seller_disputes FOR SELECT TO authenticated USING (public.app_has_permission('sellers:read'));
DROP POLICY IF EXISTS seller_disputes_admin_update ON public.seller_disputes;
CREATE POLICY seller_disputes_admin_update ON public.seller_disputes FOR UPDATE TO authenticated USING (public.app_has_permission('sellers:write') AND public.app_is_mfa_verified()) WITH CHECK (public.app_has_permission('sellers:write') AND public.app_is_mfa_verified());

DROP POLICY IF EXISTS reviews_admin_select ON public.reviews;
CREATE POLICY reviews_admin_select ON public.reviews FOR SELECT TO authenticated USING (public.app_has_permission('reviews:moderate') OR public.app_has_permission('catalogue:read'));
DROP POLICY IF EXISTS reviews_admin_update ON public.reviews;
CREATE POLICY reviews_admin_update ON public.reviews FOR UPDATE TO authenticated USING (public.app_has_permission('reviews:moderate') AND public.app_is_mfa_verified()) WITH CHECK (public.app_has_permission('reviews:moderate') AND public.app_is_mfa_verified());

DROP POLICY IF EXISTS banners_admin_select ON public.banners;
CREATE POLICY banners_admin_select ON public.banners FOR SELECT TO authenticated USING (public.app_has_permission('content:write') OR public.app_has_permission('settings:read'));
DROP POLICY IF EXISTS banners_admin_write ON public.banners;
CREATE POLICY banners_admin_write ON public.banners FOR INSERT TO authenticated WITH CHECK (public.app_has_permission('content:write') AND public.app_is_mfa_verified());
DROP POLICY IF EXISTS banners_admin_update ON public.banners;
CREATE POLICY banners_admin_update ON public.banners FOR UPDATE TO authenticated USING (public.app_has_permission('content:write') AND public.app_is_mfa_verified()) WITH CHECK (public.app_has_permission('content:write') AND public.app_is_mfa_verified());
DROP POLICY IF EXISTS content_sections_admin_select ON public.content_sections;
CREATE POLICY content_sections_admin_select ON public.content_sections FOR SELECT TO authenticated USING (public.app_has_permission('content:write') OR public.app_has_permission('settings:read'));
DROP POLICY IF EXISTS content_sections_admin_write ON public.content_sections;
CREATE POLICY content_sections_admin_write ON public.content_sections FOR INSERT TO authenticated WITH CHECK (public.app_has_permission('content:write') AND public.app_is_mfa_verified());
DROP POLICY IF EXISTS content_sections_admin_update ON public.content_sections;
CREATE POLICY content_sections_admin_update ON public.content_sections FOR UPDATE TO authenticated USING (public.app_has_permission('content:write') AND public.app_is_mfa_verified()) WITH CHECK (public.app_has_permission('content:write') AND public.app_is_mfa_verified());

DROP POLICY IF EXISTS serviceable_pincodes_admin_select ON public.serviceable_pincodes;
CREATE POLICY serviceable_pincodes_admin_select ON public.serviceable_pincodes FOR SELECT TO authenticated USING (public.app_has_permission('settings:read') OR public.app_is_staff_active());
DROP POLICY IF EXISTS serviceable_pincodes_admin_write ON public.serviceable_pincodes;
CREATE POLICY serviceable_pincodes_admin_write ON public.serviceable_pincodes FOR INSERT TO authenticated WITH CHECK (public.app_has_permission('settings:write') AND public.app_is_mfa_verified());
DROP POLICY IF EXISTS serviceable_pincodes_admin_update ON public.serviceable_pincodes;
CREATE POLICY serviceable_pincodes_admin_update ON public.serviceable_pincodes FOR UPDATE TO authenticated USING (public.app_has_permission('settings:write') AND public.app_is_mfa_verified()) WITH CHECK (public.app_has_permission('settings:write') AND public.app_is_mfa_verified());

DROP POLICY IF EXISTS settings_admin_select ON public.settings;
CREATE POLICY settings_admin_select ON public.settings FOR SELECT TO authenticated USING (public.app_has_permission('settings:read') OR public.app_has_role('owner'));
DROP POLICY IF EXISTS settings_owner_update ON public.settings;
CREATE POLICY settings_owner_update ON public.settings FOR UPDATE TO authenticated USING (public.app_has_role('owner') AND public.app_is_mfa_verified()) WITH CHECK (public.app_has_role('owner') AND public.app_is_mfa_verified());

DROP POLICY IF EXISTS notifications_scoped_select ON public.notifications;
CREATE POLICY notifications_scoped_select ON public.notifications FOR SELECT TO authenticated
  USING (public.app_has_role('owner') OR recipient_user_id = auth.uid() OR (recipient_user_id IS NULL AND public.app_is_staff_active()));
DROP POLICY IF EXISTS notifications_scoped_update ON public.notifications;
CREATE POLICY notifications_scoped_update ON public.notifications FOR UPDATE TO authenticated
  USING ((recipient_user_id = auth.uid() OR public.app_has_role('owner')) AND public.app_is_mfa_verified())
  WITH CHECK ((recipient_user_id = auth.uid() OR public.app_has_role('owner')) AND public.app_is_mfa_verified());

-- Storage: separate SELECT / INSERT / UPDATE / DELETE for private-documents (payment proofs stay Owner-only)
DROP POLICY IF EXISTS seekin_private_docs_owner_select ON storage.objects;
CREATE POLICY seekin_private_docs_owner_select ON storage.objects FOR SELECT TO authenticated
  USING (bucket_id = 'private-documents' AND public.app_has_role('owner'));
DROP POLICY IF EXISTS seekin_private_docs_owner_insert ON storage.objects;
CREATE POLICY seekin_private_docs_owner_insert ON storage.objects FOR INSERT TO authenticated
  WITH CHECK (bucket_id = 'private-documents' AND public.app_has_role('owner') AND public.app_is_mfa_verified());
DROP POLICY IF EXISTS seekin_private_docs_owner_update ON storage.objects;
CREATE POLICY seekin_private_docs_owner_update ON storage.objects FOR UPDATE TO authenticated
  USING (bucket_id = 'private-documents' AND public.app_has_role('owner') AND public.app_is_mfa_verified());
DROP POLICY IF EXISTS seekin_private_docs_owner_delete ON storage.objects;
CREATE POLICY seekin_private_docs_owner_delete ON storage.objects FOR DELETE TO authenticated
  USING (bucket_id = 'private-documents' AND public.app_has_role('owner') AND public.app_is_mfa_verified());

-- Enable RLS & add strict policies on Phase 3 additive tables
ALTER TABLE public.staff_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.staff_invitations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.staff_permission_overrides ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.staff_location_assignments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.staff_order_assignments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.staff_tasks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.staff_task_history ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.support_tickets ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.support_ticket_messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.support_ticket_history ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS staff_profiles_self_or_owner_select ON public.staff_profiles;
CREATE POLICY staff_profiles_self_or_owner_select ON public.staff_profiles FOR SELECT TO authenticated
  USING (user_id = auth.uid() OR public.app_has_role('owner') OR public.app_has_permission('reports:team_read') OR public.app_has_permission('tasks:assign'));
DROP POLICY IF EXISTS staff_invitations_owner_select ON public.staff_invitations;
CREATE POLICY staff_invitations_owner_select ON public.staff_invitations FOR SELECT TO authenticated USING (public.app_has_role('owner'));
DROP POLICY IF EXISTS staff_perm_overrides_self_or_owner_select ON public.staff_permission_overrides;
CREATE POLICY staff_perm_overrides_self_or_owner_select ON public.staff_permission_overrides FOR SELECT TO authenticated USING (user_id = auth.uid() OR public.app_has_role('owner'));
DROP POLICY IF EXISTS staff_loc_assign_self_or_owner_select ON public.staff_location_assignments;
CREATE POLICY staff_loc_assign_self_or_owner_select ON public.staff_location_assignments FOR SELECT TO authenticated USING (user_id = auth.uid() OR public.app_has_role('owner') OR public.app_has_permission('inventory:read'));
DROP POLICY IF EXISTS staff_order_assign_select ON public.staff_order_assignments;
CREATE POLICY staff_order_assign_select ON public.staff_order_assignments FOR SELECT TO authenticated USING (assigned_to = auth.uid() OR public.app_has_permission('orders:read'));
DROP POLICY IF EXISTS staff_tasks_select ON public.staff_tasks;
CREATE POLICY staff_tasks_select ON public.staff_tasks FOR SELECT TO authenticated USING (assigned_to = auth.uid() OR public.app_has_role('owner') OR public.app_has_permission('tasks:assign') OR public.app_has_permission('reports:team_read'));
DROP POLICY IF EXISTS staff_task_history_select ON public.staff_task_history;
CREATE POLICY staff_task_history_select ON public.staff_task_history FOR SELECT TO authenticated USING (
  public.app_has_role('owner') OR public.app_has_permission('tasks:assign')
  OR EXISTS (SELECT 1 FROM public.staff_tasks t WHERE t.id = staff_task_history.task_id AND t.assigned_to = auth.uid())
);

-- Support tickets & strict customer-vs-internal message separation
DROP POLICY IF EXISTS support_tickets_staff_or_customer_select ON public.support_tickets;
CREATE POLICY support_tickets_staff_or_customer_select ON public.support_tickets FOR SELECT TO authenticated
  USING (public.app_has_permission('support:read') OR customer_id = public.app_current_customer_id());
DROP POLICY IF EXISTS support_ticket_msgs_staff_or_customer_select ON public.support_ticket_messages;
CREATE POLICY support_ticket_msgs_staff_or_customer_select ON public.support_ticket_messages FOR SELECT TO authenticated
  USING (
    public.app_has_permission('support:read')
    OR (
      NOT is_internal_note
      AND EXISTS (SELECT 1 FROM public.support_tickets t WHERE t.id = support_ticket_messages.ticket_id AND t.customer_id = public.app_current_customer_id())
    )
  );
DROP POLICY IF EXISTS support_ticket_history_staff_select ON public.support_ticket_history;
CREATE POLICY support_ticket_history_staff_select ON public.support_ticket_history FOR SELECT TO authenticated
  USING (public.app_has_permission('support:read'));

-- Also update roles/permissions/role_permissions/audit_logs select so staff can view own role/activity safely
DROP POLICY IF EXISTS audit_logs_admin_select ON public.audit_logs;
DROP POLICY IF EXISTS audit_logs_self_or_owner_select ON public.audit_logs;
CREATE POLICY audit_logs_self_or_owner_select ON public.audit_logs FOR SELECT TO authenticated
  USING (actor_id = auth.uid() OR public.app_has_permission('audit:read') OR public.app_has_role('owner') OR public.app_has_permission('reports:team_read'));

-- ----------------------------------------------------------------------------
-- SECTION 5: FINANCIAL SEGREGATION ON EXISTING ADMIN RPCS
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.admin_record_refund(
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
  v_actor UUID := public.app_require_admin_perm('finance:refund', TRUE);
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

-- Enforce payment-verified check in admin_transition_order
CREATE OR REPLACE FUNCTION public.admin_transition_order(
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
  v_has_valid_pay BOOLEAN := FALSE;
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

  IF p_new_order_status IN ('processing', 'partially_shipped', 'shipped', 'delivered') THEN
    SELECT EXISTS (
      SELECT 1 FROM public.payment_records pr
      WHERE pr.order_id = p_order_id
        AND pr.status IN ('captured', 'authorized', 'cod_pending', 'cod_collected')
    ) INTO v_has_valid_pay;

    IF v_order.order_status = 'pending_payment' OR NOT v_has_valid_pay THEN
      RAISE EXCEPTION 'Prepaid order % has unverified payment; cannot move to % until Owner verifies payment', v_order.order_number, p_new_order_status;
    END IF;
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

-- Upgrade admin_verify_manual_payment to require finance:verify_payment (owner-only by default)
DO $$
DECLARE
  v_def TEXT;
BEGIN
  SELECT pg_get_functiondef(p.oid) INTO v_def
  FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
  WHERE n.nspname = 'public' AND p.proname = 'admin_verify_manual_payment' LIMIT 1;

  IF v_def IS NOT NULL AND v_def LIKE '%orders:write%' THEN
    v_def := replace(v_def, '''orders:write''', '''finance:verify_payment''');
    EXECUTE v_def;
  END IF;
END;
$$;

-- ----------------------------------------------------------------------------
-- SECTION 6: ACCESS PAYLOAD & OWNER STAFF MANAGEMENT / RBAC RPCS
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.admin_get_my_access()
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_profile RECORD;
  v_staff RECORD;
  v_roles TEXT[];
  v_perms TEXT[];
  v_locations JSONB;
BEGIN
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('authenticated', FALSE);
  END IF;

  SELECT id, email, full_name, phone, avatar_url, is_active, preferred_theme, preferred_locale
  INTO v_profile
  FROM public.profiles WHERE id = v_uid;

  SELECT user_id, staff_code, first_name, last_name, mobile, avatar_url, designation, department,
         manager_user_id, enforce_location_scope, joining_date, status, last_activity_at
  INTO v_staff
  FROM public.staff_profiles WHERE user_id = v_uid;

  IF NOT COALESCE(v_profile.is_active, FALSE) THEN
    RETURN jsonb_build_object(
      'authenticated', TRUE,
      'user_id', v_uid,
      'profile', to_jsonb(v_profile),
      'staff_profile', to_jsonb(v_staff),
      'roles', '[]'::jsonb,
      'permissions', '[]'::jsonb,
      'locations', '[]'::jsonb,
      'staff_active', FALSE,
      'aal', COALESCE(auth.jwt() ->> 'aal', 'aal1'),
      'mfa_verified', public.app_is_mfa_verified()
    );
  END IF;

  SELECT COALESCE(array_agg(DISTINCT r.code), '{}'::text[])
  INTO v_roles
  FROM public.user_roles ur
  JOIN public.roles r ON r.id = ur.role_id
  WHERE ur.user_id = v_uid AND ur.is_active = TRUE;

  SELECT COALESCE(array_agg(perm.code), '{}'::text[])
  INTO v_perms
  FROM public.permissions perm
  WHERE public.app_has_permission(perm.code);

  SELECT COALESCE(jsonb_agg(jsonb_build_object('location_id', sl.id, 'code', sl.code, 'name', sl.name, 'is_primary', sla.is_primary)), '[]'::jsonb)
  INTO v_locations
  FROM public.staff_location_assignments sla
  JOIN public.stock_locations sl ON sl.id = sla.location_id
  WHERE sla.user_id = v_uid;

  RETURN jsonb_build_object(
    'authenticated', TRUE,
    'user_id', v_uid,
    'profile', to_jsonb(v_profile),
    'staff_profile', to_jsonb(v_staff),
    'staff_active', public.app_is_staff_active(v_uid),
    'roles', to_jsonb(v_roles),
    'permissions', to_jsonb(v_perms),
    'locations', v_locations,
    'aal', COALESCE(auth.jwt() ->> 'aal', 'aal1'),
    'mfa_verified', public.app_is_mfa_verified()
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.staff_get_my_access()
RETURNS JSONB
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
  SELECT public.admin_get_my_access();
$$;

CREATE OR REPLACE FUNCTION public.admin_create_staff_invitation(p_payload JSONB)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, extensions
AS $$
DECLARE
  v_actor UUID := public.app_require_admin_perm('staff:manage', TRUE);
  v_email TEXT := LOWER(trim(COALESCE(p_payload ->> 'email', '')));
  v_staff_code TEXT := UPPER(trim(COALESCE(p_payload ->> 'staff_code', 'STF-' || UPPER(SUBSTRING(REPLACE(gen_random_uuid()::text, '-', ''), 1, 6)))));
  v_role_code TEXT := trim(COALESCE(p_payload ->> 'role_code', 'staff_support'));
  v_first_name TEXT := trim(COALESCE(p_payload ->> 'first_name', ''));
  v_last_name TEXT := trim(COALESCE(p_payload ->> 'last_name', ''));
  v_designation TEXT := trim(COALESCE(p_payload ->> 'designation', 'Staff Member'));
  v_department TEXT := trim(COALESCE(p_payload ->> 'department', 'operations'));
  v_raw_token TEXT := encode(gen_random_bytes(18), 'hex');
  v_token_hash TEXT := encode(digest(v_raw_token, 'sha256'), 'hex');
  v_inv_id UUID;
  v_loc_ids UUID[];
  v_existing_uid UUID;
BEGIN
  IF NOT public.app_has_role('owner') THEN
    RAISE EXCEPTION 'Only Owner may create staff invitations';
  END IF;
  IF v_email = '' OR v_first_name = '' THEN
    RAISE EXCEPTION 'Staff email and first name are required';
  END IF;
  IF v_role_code NOT IN ('staff_manager','staff_inventory','staff_orders','staff_support')
     AND NOT EXISTS (SELECT 1 FROM public.roles WHERE code = v_role_code AND is_system = FALSE AND is_active = TRUE) THEN
    RAISE EXCEPTION 'Invalid or non-staff role code: %', v_role_code;
  END IF;

  SELECT ARRAY(SELECT jsonb_array_elements_text(COALESCE(p_payload -> 'location_ids', '[]'::jsonb))::uuid)
  INTO v_loc_ids;

  INSERT INTO public.staff_invitations (
    staff_code, email, first_name, last_name, mobile, designation, department,
    role_code, location_ids, permission_overrides, admin_notes, token_hash,
    status, invited_by, expires_at
  )
  VALUES (
    v_staff_code, v_email, v_first_name, v_last_name,
    NULLIF(trim(COALESCE(p_payload ->> 'mobile', '')), ''),
    v_designation, v_department, v_role_code, COALESCE(v_loc_ids, ARRAY[]::UUID[]),
    COALESCE(p_payload -> 'permission_overrides', '[]'::jsonb),
    NULLIF(trim(COALESCE(p_payload ->> 'admin_notes', '')), ''),
    v_token_hash, 'pending', v_actor, NOW() + INTERVAL '7 days'
  )
  RETURNING id INTO v_inv_id;

  -- If matching profile already exists, link placeholder pending_activation staff_profile
  SELECT id INTO v_existing_uid FROM public.profiles WHERE LOWER(email) = v_email LIMIT 1;
  IF v_existing_uid IS NOT NULL THEN
    INSERT INTO public.staff_profiles (
      user_id, staff_code, first_name, last_name, mobile, designation, department,
      enforce_location_scope, status, admin_notes, created_by
    )
    VALUES (
      v_existing_uid, v_staff_code, v_first_name, v_last_name,
      NULLIF(trim(COALESCE(p_payload ->> 'mobile', '')), ''),
      v_designation, v_department,
      COALESCE((p_payload ->> 'enforce_location_scope')::boolean, FALSE),
      'pending_activation',
      NULLIF(trim(COALESCE(p_payload ->> 'admin_notes', '')), ''),
      v_actor
    )
    ON CONFLICT (user_id) DO NOTHING;
  END IF;

  INSERT INTO public.audit_logs (actor_id, action, entity_type, entity_id, reason, changes_redacted)
  VALUES (
    v_actor, 'staff_invitation_created', 'staff_invitations', v_inv_id::text,
    'Staff onboarding invite issued',
    jsonb_build_object('staff_code', v_staff_code, 'role_code', v_role_code, 'department', v_department)
  );

  RETURN jsonb_build_object(
    'invitation_id', v_inv_id,
    'staff_code', v_staff_code,
    'email', v_email,
    'activation_token', v_raw_token,
    'expires_at', NOW() + INTERVAL '7 days'
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.staff_activate_invitation(
  p_staff_code TEXT,
  p_token TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, extensions
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_user_email TEXT;
  v_token_hash TEXT := encode(digest(trim(COALESCE(p_token, '')), 'sha256'), 'hex');
  v_inv RECORD;
  v_role_id UUID;
  v_loc UUID;
  v_ov JSONB;
  v_perm_id UUID;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Sign in with your invited staff email before activating access';
  END IF;

  SELECT LOWER(email) INTO v_user_email FROM auth.users WHERE id = v_uid;

  SELECT * INTO v_inv
  FROM public.staff_invitations
  WHERE UPPER(staff_code) = UPPER(trim(COALESCE(p_staff_code, '')))
    AND token_hash = v_token_hash
    AND status = 'pending'
    AND expires_at > NOW()
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Invalid, expired, or already used staff activation token';
  END IF;

  IF LOWER(v_inv.email) <> COALESCE(v_user_email, '') THEN
    RAISE EXCEPTION 'Authenticated account email does not match this staff invitation';
  END IF;

  IF NOT public.app_is_mfa_verified() THEN
    RAISE EXCEPTION 'TOTP MFA enrollment and verification (aal2) are required before activating staff access';
  END IF;

  PERFORM set_config('app.bypass_profile_guard', 'true', TRUE);
  INSERT INTO public.profiles (id, email, full_name, is_active)
  VALUES (v_uid, v_user_email, trim(v_inv.first_name || ' ' || v_inv.last_name), TRUE)
  ON CONFLICT (id) DO UPDATE SET full_name = EXCLUDED.full_name, is_active = TRUE;

  INSERT INTO public.staff_profiles (
    user_id, staff_code, first_name, last_name, mobile, designation, department,
    status, joining_date, last_activity_at, admin_notes, created_by
  )
  VALUES (
    v_uid, v_inv.staff_code, v_inv.first_name, v_inv.last_name, v_inv.mobile,
    v_inv.designation, v_inv.department, 'active', CURRENT_DATE, NOW(), v_inv.admin_notes, v_inv.invited_by
  )
  ON CONFLICT (user_id) DO UPDATE
  SET status = 'active', last_activity_at = NOW(), designation = EXCLUDED.designation, department = EXCLUDED.department;

  SELECT id INTO v_role_id FROM public.roles WHERE code = v_inv.role_code;
  INSERT INTO public.user_roles (user_id, role_id, assigned_by, is_active)
  VALUES (v_uid, v_role_id, v_inv.invited_by, TRUE)
  ON CONFLICT (user_id, role_id) DO UPDATE SET is_active = TRUE, assigned_by = v_inv.invited_by, updated_at = NOW();

  FOREACH v_loc IN ARRAY v_inv.location_ids
  LOOP
    INSERT INTO public.staff_location_assignments (user_id, location_id, assigned_by)
    VALUES (v_uid, v_loc, v_inv.invited_by)
    ON CONFLICT DO NOTHING;
  END LOOP;

  FOR v_ov IN SELECT value FROM jsonb_array_elements(v_inv.permission_overrides)
  LOOP
    SELECT id INTO v_perm_id FROM public.permissions WHERE code = v_ov ->> 'code';
    IF FOUND AND (v_ov ->> 'effect') IN ('allow','deny') THEN
      INSERT INTO public.staff_permission_overrides (user_id, permission_id, effect, reason, updated_by)
      VALUES (v_uid, v_perm_id, v_ov ->> 'effect', 'Initial onboarding override', v_inv.invited_by)
      ON CONFLICT (user_id, permission_id) DO UPDATE SET effect = EXCLUDED.effect;
    END IF;
  END LOOP;

  UPDATE public.staff_invitations
  SET status = 'accepted', accepted_user_id = v_uid, accepted_at = NOW()
  WHERE id = v_inv.id;

  INSERT INTO public.audit_logs (actor_id, action, entity_type, entity_id, reason, changes_redacted)
  VALUES (
    v_uid, 'staff_account_activated', 'staff_profiles', v_uid::text,
    'Staff invitation activated after MFA verification',
    jsonb_build_object('staff_code', v_inv.staff_code, 'role_code', v_inv.role_code)
  );

  RETURN jsonb_build_object('activated', TRUE, 'staff_code', v_inv.staff_code, 'role_code', v_inv.role_code);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_set_staff_status(
  p_user_id UUID,
  p_status TEXT,
  p_reason TEXT
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_actor UUID := public.app_require_admin_perm('staff:manage', TRUE);
  v_is_target_owner BOOLEAN := FALSE;
  v_owner_count INTEGER := 0;
BEGIN
  IF NOT public.app_has_role('owner') THEN
    RAISE EXCEPTION 'Only Owner may change staff account status';
  END IF;
  IF p_status NOT IN ('active', 'suspended', 'deactivated') THEN
    RAISE EXCEPTION 'Invalid target status %', p_status;
  END IF;
  IF length(trim(COALESCE(p_reason, ''))) < 3 THEN
    RAISE EXCEPTION 'Audit reason (min 3 characters) is required';
  END IF;

  SELECT EXISTS (
    SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id = ur.role_id
    WHERE ur.user_id = p_user_id AND ur.is_active = TRUE AND r.code = 'owner'
  ) INTO v_is_target_owner;

  IF v_is_target_owner AND p_status <> 'active' THEN
    SELECT COUNT(DISTINCT ur.user_id) INTO v_owner_count
    FROM public.user_roles ur JOIN public.roles r ON r.id = ur.role_id JOIN public.profiles p ON p.id = ur.user_id
    WHERE ur.is_active = TRUE AND p.is_active = TRUE AND r.code = 'owner';

    IF v_owner_count <= 1 THEN
      RAISE EXCEPTION 'Cannot suspend or deactivate the last active Owner account';
    END IF;
  END IF;

  PERFORM set_config('app.bypass_profile_guard', 'true', TRUE);
  UPDATE public.profiles SET is_active = (p_status = 'active') WHERE id = p_user_id;
  UPDATE public.staff_profiles SET status = p_status WHERE user_id = p_user_id;

  IF p_status <> 'active' THEN
    INSERT INTO public.notifications (category, title, message, recipient_user_id, action_url)
    VALUES ('security', 'Account Status Updated', 'Your staff account was marked ' || p_status || '.', p_user_id, '/staff/access-denied');
  END IF;

  INSERT INTO public.audit_logs (actor_id, action, entity_type, entity_id, reason, changes_redacted)
  VALUES (v_actor, 'staff_status_changed', 'staff_profiles', p_user_id::text, trim(p_reason), jsonb_build_object('status', p_status));
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_update_staff_profile(p_payload JSONB)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_actor UUID := public.app_require_admin_perm('staff:manage', TRUE);
  v_uid UUID := (p_payload ->> 'user_id')::uuid;
  v_loc UUID;
BEGIN
  IF NOT public.app_has_role('owner') THEN
    RAISE EXCEPTION 'Only Owner may edit staff operational metadata';
  END IF;

  UPDATE public.staff_profiles
  SET
    first_name = COALESCE(NULLIF(trim(p_payload ->> 'first_name'), ''), first_name),
    last_name = COALESCE(trim(p_payload ->> 'last_name'), last_name),
    mobile = COALESCE(NULLIF(trim(p_payload ->> 'mobile'), ''), mobile),
    designation = COALESCE(NULLIF(trim(p_payload ->> 'designation'), ''), designation),
    department = COALESCE(NULLIF(trim(p_payload ->> 'department'), ''), department),
    manager_user_id = CASE WHEN p_payload ? 'manager_user_id' THEN NULLIF(p_payload ->> 'manager_user_id', '')::uuid ELSE manager_user_id END,
    enforce_location_scope = COALESCE((p_payload ->> 'enforce_location_scope')::boolean, enforce_location_scope),
    admin_notes = COALESCE(p_payload ->> 'admin_notes', admin_notes)
  WHERE user_id = v_uid;

  IF p_payload ? 'location_ids' THEN
    DELETE FROM public.staff_location_assignments WHERE user_id = v_uid;
    FOR v_loc IN SELECT jsonb_array_elements_text(p_payload -> 'location_ids')::uuid
    LOOP
      INSERT INTO public.staff_location_assignments (user_id, location_id, assigned_by)
      VALUES (v_uid, v_loc, v_actor) ON CONFLICT DO NOTHING;
    END LOOP;
  END IF;

  INSERT INTO public.audit_logs (actor_id, action, entity_type, entity_id, reason, changes_redacted)
  VALUES (v_actor, 'staff_profile_updated', 'staff_profiles', v_uid::text, 'Owner updated staff details', jsonb_build_object('user_id', v_uid));
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_upsert_role(p_payload JSONB)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_actor UUID := public.app_require_admin_perm('governance:manage', TRUE);
  v_id UUID := NULLIF(p_payload ->> 'id', '')::uuid;
  v_code TEXT := LOWER(regexp_replace(trim(COALESCE(p_payload ->> 'code', '')), '[^a-z0-9_]', '_', 'g'));
  v_name TEXT := trim(COALESCE(p_payload ->> 'name', ''));
  v_desc TEXT := trim(COALESCE(p_payload ->> 'description', ''));
  v_active BOOLEAN := COALESCE((p_payload ->> 'is_active')::boolean, TRUE);
  v_clone_id UUID := NULLIF(p_payload ->> 'clone_from_role_id', '')::uuid;
  v_perm_codes TEXT[];
BEGIN
  IF NOT public.app_has_role('owner') THEN
    RAISE EXCEPTION 'Only Owner may create or edit roles';
  END IF;

  IF v_id IS NULL THEN
    IF v_code = '' OR v_name = '' OR v_code IN ('owner','customer','seller','b2b_buyer') THEN
      RAISE EXCEPTION 'Invalid or reserved role code';
    END IF;
    INSERT INTO public.roles (code, name, description, is_system, is_active)
    VALUES (v_code, v_name, v_desc, FALSE, v_active)
    RETURNING id INTO v_id;

    IF v_clone_id IS NOT NULL THEN
      INSERT INTO public.role_permissions (role_id, permission_id)
      SELECT v_id, rp.permission_id FROM public.role_permissions rp
      JOIN public.permissions p ON p.id = rp.permission_id
      WHERE rp.role_id = v_clone_id
        AND p.code NOT IN ('governance:manage','settings:write','finance:verify_payment','finance:refund','staff:manage')
      ON CONFLICT DO NOTHING;
    END IF;
  ELSE
    UPDATE public.roles
    SET name = COALESCE(NULLIF(v_name, ''), name),
        description = COALESCE(NULLIF(v_desc, ''), description),
        is_active = CASE WHEN is_system THEN TRUE ELSE v_active END
    WHERE id = v_id;
  END IF;

  IF p_payload ? 'permission_codes' THEN
    SELECT ARRAY(SELECT jsonb_array_elements_text(p_payload -> 'permission_codes')) INTO v_perm_codes;
    DELETE FROM public.role_permissions WHERE role_id = v_id;
    INSERT INTO public.role_permissions (role_id, permission_id)
    SELECT v_id, p.id FROM public.permissions p
    WHERE p.code = ANY(v_perm_codes)
      AND p.code NOT IN ('governance:manage','settings:write','finance:verify_payment','finance:refund','staff:manage')
    ON CONFLICT DO NOTHING;
  END IF;

  INSERT INTO public.audit_logs (actor_id, action, entity_type, entity_id, reason, changes_redacted)
  VALUES (v_actor, 'role_updated', 'roles', v_id::text, COALESCE(p_payload ->> 'reason', 'Owner role configuration'), jsonb_build_object('name', v_name, 'is_active', v_active));

  RETURN v_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_set_staff_permission_override(
  p_user_id UUID,
  p_perm_code TEXT,
  p_effect TEXT,
  p_reason TEXT
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_actor UUID := public.app_require_admin_perm('staff:manage', TRUE);
  v_perm_id UUID;
BEGIN
  IF NOT public.app_has_role('owner') THEN
    RAISE EXCEPTION 'Only Owner may modify individual staff permission overrides';
  END IF;
  IF p_perm_code IN ('governance:manage', 'settings:write', 'finance:verify_payment', 'finance:refund', 'staff:manage') THEN
    RAISE EXCEPTION 'Protected owner-only permission (%) cannot be overridden on staff accounts', p_perm_code;
  END IF;
  IF length(trim(COALESCE(p_reason, ''))) < 3 THEN
    RAISE EXCEPTION 'Audit reason (min 3 characters) is required';
  END IF;

  SELECT id INTO v_perm_id FROM public.permissions WHERE code = p_perm_code;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Unknown permission code: %', p_perm_code;
  END IF;

  IF p_effect = 'inherit' THEN
    DELETE FROM public.staff_permission_overrides WHERE user_id = p_user_id AND permission_id = v_perm_id;
  ELSIF p_effect IN ('allow', 'deny') THEN
    INSERT INTO public.staff_permission_overrides (user_id, permission_id, effect, reason, updated_by)
    VALUES (p_user_id, v_perm_id, p_effect, trim(p_reason), v_actor)
    ON CONFLICT (user_id, permission_id)
    DO UPDATE SET effect = EXCLUDED.effect, reason = EXCLUDED.reason, updated_by = v_actor, updated_at = NOW();
  ELSE
    RAISE EXCEPTION 'Invalid override effect: % (use inherit, allow, or deny)', p_effect;
  END IF;

  INSERT INTO public.notifications (category, title, message, recipient_user_id, action_url)
  VALUES ('security', 'Permission Updated', 'Owner set ' || p_perm_code || ' to ' || p_effect || '.', p_user_id, '/staff/profile');

  INSERT INTO public.audit_logs (actor_id, action, entity_type, entity_id, reason, changes_redacted)
  VALUES (
    v_actor, 'staff_permission_override', 'staff_permission_overrides', p_user_id::text,
    trim(p_reason), jsonb_build_object('permission', p_perm_code, 'effect', p_effect)
  );
END;
$$;

-- Additive shipment tracking timestamps & staff assignment
ALTER TABLE public.shipments
  ADD COLUMN IF NOT EXISTS dispatched_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS delivered_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS estimated_delivery_date DATE,
  ADD COLUMN IF NOT EXISTS assigned_to UUID REFERENCES public.profiles(id) ON DELETE SET NULL;

-- ----------------------------------------------------------------------------
-- SECTION 7: STAFF OPERATIONAL RPCS (+ CUSTOMER SUPPORT SUBMISSION RPCS)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.staff_get_dashboard_payload()
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_uid UUID := public.app_require_admin_perm('dashboard:read', TRUE);
  v_sp RECORD;
  v_is_manager BOOLEAN := public.app_has_role('owner') OR public.app_has_permission('reports:team_read');
  v_can_orders BOOLEAN := public.app_has_permission('orders:read');
  v_can_inv BOOLEAN := public.app_has_permission('inventory:read');
  v_can_support BOOLEAN := public.app_has_permission('support:read');
  v_tasks JSONB := '[]'::jsonb;
  v_recent_activity JSONB := '[]'::jsonb;
  v_notifications JSONB := '[]'::jsonb;
BEGIN
  SELECT * INTO v_sp FROM public.staff_profiles WHERE user_id = v_uid;

  SELECT COALESCE(jsonb_agg(row_to_json(t)), '[]'::jsonb) INTO v_tasks
  FROM (
    SELECT id, task_ref, title, category, priority, status, due_at, related_type, related_id
    FROM public.staff_tasks
    WHERE (assigned_to = v_uid OR v_is_manager)
      AND status IN ('pending', 'assigned', 'in_progress', 'blocked')
    ORDER BY due_at ASC NULLS LAST, created_at DESC
    LIMIT 10
  ) t;

  SELECT COALESCE(jsonb_agg(row_to_json(a)), '[]'::jsonb) INTO v_recent_activity
  FROM (
    SELECT id, action, entity_type, entity_id, reason, created_at
    FROM public.audit_logs
    WHERE actor_id = v_uid
    ORDER BY created_at DESC
    LIMIT 8
  ) a;

  SELECT COALESCE(jsonb_agg(row_to_json(n)), '[]'::jsonb) INTO v_notifications
  FROM (
    SELECT id, category, title, message, is_read, action_url, created_at
    FROM public.notifications
    WHERE (recipient_user_id = v_uid OR recipient_user_id IS NULL)
    ORDER BY created_at DESC
    LIMIT 6
  ) n;

  RETURN jsonb_build_object(
    'staff', to_jsonb(v_sp),
    'is_manager', v_is_manager,
    'metrics', jsonb_build_object(
      'tasks_due_today', (SELECT COUNT(*) FROM public.staff_tasks WHERE (assigned_to = v_uid OR v_is_manager) AND status IN ('pending','assigned','in_progress','blocked') AND (due_at IS NULL OR (due_at AT TIME ZONE 'Asia/Kolkata')::date <= (NOW() AT TIME ZONE 'Asia/Kolkata')::date)),
      'tasks_overdue', (SELECT COUNT(*) FROM public.staff_tasks WHERE (assigned_to = v_uid OR v_is_manager) AND status IN ('pending','assigned','in_progress','blocked') AND due_at < NOW()),
      'tasks_completed_7d', (SELECT COUNT(*) FROM public.staff_tasks WHERE (assigned_to = v_uid OR v_is_manager) AND status = 'completed' AND completed_at >= NOW() - INTERVAL '7 days'),
      'orders_confirmed', CASE WHEN v_can_orders THEN (SELECT COUNT(*) FROM public.orders WHERE order_status = 'confirmed') ELSE NULL END,
      'orders_processing', CASE WHEN v_can_orders THEN (SELECT COUNT(*) FROM public.orders WHERE order_status = 'processing') ELSE NULL END,
      'orders_awaiting_dispatch', CASE WHEN v_can_orders THEN (SELECT COUNT(*) FROM public.orders WHERE fulfilment_status = 'packed' AND order_status NOT IN ('shipped','delivered','cancelled')) ELSE NULL END,
      'orders_delivered_7d', CASE WHEN v_can_orders THEN (SELECT COUNT(*) FROM public.orders WHERE order_status = 'delivered' AND updated_at >= NOW() - INTERVAL '7 days') ELSE NULL END,
      'low_stock_count', CASE WHEN v_can_inv THEN (SELECT COUNT(*) FROM public.inventory_balances WHERE (on_hand_qty - reserved_qty) <= low_stock_threshold) ELSE NULL END,
      'pending_po_receipts', CASE WHEN v_can_inv THEN (SELECT COUNT(*) FROM public.purchases WHERE status IN ('ordered','partially_received')) ELSE NULL END,
      'open_tickets', CASE WHEN v_can_support THEN (SELECT COUNT(*) FROM public.support_tickets WHERE status IN ('open','assigned','in_progress','waiting_customer','escalated')) ELSE NULL END,
      'unread_notifications', (SELECT COUNT(*) FROM public.notifications WHERE (recipient_user_id = v_uid OR recipient_user_id IS NULL) AND NOT is_read)
    ),
    'tasks', v_tasks,
    'recent_activity', v_recent_activity,
    'notifications', v_notifications
  );
END;
$$;

-- Orders list & detail (masked PII unless customers:contact_read; payment read-only)
CREATE OR REPLACE FUNCTION public.staff_list_orders(p_params JSONB DEFAULT '{}'::jsonb)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_uid UUID := public.app_require_admin_perm('orders:read', TRUE);
  v_q TEXT := trim(COALESCE(p_params ->> 'q', ''));
  v_status TEXT := NULLIF(trim(COALESCE(p_params ->> 'status', '')), '');
  v_mine BOOLEAN := COALESCE((p_params ->> 'assigned_only')::boolean, FALSE);
  v_limit INTEGER := LEAST(GREATEST(COALESCE((p_params ->> 'limit')::integer, 25), 1), 100);
  v_offset INTEGER := GREATEST(COALESCE((p_params ->> 'offset')::integer, 0), 0);
  v_show_contact BOOLEAN := public.app_has_permission('customers:contact_read');
  v_rows JSONB;
  v_total BIGINT;
BEGIN
  SELECT COUNT(*) INTO v_total
  FROM public.orders o
  LEFT JOIN public.customers c ON c.id = o.customer_id
  LEFT JOIN public.staff_order_assignments soa ON soa.order_id = o.id AND soa.is_active = TRUE
  WHERE (v_status IS NULL OR o.order_status = v_status)
    AND (NOT v_mine OR soa.assigned_to = v_uid)
    AND (v_q = '' OR o.order_number ILIKE '%' || v_q || '%' OR COALESCE(c.full_name, '') ILIKE '%' || v_q || '%');

  SELECT COALESCE(jsonb_agg(row_to_json(r)), '[]'::jsonb) INTO v_rows
  FROM (
    SELECT
      o.id, o.order_number, o.channel, o.pricing_mode, o.order_status,
      o.payment_status, o.fulfilment_status, o.place_of_supply_state,
      o.total_paise, o.is_demo_order, o.created_at, o.updated_at,
      COALESCE(c.full_name, 'Guest Customer') AS customer_name,
      CASE WHEN v_show_contact THEN c.phone ELSE CASE WHEN c.phone IS NOT NULL THEN '******' || RIGHT(c.phone, 4) ELSE NULL END END AS customer_phone,
      (SELECT COALESCE(SUM(oi.qty), 0) FROM public.order_items oi WHERE oi.order_id = o.id) AS total_units,
      soa.assigned_to,
      soa.stage AS assignment_stage,
      soa.priority AS assignment_priority,
      COALESCE(sp.first_name || ' ' || sp.last_name, p.full_name) AS assigned_staff_name,
      (SELECT s.status FROM public.shipments s WHERE s.order_id = o.id ORDER BY s.created_at DESC LIMIT 1) AS shipment_status
    FROM public.orders o
    LEFT JOIN public.customers c ON c.id = o.customer_id
    LEFT JOIN public.staff_order_assignments soa ON soa.order_id = o.id AND soa.is_active = TRUE
    LEFT JOIN public.profiles p ON p.id = soa.assigned_to
    LEFT JOIN public.staff_profiles sp ON sp.user_id = soa.assigned_to
    WHERE (v_status IS NULL OR o.order_status = v_status)
      AND (NOT v_mine OR soa.assigned_to = v_uid)
      AND (v_q = '' OR o.order_number ILIKE '%' || v_q || '%' OR COALESCE(c.full_name, '') ILIKE '%' || v_q || '%')
    ORDER BY o.created_at DESC
    LIMIT v_limit OFFSET v_offset
  ) r;

  RETURN jsonb_build_object('total', v_total, 'rows', v_rows);
END;
$$;

CREATE OR REPLACE FUNCTION public.staff_get_order_detail(p_order_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_uid UUID := public.app_require_admin_perm('orders:read', TRUE);
  v_show_contact BOOLEAN := public.app_has_permission('customers:contact_read');
  v_order JSONB;
  v_items JSONB;
  v_addr JSONB;
  v_timeline JSONB;
  v_shipments JSONB;
  v_assignment JSONB;
BEGIN
  SELECT jsonb_build_object(
    'id', o.id, 'order_number', o.order_number, 'channel', o.channel, 'pricing_mode', o.pricing_mode,
    'order_status', o.order_status, 'payment_status', o.payment_status, 'fulfilment_status', o.fulfilment_status,
    'place_of_supply_state', o.place_of_supply_state, 'total_paise', o.total_paise, 'is_demo_order', o.is_demo_order,
    'notes', o.notes, 'created_at', o.created_at, 'updated_at', o.updated_at,
    'customer_name', COALESCE(c.full_name, 'Guest Customer'),
    'customer_email', CASE WHEN v_show_contact THEN c.email ELSE NULL END,
    'customer_phone', CASE WHEN v_show_contact THEN c.phone ELSE CASE WHEN c.phone IS NOT NULL THEN '******' || RIGHT(c.phone, 4) ELSE NULL END END
  ) INTO v_order
  FROM public.orders o LEFT JOIN public.customers c ON c.id = o.customer_id
  WHERE o.id = p_order_id;

  IF v_order IS NULL THEN
    RAISE EXCEPTION 'Order % not found', p_order_id;
  END IF;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id', oi.id, 'product_id', oi.product_id, 'variant_id', oi.variant_id,
    'sku', oi.sku_snapshot, 'title', oi.product_title_snapshot, 'variant_label', oi.variant_label_snapshot,
    'qty', oi.qty, 'unit_price_paise', oi.unit_price_paise, 'line_total_paise', oi.line_total_paise,
    'image_path', (SELECT pm.storage_path FROM public.product_media pm WHERE pm.product_id = oi.product_id ORDER BY pm.is_primary DESC, pm.sort_order ASC LIMIT 1)
  )), '[]'::jsonb) INTO v_items
  FROM public.order_items oi WHERE oi.order_id = p_order_id;

  SELECT jsonb_build_object(
    'recipient_name', oa.recipient_name,
    'phone', CASE WHEN v_show_contact THEN oa.phone ELSE '******' || RIGHT(oa.phone, 4) END,
    'line1', oa.line1, 'line2', oa.line2, 'city', oa.city, 'state', oa.state, 'pincode', oa.pincode
  ) INTO v_addr
  FROM public.order_addresses oa WHERE oa.order_id = p_order_id AND oa.address_type = 'shipping' LIMIT 1;

  SELECT COALESCE(jsonb_agg(row_to_json(h) ORDER BY h.created_at DESC), '[]'::jsonb) INTO v_timeline
  FROM public.order_status_history h WHERE h.order_id = p_order_id;

  SELECT COALESCE(jsonb_agg(row_to_json(s) ORDER BY s.created_at DESC), '[]'::jsonb) INTO v_shipments
  FROM public.shipments s WHERE s.order_id = p_order_id;

  SELECT jsonb_build_object(
    'id', soa.id, 'assigned_to', soa.assigned_to, 'stage', soa.stage, 'priority', soa.priority,
    'packing_checklist', soa.packing_checklist, 'operational_notes', soa.operational_notes,
    'assigned_at', soa.assigned_at,
    'staff_name', COALESCE(sp.first_name || ' ' || sp.last_name, p.full_name)
  ) INTO v_assignment
  FROM public.staff_order_assignments soa
  LEFT JOIN public.profiles p ON p.id = soa.assigned_to
  LEFT JOIN public.staff_profiles sp ON sp.user_id = soa.assigned_to
  WHERE soa.order_id = p_order_id AND soa.is_active = TRUE LIMIT 1;

  RETURN jsonb_build_object(
    'order', v_order,
    'items', v_items,
    'shipping_address', v_addr,
    'timeline', v_timeline,
    'shipments', v_shipments,
    'assignment', v_assignment
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.staff_assign_order(
  p_order_id UUID,
  p_assigned_to UUID,
  p_stage TEXT DEFAULT 'processing',
  p_priority TEXT DEFAULT 'normal',
  p_note TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_actor UUID := auth.uid();
  v_id UUID;
  v_ord_num TEXT;
BEGIN
  IF v_actor IS NULL OR NOT public.app_is_mfa_verified() THEN
    RAISE EXCEPTION 'MFA verification (aal2) required';
  END IF;
  -- Self-claim allowed for staff with orders:process; assigning others requires orders:assign
  IF p_assigned_to <> v_actor AND NOT public.app_has_permission('orders:assign') THEN
    RAISE EXCEPTION 'Missing orders:assign permission to assign orders to another staff member';
  END IF;
  IF p_assigned_to = v_actor AND NOT (public.app_has_permission('orders:process') OR public.app_has_permission('orders:assign')) THEN
    RAISE EXCEPTION 'Missing permission to accept order assignment';
  END IF;
  IF NOT public.app_is_staff_active(p_assigned_to) THEN
    RAISE EXCEPTION 'Target staff member is not active';
  END IF;

  SELECT order_number INTO v_ord_num FROM public.orders WHERE id = p_order_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'Order not found'; END IF;

  UPDATE public.staff_order_assignments SET is_active = FALSE WHERE order_id = p_order_id AND is_active = TRUE;

  INSERT INTO public.staff_order_assignments (order_id, assigned_to, assigned_by, stage, priority, operational_notes, is_active)
  VALUES (p_order_id, p_assigned_to, v_actor, p_stage, p_priority, p_note, TRUE)
  RETURNING id INTO v_id;

  IF p_assigned_to <> v_actor THEN
    INSERT INTO public.notifications (category, title, message, entity_type, entity_id, recipient_user_id, action_url)
    VALUES ('order', 'Order Assigned: ' || v_ord_num, COALESCE(NULLIF(trim(p_note), ''), 'Assigned to you at stage ' || p_stage), 'orders', p_order_id::text, p_assigned_to, '/staff/orders/' || p_order_id::text);
  END IF;

  INSERT INTO public.audit_logs (actor_id, action, entity_type, entity_id, reason, changes_redacted)
  VALUES (v_actor, 'order_assigned_to_staff', 'orders', p_order_id::text, COALESCE(p_note, 'Order assignment'), jsonb_build_object('assigned_to', p_assigned_to, 'stage', p_stage));

  UPDATE public.staff_profiles SET last_activity_at = NOW() WHERE user_id = v_actor;
  RETURN v_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.staff_process_order(p_payload JSONB)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_actor UUID := auth.uid();
  v_order_id UUID := (p_payload ->> 'order_id')::uuid;
  v_action TEXT := COALESCE(p_payload ->> 'action', '');
  v_note TEXT := trim(COALESCE(p_payload ->> 'note', ''));
  v_checklist JSONB := p_payload -> 'packing_checklist';
  v_order RECORD;
  v_has_valid_pay BOOLEAN := FALSE;
BEGIN
  IF v_actor IS NULL OR NOT public.app_is_staff_active(v_actor) OR NOT public.app_is_mfa_verified() THEN
    RAISE EXCEPTION 'Active staff MFA (aal2) session required';
  END IF;

  SELECT * INTO v_order FROM public.orders WHERE id = v_order_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Order not found'; END IF;

  SELECT EXISTS (
    SELECT 1 FROM public.payment_records pr
    WHERE pr.order_id = v_order_id AND pr.status IN ('captured','authorized','cod_pending','cod_collected')
  ) INTO v_has_valid_pay;

  IF v_action = 'begin_processing' THEN
    IF NOT (public.app_has_permission('orders:process') OR public.app_has_permission('orders:write')) THEN
      RAISE EXCEPTION 'Missing orders:process permission';
    END IF;
    IF v_order.order_status <> 'confirmed' OR NOT v_has_valid_pay THEN
      RAISE EXCEPTION 'Order % cannot begin processing (status=%, paid_or_cod=%)', v_order.order_number, v_order.order_status, v_has_valid_pay;
    END IF;
    UPDATE public.orders SET order_status = 'processing', updated_at = NOW() WHERE id = v_order_id;
    INSERT INTO public.order_status_history (order_id, from_status, to_status, note, actor_id)
    VALUES (v_order_id, v_order.order_status, 'processing', COALESCE(NULLIF(v_note, ''), 'Staff started picking & processing'), v_actor);
    UPDATE public.staff_order_assignments SET stage = 'packing', operational_notes = COALESCE(NULLIF(v_note, ''), operational_notes) WHERE order_id = v_order_id AND is_active = TRUE;

  ELSIF v_action = 'mark_packed' THEN
    IF NOT (public.app_has_permission('orders:pack') OR public.app_has_permission('orders:write')) THEN
      RAISE EXCEPTION 'Missing orders:pack permission';
    END IF;
    IF v_order.order_status NOT IN ('confirmed', 'processing') OR NOT v_has_valid_pay THEN
      RAISE EXCEPTION 'Order % is not ready for packing', v_order.order_number;
    END IF;
    UPDATE public.orders
    SET order_status = 'processing', fulfilment_status = 'packed', updated_at = NOW()
    WHERE id = v_order_id;
    UPDATE public.fulfilment_groups SET status = 'packed', updated_at = NOW() WHERE order_id = v_order_id;
    UPDATE public.staff_order_assignments
    SET stage = 'dispatch',
        packing_checklist = COALESCE(v_checklist, packing_checklist),
        operational_notes = COALESCE(NULLIF(v_note, ''), operational_notes)
    WHERE order_id = v_order_id AND is_active = TRUE;
    INSERT INTO public.order_status_history (order_id, from_status, to_status, note, actor_id)
    VALUES (v_order_id, v_order.order_status, 'processing', COALESCE(NULLIF(v_note, ''), 'Packing checklist verified & ready for dispatch'), v_actor);

  ELSIF v_action = 'save_notes_checklist' THEN
    IF NOT (public.app_has_permission('orders:process') OR public.app_has_permission('orders:pack') OR public.app_has_permission('orders:read')) THEN
      RAISE EXCEPTION 'Missing permission';
    END IF;
    UPDATE public.staff_order_assignments
    SET packing_checklist = COALESCE(v_checklist, packing_checklist),
        operational_notes = COALESCE(NULLIF(v_note, ''), operational_notes)
    WHERE order_id = v_order_id AND is_active = TRUE;

  ELSIF v_action = 'cancel_order' THEN
    IF NOT (public.app_has_permission('orders:cancel') OR public.app_has_role('owner')) THEN
      RAISE EXCEPTION 'Missing orders:cancel permission';
    END IF;
    IF v_order.order_status IN ('shipped','delivered','returned','cancelled') THEN
      RAISE EXCEPTION 'Order cannot be cancelled at status %', v_order.order_status;
    END IF;
    IF length(v_note) < 3 THEN
      RAISE EXCEPTION 'Cancellation reason (min 3 characters) is required';
    END IF;
    UPDATE public.orders SET order_status = 'cancelled', fulfilment_status = 'cancelled', updated_at = NOW() WHERE id = v_order_id;
    INSERT INTO public.order_status_history (order_id, from_status, to_status, note, actor_id)
    VALUES (v_order_id, v_order.order_status, 'cancelled', v_note, v_actor);

  ELSE
    RAISE EXCEPTION 'Unsupported staff order action: %', v_action;
  END IF;

  INSERT INTO public.audit_logs (actor_id, action, entity_type, entity_id, reason, changes_redacted)
  VALUES (v_actor, 'staff_order_' || v_action, 'orders', v_order_id::text, NULLIF(v_note, ''), jsonb_build_object('action', v_action));

  UPDATE public.staff_profiles SET last_activity_at = NOW() WHERE user_id = v_actor;
  RETURN jsonb_build_object('ok', TRUE, 'order_id', v_order_id, 'action', v_action);
END;
$$;

-- Staff Catalogue (cost_paise hidden unless catalogue:cost_read; publish/archive segregated)
CREATE OR REPLACE FUNCTION public.staff_list_products(p_params JSONB DEFAULT '{}'::jsonb)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_uid UUID := public.app_require_admin_perm('catalogue:read', TRUE);
  v_q TEXT := trim(COALESCE(p_params ->> 'q', ''));
  v_can_cost BOOLEAN := public.app_has_permission('catalogue:cost_read');
  v_rows JSONB;
BEGIN
  SELECT COALESCE(jsonb_agg(row_to_json(prod)), '[]'::jsonb) INTO v_rows
  FROM (
    SELECT
      p.id, p.slug, p.title, p.department, p.gender_target, p.listing_status, p.description, p.updated_at,
      b.name AS brand_name, pt.name AS product_type_name,
      (SELECT pm.storage_path FROM public.product_media pm WHERE pm.product_id = p.id ORDER BY pm.is_primary DESC, pm.sort_order ASC LIMIT 1) AS image_path,
      (
        SELECT COALESCE(jsonb_agg(jsonb_build_object(
          'id', v.id, 'sku', v.sku, 'barcode', v.barcode, 'color_name', v.color_name, 'size_label', v.size_label,
          'mrp_paise', v.mrp_paise, 'selling_price_paise', v.selling_price_paise,
          'cost_paise', CASE WHEN v_can_cost THEN v.cost_paise ELSE NULL END,
          'is_active', v.is_active
        ) ORDER BY v.sku), '[]'::jsonb)
        FROM public.variants v WHERE v.product_id = p.id
      ) AS variants
    FROM public.products p
    LEFT JOIN public.brands b ON b.id = p.brand_id
    LEFT JOIN public.product_types pt ON pt.id = p.product_type_id
    WHERE v_q = '' OR p.title ILIKE '%' || v_q || '%' OR p.slug ILIKE '%' || v_q || '%'
       OR EXISTS (SELECT 1 FROM public.variants v2 WHERE v2.product_id = p.id AND (v2.sku ILIKE '%' || v_q || '%' OR COALESCE(v2.barcode, '') ILIKE '%' || v_q || '%'))
    ORDER BY p.updated_at DESC
    LIMIT 60
  ) prod;

  RETURN jsonb_build_object('can_view_cost', v_can_cost, 'rows', v_rows);
END;
$$;

CREATE OR REPLACE FUNCTION public.staff_save_product_operation(p_payload JSONB)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_actor UUID := auth.uid();
  v_action TEXT := COALESCE(p_payload ->> 'action', '');
  v_product_id UUID := NULLIF(p_payload ->> 'product_id', '')::uuid;
  v_title TEXT := trim(COALESCE(p_payload ->> 'title', ''));
  v_desc TEXT := trim(COALESCE(p_payload ->> 'description', ''));
  v_new_status TEXT := p_payload ->> 'listing_status';
BEGIN
  IF v_actor IS NULL OR NOT public.app_is_staff_active(v_actor) OR NOT public.app_is_mfa_verified() THEN
    RAISE EXCEPTION 'Active staff MFA (aal2) session required';
  END IF;

  IF v_action = 'update_details' THEN
    IF NOT (public.app_has_permission('catalogue:edit') OR public.app_has_permission('catalogue:write')) THEN
      RAISE EXCEPTION 'Missing catalogue:edit permission';
    END IF;
    UPDATE public.products
    SET title = COALESCE(NULLIF(v_title, ''), title),
        description = COALESCE(NULLIF(v_desc, ''), description),
        updated_at = NOW()
    WHERE id = v_product_id;

  ELSIF v_action = 'set_status' THEN
    IF v_new_status = 'published' AND NOT (public.app_has_permission('catalogue:publish') OR public.app_has_role('owner')) THEN
      RAISE EXCEPTION 'Missing catalogue:publish permission';
    ELSIF v_new_status = 'archived' AND NOT (public.app_has_permission('catalogue:archive') OR public.app_has_role('owner')) THEN
      RAISE EXCEPTION 'Missing catalogue:archive permission';
    ELSIF v_new_status NOT IN ('draft', 'submitted', 'published', 'archived') THEN
      RAISE EXCEPTION 'Invalid listing status %', v_new_status;
    END IF;
    UPDATE public.products SET listing_status = v_new_status, updated_at = NOW() WHERE id = v_product_id;

  ELSIF v_action = 'request_correction' THEN
    IF NOT public.app_has_permission('catalogue:read') THEN
      RAISE EXCEPTION 'Missing catalogue:read permission';
    END IF;
    INSERT INTO public.staff_tasks (task_ref, title, description, category, priority, status, assigned_to, assigned_by, related_type, related_id)
    VALUES (
      'TSK-' || UPPER(SUBSTRING(REPLACE(gen_random_uuid()::text, '-', ''), 1, 6)),
      'Product Correction Request: ' || COALESCE(NULLIF(v_title, ''), v_product_id::text),
      COALESCE(NULLIF(trim(COALESCE(p_payload ->> 'reason', '')), ''), 'Requested by staff'),
      'product_update', 'normal', 'pending', NULL, v_actor, 'product', v_product_id::text
    );
  ELSE
    RAISE EXCEPTION 'Unsupported product operation %', v_action;
  END IF;

  INSERT INTO public.audit_logs (actor_id, action, entity_type, entity_id, reason, changes_redacted)
  VALUES (v_actor, 'staff_catalogue_' || v_action, 'products', COALESCE(v_product_id::text, ''), p_payload ->> 'reason', jsonb_build_object('action', v_action, 'listing_status', v_new_status));

  UPDATE public.staff_profiles SET last_activity_at = NOW() WHERE user_id = v_actor;
  RETURN jsonb_build_object('ok', TRUE, 'product_id', v_product_id);
END;
$$;

-- Staff Inventory (cost redacted; respects enforce_location_scope; atomic ledger mutations)
CREATE OR REPLACE FUNCTION public.staff_list_inventory(p_params JSONB DEFAULT '{}'::jsonb)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_uid UUID := public.app_require_admin_perm('inventory:read', TRUE);
  v_enforce_loc BOOLEAN := FALSE;
  v_can_cost BOOLEAN := public.app_has_permission('catalogue:cost_read');
  v_balances JSONB;
  v_movements JSONB;
  v_purchases JSONB;
  v_locations JSONB;
BEGIN
  SELECT COALESCE(enforce_location_scope, FALSE) INTO v_enforce_loc
  FROM public.staff_profiles WHERE user_id = v_uid;

  SELECT COALESCE(jsonb_agg(row_to_json(l)), '[]'::jsonb) INTO v_locations
  FROM (
    SELECT id, code, name, city, state FROM public.stock_locations
    WHERE is_active = TRUE
      AND (NOT v_enforce_loc OR EXISTS (SELECT 1 FROM public.staff_location_assignments sla WHERE sla.user_id = v_uid AND sla.location_id = stock_locations.id))
    ORDER BY name
  ) l;

  SELECT COALESCE(jsonb_agg(row_to_json(b)), '[]'::jsonb) INTO v_balances
  FROM (
    SELECT
      ib.id, ib.variant_id, ib.location_id, ib.on_hand_qty, ib.reserved_qty,
      (ib.on_hand_qty - ib.reserved_qty) AS available_qty,
      ib.low_stock_threshold,
      CASE WHEN v_can_cost THEN ib.avg_cost_paise ELSE NULL END AS avg_cost_paise,
      v.sku, v.color_name, v.size_label, p.title AS product_title,
      sl.code AS location_code, sl.name AS location_name
    FROM public.inventory_balances ib
    JOIN public.variants v ON v.id = ib.variant_id
    JOIN public.products p ON p.id = v.product_id
    JOIN public.stock_locations sl ON sl.id = ib.location_id
    WHERE NOT v_enforce_loc OR EXISTS (SELECT 1 FROM public.staff_location_assignments sla WHERE sla.user_id = v_uid AND sla.location_id = ib.location_id)
    ORDER BY (ib.on_hand_qty - ib.reserved_qty) ASC, v.sku ASC
    LIMIT 120
  ) b;

  SELECT COALESCE(jsonb_agg(row_to_json(m)), '[]'::jsonb) INTO v_movements
  FROM (
    SELECT im.id, im.movement_type, im.qty_delta, im.reason, im.reference_type, im.reference_id, im.created_at,
           v.sku, p.title AS product_title, sl.name AS location_name
    FROM public.inventory_movements im
    JOIN public.variants v ON v.id = im.variant_id
    JOIN public.products p ON p.id = v.product_id
    JOIN public.stock_locations sl ON sl.id = im.location_id
    WHERE NOT v_enforce_loc OR EXISTS (SELECT 1 FROM public.staff_location_assignments sla WHERE sla.user_id = v_uid AND sla.location_id = im.location_id)
    ORDER BY im.created_at DESC
    LIMIT 60
  ) m;

  SELECT COALESCE(jsonb_agg(row_to_json(po)), '[]'::jsonb) INTO v_purchases
  FROM (
    SELECT pu.id, pu.po_number, pu.status, pu.notes, pu.created_at, s.name AS supplier_name,
      (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', pi.id, 'variant_id', pi.variant_id, 'sku', v.sku, 'ordered_qty', pi.ordered_qty, 'received_qty', pi.received_qty)), '[]'::jsonb)
       FROM public.purchase_items pi JOIN public.variants v ON v.id = pi.variant_id WHERE pi.purchase_id = pu.id) AS items
    FROM public.purchases pu LEFT JOIN public.suppliers s ON s.id = pu.supplier_id
    WHERE pu.status IN ('ordered', 'partially_received', 'received')
    ORDER BY pu.created_at DESC LIMIT 30
  ) po;

  RETURN jsonb_build_object(
    'location_scoped', v_enforce_loc,
    'locations', v_locations,
    'balances', v_balances,
    'movements', v_movements,
    'purchases', v_purchases
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.staff_inventory_operation(p_payload JSONB)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_actor UUID := auth.uid();
  v_op TEXT := COALESCE(p_payload ->> 'operation', '');
  v_loc_id UUID := NULLIF(p_payload ->> 'location_id', '')::uuid;
  v_to_loc_id UUID := NULLIF(p_payload ->> 'to_location_id', '')::uuid;
  v_variant_id UUID := NULLIF(p_payload ->> 'variant_id', '')::uuid;
  v_qty INTEGER := COALESCE((p_payload ->> 'qty_delta')::integer, 0);
  v_reason TEXT := trim(COALESCE(p_payload ->> 'reason', ''));
  v_idemp TEXT := NULLIF(trim(COALESCE(p_payload ->> 'idempotency_key', '')), '');
  v_enforce_loc BOOLEAN := FALSE;
  v_bal RECORD;
  v_to_bal RECORD;
  v_mov_id UUID;
BEGIN
  IF v_actor IS NULL OR NOT public.app_is_staff_active(v_actor) OR NOT public.app_is_mfa_verified() THEN
    RAISE EXCEPTION 'Active staff MFA (aal2) session required';
  END IF;
  IF length(v_reason) < 3 THEN
    RAISE EXCEPTION 'Reason (min 3 characters) is required for inventory operations';
  END IF;

  SELECT COALESCE(enforce_location_scope, FALSE) INTO v_enforce_loc FROM public.staff_profiles WHERE user_id = v_actor;
  IF v_enforce_loc AND v_loc_id IS NOT NULL THEN
    IF NOT EXISTS (SELECT 1 FROM public.staff_location_assignments WHERE user_id = v_actor AND location_id = v_loc_id) THEN
      RAISE EXCEPTION 'Forbidden: stock location outside your assigned operational scope';
    END IF;
  END IF;

  IF v_op IN ('adjust', 'damage', 'physical_count') THEN
    IF NOT (public.app_has_permission('inventory:adjust') OR public.app_has_permission('inventory:write')) THEN
      RAISE EXCEPTION 'Missing inventory:adjust permission';
    END IF;
    IF v_qty = 0 THEN RAISE EXCEPTION 'Non-zero quantity change required'; END IF;

    SELECT * INTO v_bal FROM public.inventory_balances WHERE variant_id = v_variant_id AND location_id = v_loc_id FOR UPDATE;
    IF NOT FOUND THEN
      IF v_qty < 0 THEN RAISE EXCEPTION 'Cannot reduce unstocked location below zero'; END IF;
      INSERT INTO public.inventory_balances (variant_id, location_id, on_hand_qty, reserved_qty)
      VALUES (v_variant_id, v_loc_id, v_qty, 0) RETURNING * INTO v_bal;
    ELSE
      IF v_bal.on_hand_qty + v_qty < v_bal.reserved_qty THEN
        RAISE EXCEPTION 'Cannot reduce on-hand stock below active reserved quantity (%)', v_bal.reserved_qty;
      END IF;
      UPDATE public.inventory_balances SET on_hand_qty = on_hand_qty + v_qty, updated_at = NOW() WHERE id = v_bal.id;
    END IF;

    INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, reference_type, reason, idempotency_key, actor_id)
    VALUES (v_variant_id, v_loc_id, 'adjustment', v_qty, 'staff_inventory', CASE WHEN v_op = 'damage' THEN 'DAMAGE: ' || v_reason WHEN v_op = 'physical_count' THEN 'COUNT: ' || v_reason ELSE v_reason END, v_idemp, v_actor)
    RETURNING id INTO v_mov_id;

  ELSIF v_op = 'transfer' THEN
    IF NOT (public.app_has_permission('inventory:transfer') OR public.app_has_permission('inventory:write')) THEN
      RAISE EXCEPTION 'Missing inventory:transfer permission';
    END IF;
    IF v_qty <= 0 OR v_loc_id = v_to_loc_id THEN RAISE EXCEPTION 'Valid positive transfer qty and distinct locations required'; END IF;

    SELECT * INTO v_bal FROM public.inventory_balances WHERE variant_id = v_variant_id AND location_id = v_loc_id FOR UPDATE;
    IF NOT FOUND OR (v_bal.on_hand_qty - v_bal.reserved_qty) < v_qty THEN
      RAISE EXCEPTION 'Insufficient available stock at source location';
    END IF;

    UPDATE public.inventory_balances SET on_hand_qty = on_hand_qty - v_qty, updated_at = NOW() WHERE id = v_bal.id;
    SELECT * INTO v_to_bal FROM public.inventory_balances WHERE variant_id = v_variant_id AND location_id = v_to_loc_id FOR UPDATE;
    IF NOT FOUND THEN
      INSERT INTO public.inventory_balances (variant_id, location_id, on_hand_qty, reserved_qty, avg_cost_paise)
      VALUES (v_variant_id, v_to_loc_id, v_qty, 0, v_bal.avg_cost_paise);
    ELSE
      UPDATE public.inventory_balances SET on_hand_qty = on_hand_qty + v_qty, updated_at = NOW() WHERE id = v_to_bal.id;
    END IF;

    INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, reference_type, reason, actor_id)
    VALUES (v_variant_id, v_loc_id, 'transfer_out', -v_qty, 'transfer', v_reason, v_actor) RETURNING id INTO v_mov_id;
    INSERT INTO public.inventory_movements (variant_id, location_id, movement_type, qty_delta, reference_type, reason, actor_id)
    VALUES (v_variant_id, v_to_loc_id, 'transfer_in', v_qty, 'transfer', v_reason, v_actor);
  ELSE
    RAISE EXCEPTION 'Unsupported inventory operation: %', v_op;
  END IF;

  INSERT INTO public.audit_logs (actor_id, action, entity_type, entity_id, reason, changes_redacted)
  VALUES (v_actor, 'staff_inventory_' || v_op, 'inventory_movements', v_mov_id::text, v_reason, jsonb_build_object('variant_id', v_variant_id, 'qty_delta', v_qty));

  UPDATE public.staff_profiles SET last_activity_at = NOW() WHERE user_id = v_actor;
  RETURN v_mov_id;
END;
$$;

-- Staff Customer Directory (data minimization + masked contact unless customers:contact_read)
CREATE OR REPLACE FUNCTION public.staff_list_customers(p_params JSONB DEFAULT '{}'::jsonb)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_uid UUID := public.app_require_admin_perm('customers:read', TRUE);
  v_q TEXT := trim(COALESCE(p_params ->> 'q', ''));
  v_show_contact BOOLEAN := public.app_has_permission('customers:contact_read');
  v_rows JSONB;
BEGIN
  SELECT COALESCE(jsonb_agg(row_to_json(c)), '[]'::jsonb) INTO v_rows
  FROM (
    SELECT
      cu.id, cu.full_name, cu.customer_type, (cu.status = 'suspended') AS is_blocked, cu.created_at,
      CASE WHEN v_show_contact THEN cu.email
           ELSE CASE WHEN cu.email IS NOT NULL THEN LEFT(cu.email, 2) || '***@' || split_part(cu.email, '@', 2) ELSE NULL END END AS email_masked,
      CASE WHEN v_show_contact THEN cu.phone
           ELSE CASE WHEN cu.phone IS NOT NULL THEN '******' || RIGHT(cu.phone, 4) ELSE NULL END END AS phone_masked,
      (SELECT COUNT(*) FROM public.orders o WHERE o.customer_id = cu.id) AS orders_count,
      (SELECT COUNT(*) FROM public.support_tickets st WHERE st.customer_id = cu.id AND st.status NOT IN ('resolved','closed')) AS open_tickets_count
    FROM public.customers cu
    WHERE v_q = '' OR cu.full_name ILIKE '%' || v_q || '%' OR (v_show_contact AND (COALESCE(cu.email,'') ILIKE '%' || v_q || '%' OR COALESCE(cu.phone,'') ILIKE '%' || v_q || '%'))
    ORDER BY cu.created_at DESC
    LIMIT 60
  ) c;

  RETURN jsonb_build_object('can_view_contact', v_show_contact, 'rows', v_rows);
END;
$$;

CREATE OR REPLACE FUNCTION public.staff_get_customer_detail(p_customer_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_actor UUID := public.app_require_admin_perm('customers:read', TRUE);
  v_show_contact BOOLEAN := public.app_has_permission('customers:contact_read');
  v_cust RECORD;
  v_orders JSONB;
  v_tickets JSONB;
BEGIN
  SELECT * INTO v_cust FROM public.customers WHERE id = p_customer_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'Customer not found'; END IF;

  IF v_show_contact THEN
    INSERT INTO public.audit_logs (actor_id, action, entity_type, entity_id, reason)
    VALUES (v_actor, 'staff_customer_contact_viewed', 'customers', p_customer_id::text, 'Authorized support/order lookup');
  END IF;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id', o.id, 'order_number', o.order_number, 'order_status', o.order_status,
    'payment_status', o.payment_status, 'total_paise', o.total_paise, 'created_at', o.created_at
  ) ORDER BY o.created_at DESC), '[]'::jsonb) INTO v_orders
  FROM public.orders o WHERE o.customer_id = p_customer_id LIMIT 20;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id', t.id, 'ticket_ref', t.ticket_ref, 'subject', t.subject, 'status', t.status, 'priority', t.priority, 'created_at', t.created_at
  ) ORDER BY t.created_at DESC), '[]'::jsonb) INTO v_tickets
  FROM public.support_tickets t WHERE t.customer_id = p_customer_id;

  RETURN jsonb_build_object(
    'can_view_contact', v_show_contact,
    'customer', jsonb_build_object(
      'id', v_cust.id,
      'full_name', v_cust.full_name,
      'customer_type', v_cust.customer_type,
      'is_blocked', (v_cust.status = 'suspended'),
      'created_at', v_cust.created_at,
      'email', CASE WHEN v_show_contact THEN v_cust.email ELSE CASE WHEN v_cust.email IS NOT NULL THEN LEFT(v_cust.email, 2) || '***@' || split_part(v_cust.email, '@', 2) ELSE NULL END END,
      'phone', CASE WHEN v_show_contact THEN v_cust.phone ELSE CASE WHEN v_cust.phone IS NOT NULL THEN '******' || RIGHT(v_cust.phone, 4) ELSE NULL END END
    ),
    'orders', v_orders,
    'tickets', v_tickets
  );
END;
$$;

-- Shipments & Returns Inspection RPCs
CREATE OR REPLACE FUNCTION public.staff_list_shipments()
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_uid UUID := public.app_require_admin_perm('shipments:read', TRUE);
  v_ready_orders JSONB;
  v_shipments JSONB;
BEGIN
  SELECT COALESCE(jsonb_agg(row_to_json(ro)), '[]'::jsonb) INTO v_ready_orders
  FROM (
    SELECT o.id, o.order_number, o.order_status, o.payment_status, o.fulfilment_status, o.created_at,
           oa.city, oa.state, oa.pincode
    FROM public.orders o
    LEFT JOIN public.order_addresses oa ON oa.order_id = o.id AND oa.address_type = 'shipping'
    WHERE o.order_status IN ('confirmed','processing')
      AND EXISTS (SELECT 1 FROM public.payment_records pr WHERE pr.order_id = o.id AND pr.status IN ('captured','authorized','cod_pending','cod_collected'))
      AND NOT EXISTS (SELECT 1 FROM public.shipments s WHERE s.order_id = o.id AND s.status NOT IN ('cancelled'))
    ORDER BY o.created_at DESC LIMIT 40
  ) ro;

  SELECT COALESCE(jsonb_agg(row_to_json(sh)), '[]'::jsonb) INTO v_shipments
  FROM (
    SELECT s.id, s.order_id, o.order_number, s.carrier, s.awb_number, s.tracking_url, s.status,
           s.dispatched_at, s.delivered_at, s.estimated_delivery_date, s.created_at,
           (SELECT COALESCE(jsonb_agg(row_to_json(te) ORDER BY te.occurred_at DESC), '[]'::jsonb) FROM public.tracking_events te WHERE te.shipment_id = s.id) AS events
    FROM public.shipments s
    JOIN public.orders o ON o.id = s.order_id
    ORDER BY s.created_at DESC LIMIT 60
  ) sh;

  RETURN jsonb_build_object('awaiting_dispatch', v_ready_orders, 'shipments', v_shipments);
END;
$$;

CREATE OR REPLACE FUNCTION public.staff_manage_shipment(p_payload JSONB)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_actor UUID := auth.uid();
  v_action TEXT := COALESCE(p_payload ->> 'action', '');
  v_order_id UUID := NULLIF(p_payload ->> 'order_id', '')::uuid;
  v_ship_id UUID := NULLIF(p_payload ->> 'shipment_id', '')::uuid;
  v_status TEXT := p_payload ->> 'status';
  v_carrier TEXT := COALESCE(NULLIF(trim(COALESCE(p_payload ->> 'carrier', '')), ''), 'manual_local');
  v_awb TEXT := NULLIF(trim(COALESCE(p_payload ->> 'awb_number', '')), '');
  v_note TEXT := trim(COALESCE(p_payload ->> 'description', ''));
  v_loc TEXT := trim(COALESCE(p_payload ->> 'location', ''));
  v_has_valid_pay BOOLEAN := FALSE;
  v_order RECORD;
BEGIN
  IF v_actor IS NULL OR NOT public.app_is_staff_active(v_actor) OR NOT public.app_is_mfa_verified() THEN
    RAISE EXCEPTION 'Active staff MFA (aal2) session required';
  END IF;

  IF v_action = 'create' THEN
    IF NOT (public.app_has_permission('shipments:create') OR public.app_has_permission('orders:write')) THEN
      RAISE EXCEPTION 'Missing shipments:create permission';
    END IF;
    SELECT * INTO v_order FROM public.orders WHERE id = v_order_id FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Order not found'; END IF;
    SELECT EXISTS (SELECT 1 FROM public.payment_records pr WHERE pr.order_id = v_order_id AND pr.status IN ('captured','authorized','cod_pending','cod_collected')) INTO v_has_valid_pay;
    IF NOT v_has_valid_pay OR v_order.order_status IN ('pending_payment','cancelled') THEN
      RAISE EXCEPTION 'Cannot create shipment before payment verification';
    END IF;

    INSERT INTO public.shipments (order_id, carrier, awb_number, tracking_url, status, dispatched_at, estimated_delivery_date, assigned_to)
    VALUES (v_order_id, v_carrier, v_awb, NULLIF(trim(COALESCE(p_payload ->> 'tracking_url', '')), ''), 'dispatched', NOW(), NULLIF(p_payload ->> 'estimated_delivery_date', '')::date, v_actor)
    RETURNING id INTO v_ship_id;

    INSERT INTO public.tracking_events (shipment_id, status, location, description)
    VALUES (v_ship_id, 'dispatched', NULLIF(v_loc, ''), COALESCE(NULLIF(v_note, ''), 'Dispatched via ' || v_carrier));

    UPDATE public.orders SET order_status = 'shipped', fulfilment_status = 'dispatched', updated_at = NOW() WHERE id = v_order_id;
    UPDATE public.fulfilment_groups SET status = 'dispatched', updated_at = NOW() WHERE order_id = v_order_id;
    INSERT INTO public.order_status_history (order_id, from_status, to_status, note, actor_id)
    VALUES (v_order_id, v_order.order_status, 'shipped', 'Shipment created (' || v_carrier || COALESCE(' / ' || v_awb, '') || ')', v_actor);

  ELSIF v_action = 'update_status' THEN
    IF NOT (public.app_has_permission('shipments:update') OR public.app_has_permission('orders:write')) THEN
      RAISE EXCEPTION 'Missing shipments:update permission';
    END IF;
    IF v_status NOT IN ('pending','packed','dispatched','in_transit','delivered','rto','cancelled') THEN
      RAISE EXCEPTION 'Invalid shipment status %', v_status;
    END IF;

    SELECT order_id INTO v_order_id FROM public.shipments WHERE id = v_ship_id FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Shipment not found'; END IF;

    UPDATE public.shipments
    SET status = v_status,
        delivered_at = CASE WHEN v_status = 'delivered' THEN NOW() ELSE delivered_at END,
        updated_at = NOW()
    WHERE id = v_ship_id;

    INSERT INTO public.tracking_events (shipment_id, status, location, description)
    VALUES (v_ship_id, v_status, NULLIF(v_loc, ''), COALESCE(NULLIF(v_note, ''), 'Status updated to ' || v_status));

    IF v_status = 'delivered' THEN
      UPDATE public.orders SET order_status = 'delivered', fulfilment_status = 'delivered', updated_at = NOW() WHERE id = v_order_id;
      UPDATE public.fulfilment_groups SET status = 'delivered', updated_at = NOW() WHERE order_id = v_order_id;
      INSERT INTO public.order_status_history (order_id, from_status, to_status, note, actor_id)
      VALUES (v_order_id, 'shipped', 'delivered', 'Delivered confirmation recorded by staff', v_actor);
    END IF;
  ELSE
    RAISE EXCEPTION 'Unsupported shipment action %', v_action;
  END IF;

  INSERT INTO public.audit_logs (actor_id, action, entity_type, entity_id, reason, changes_redacted)
  VALUES (v_actor, 'staff_shipment_' || v_action, 'shipments', v_ship_id::text, NULLIF(v_note, ''), jsonb_build_object('status', v_status, 'carrier', v_carrier));
  UPDATE public.staff_profiles SET last_activity_at = NOW() WHERE user_id = v_actor;
  RETURN v_ship_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.staff_list_returns()
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_uid UUID := public.app_require_admin_perm('returns:read', TRUE);
  v_rows JSONB;
BEGIN
  SELECT COALESCE(jsonb_agg(row_to_json(r)), '[]'::jsonb) INTO v_rows
  FROM (
    SELECT ret.id, ret.order_id, o.order_number, ret.return_type, ret.status, ret.reason, ret.decision_reason, ret.created_at,
      COALESCE(c.full_name, 'Guest') AS customer_name,
      (SELECT COALESCE(jsonb_agg(jsonb_build_object(
        'id', ri.id, 'order_item_id', ri.order_item_id, 'qty', ri.qty, 'inspection_outcome', ri.inspection_outcome,
        'restock_qty', ri.restock_qty, 'sku', oi.sku_snapshot, 'title', oi.product_title_snapshot, 'variant', oi.variant_label_snapshot
      )), '[]'::jsonb) FROM public.return_items ri JOIN public.order_items oi ON oi.id = ri.order_item_id WHERE ri.return_id = ret.id) AS items
    FROM public.returns ret
    JOIN public.orders o ON o.id = ret.order_id
    LEFT JOIN public.customers c ON c.id = ret.customer_id
    ORDER BY ret.created_at DESC LIMIT 60
  ) r;

  RETURN jsonb_build_object('rows', v_rows);
END;
$$;

CREATE OR REPLACE FUNCTION public.staff_inspect_return(p_payload JSONB)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_actor UUID := public.app_require_admin_perm('returns:inspect', TRUE);
  v_ret_id UUID := (p_payload ->> 'return_id')::uuid;
  v_new_status TEXT := p_payload ->> 'status';
  v_notes TEXT := trim(COALESCE(p_payload ->> 'decision_reason', ''));
  v_item JSONB;
  v_ret RECORD;
BEGIN
  SELECT * INTO v_ret FROM public.returns WHERE id = v_ret_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Return request not found'; END IF;

  -- Staff inspection may mark received / inspected_pass / inspected_fail; never 'refunded' directly
  IF v_new_status NOT IN ('received', 'inspected_pass', 'inspected_fail') THEN
    RAISE EXCEPTION 'Staff inspection status must be received, inspected_pass, or inspected_fail (refund approval is owner-only)';
  END IF;

  UPDATE public.returns
  SET status = v_new_status,
      decision_reason = COALESCE(NULLIF(v_notes, ''), decision_reason),
      reviewed_by = v_actor,
      updated_at = NOW()
  WHERE id = v_ret_id;

  IF p_payload ? 'items' THEN
    FOR v_item IN SELECT value FROM jsonb_array_elements(p_payload -> 'items')
    LOOP
      UPDATE public.return_items
      SET inspection_outcome = COALESCE(v_item ->> 'inspection_outcome', inspection_outcome),
          restock_qty = CASE WHEN COALESCE(v_item ->> 'inspection_outcome', '') = 'fail_damaged' THEN 0 ELSE COALESCE((v_item ->> 'restock_qty')::integer, restock_qty) END
      WHERE id = (v_item ->> 'id')::uuid AND return_id = v_ret_id;
    END LOOP;
  END IF;

  INSERT INTO public.audit_logs (actor_id, action, entity_type, entity_id, reason, changes_redacted)
  VALUES (v_actor, 'staff_return_inspected', 'returns', v_ret_id::text, NULLIF(v_notes, ''), jsonb_build_object('status', v_new_status));
  UPDATE public.staff_profiles SET last_activity_at = NOW() WHERE user_id = v_actor;
END;
$$;

-- Staff Tasks RPCs
CREATE OR REPLACE FUNCTION public.staff_list_tasks(p_params JSONB DEFAULT '{}'::jsonb)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_uid UUID := public.app_require_admin_perm('tasks:read', TRUE);
  v_is_manager BOOLEAN := public.app_has_role('owner') OR public.app_has_permission('tasks:assign');
  v_rows JSONB;
BEGIN
  SELECT COALESCE(jsonb_agg(row_to_json(t)), '[]'::jsonb) INTO v_rows
  FROM (
    SELECT tk.*, COALESCE(sp.first_name || ' ' || sp.last_name, p.full_name) AS assignee_name
    FROM public.staff_tasks tk
    LEFT JOIN public.profiles p ON p.id = tk.assigned_to
    LEFT JOIN public.staff_profiles sp ON sp.user_id = tk.assigned_to
    WHERE (v_is_manager OR tk.assigned_to = v_uid)
      AND (NULLIF(p_params ->> 'status', '') IS NULL OR tk.status = p_params ->> 'status')
      AND (NULLIF(p_params ->> 'category', '') IS NULL OR tk.category = p_params ->> 'category')
    ORDER BY CASE tk.status WHEN 'completed' THEN 2 WHEN 'cancelled' THEN 3 ELSE 1 END, tk.due_at ASC NULLS LAST, tk.created_at DESC
    LIMIT 100
  ) t;

  RETURN jsonb_build_object('can_assign', v_is_manager, 'rows', v_rows);
END;
$$;

CREATE OR REPLACE FUNCTION public.staff_upsert_task(p_payload JSONB)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_actor UUID := public.app_require_admin_perm('tasks:assign', TRUE);
  v_id UUID := NULLIF(p_payload ->> 'id', '')::uuid;
  v_ref TEXT := 'TSK-' || UPPER(SUBSTRING(REPLACE(gen_random_uuid()::text, '-', ''), 1, 6));
  v_assignee UUID := NULLIF(p_payload ->> 'assigned_to', '')::uuid;
  v_title TEXT := trim(COALESCE(p_payload ->> 'title', ''));
BEGIN
  IF v_id IS NULL THEN
    IF v_title = '' THEN RAISE EXCEPTION 'Task title is required'; END IF;
    INSERT INTO public.staff_tasks (
      task_ref, title, description, category, priority, status, department,
      assigned_to, assigned_by, related_type, related_id, due_at
    )
    VALUES (
      v_ref, v_title, trim(COALESCE(p_payload ->> 'description', '')),
      COALESCE(NULLIF(p_payload ->> 'category', ''), 'general'),
      COALESCE(NULLIF(p_payload ->> 'priority', ''), 'normal'),
      CASE WHEN v_assignee IS NOT NULL THEN 'assigned' ELSE 'pending' END,
      COALESCE(NULLIF(p_payload ->> 'department', ''), 'operations'),
      v_assignee, v_actor,
      NULLIF(p_payload ->> 'related_type', ''), NULLIF(p_payload ->> 'related_id', ''),
      NULLIF(p_payload ->> 'due_at', '')::timestamptz
    ) RETURNING id INTO v_id;

    INSERT INTO public.staff_task_history (task_id, actor_id, from_status, to_status, note)
    VALUES (v_id, v_actor, NULL, CASE WHEN v_assignee IS NOT NULL THEN 'assigned' ELSE 'pending' END, 'Task created');
  ELSE
    UPDATE public.staff_tasks
    SET title = COALESCE(NULLIF(v_title, ''), title),
        description = COALESCE(p_payload ->> 'description', description),
        priority = COALESCE(NULLIF(p_payload ->> 'priority', ''), priority),
        assigned_to = COALESCE(v_assignee, assigned_to),
        due_at = COALESCE(NULLIF(p_payload ->> 'due_at', '')::timestamptz, due_at)
    WHERE id = v_id;
  END IF;

  IF v_assignee IS NOT NULL THEN
    INSERT INTO public.notifications (category, title, message, entity_type, entity_id, recipient_user_id, action_url)
    VALUES ('task', 'Task Assigned: ' || COALESCE(NULLIF(v_title, ''), v_ref), 'Priority: ' || COALESCE(p_payload ->> 'priority', 'normal'), 'staff_tasks', v_id::text, v_assignee, '/staff/tasks');
  END IF;

  INSERT INTO public.audit_logs (actor_id, action, entity_type, entity_id, reason)
  VALUES (v_actor, 'staff_task_upserted', 'staff_tasks', v_id::text, 'Task assignment/update');
  RETURN v_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.staff_transition_task(
  p_task_id UUID,
  p_status TEXT,
  p_completion_notes TEXT DEFAULT NULL
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_actor UUID := public.app_require_admin_perm('tasks:update', TRUE);
  v_task RECORD;
  v_is_manager BOOLEAN := public.app_has_role('owner') OR public.app_has_permission('tasks:assign');
BEGIN
  SELECT * INTO v_task FROM public.staff_tasks WHERE id = p_task_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Task not found'; END IF;
  IF NOT v_is_manager AND v_task.assigned_to <> v_actor THEN
    RAISE EXCEPTION 'Forbidden: you may only update tasks assigned to you';
  END IF;
  IF p_status NOT IN ('pending','assigned','in_progress','blocked','completed','cancelled') THEN
    RAISE EXCEPTION 'Invalid task status %', p_status;
  END IF;

  UPDATE public.staff_tasks
  SET status = p_status,
      completed_at = CASE WHEN p_status = 'completed' THEN NOW() ELSE completed_at END,
      completion_notes = COALESCE(NULLIF(trim(COALESCE(p_completion_notes, '')), ''), completion_notes)
  WHERE id = p_task_id;

  INSERT INTO public.staff_task_history (task_id, actor_id, from_status, to_status, note)
  VALUES (p_task_id, v_actor, v_task.status, p_status, NULLIF(trim(COALESCE(p_completion_notes, '')), ''));

  INSERT INTO public.audit_logs (actor_id, action, entity_type, entity_id, reason, changes_redacted)
  VALUES (v_actor, 'staff_task_transition', 'staff_tasks', p_task_id::text, p_completion_notes, jsonb_build_object('from', v_task.status, 'to', p_status));
  UPDATE public.staff_profiles SET last_activity_at = NOW() WHERE user_id = v_actor;
END;
$$;

-- Support Ticket RPCs (Staff + Minimal Storefront Customer Submission)
CREATE OR REPLACE FUNCTION public.staff_list_tickets(p_params JSONB DEFAULT '{}'::jsonb)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_uid UUID := public.app_require_admin_perm('support:read', TRUE);
  v_show_contact BOOLEAN := public.app_has_permission('customers:contact_read');
  v_rows JSONB;
BEGIN
  SELECT COALESCE(jsonb_agg(row_to_json(tk)), '[]'::jsonb) INTO v_rows
  FROM (
    SELECT t.id, t.ticket_ref, t.subject, t.category, t.priority, t.status, t.assigned_to, t.created_at, t.updated_at,
           o.order_number, COALESCE(c.full_name, 'Customer') AS customer_name,
           CASE WHEN v_show_contact THEN c.email ELSE NULL END AS customer_email,
           COALESCE(sp.first_name || ' ' || sp.last_name, p.full_name) AS assignee_name
    FROM public.support_tickets t
    LEFT JOIN public.customers c ON c.id = t.customer_id
    LEFT JOIN public.orders o ON o.id = t.order_id
    LEFT JOIN public.profiles p ON p.id = t.assigned_to
    LEFT JOIN public.staff_profiles sp ON sp.user_id = t.assigned_to
    WHERE (NULLIF(p_params ->> 'status', '') IS NULL OR t.status = p_params ->> 'status')
    ORDER BY t.created_at DESC LIMIT 80
  ) tk;

  RETURN jsonb_build_object('rows', v_rows);
END;
$$;

CREATE OR REPLACE FUNCTION public.staff_get_ticket_detail(p_ticket_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_uid UUID := public.app_require_admin_perm('support:read', TRUE);
  v_ticket JSONB;
  v_msgs JSONB;
BEGIN
  SELECT jsonb_build_object(
    'id', t.id, 'ticket_ref', t.ticket_ref, 'subject', t.subject, 'description', t.description,
    'category', t.category, 'priority', t.priority, 'status', t.status, 'assigned_to', t.assigned_to,
    'resolution_summary', t.resolution_summary, 'order_id', t.order_id, 'customer_id', t.customer_id,
    'created_at', t.created_at, 'updated_at', t.updated_at
  ) INTO v_ticket FROM public.support_tickets t WHERE t.id = p_ticket_id;

  IF v_ticket IS NULL THEN RAISE EXCEPTION 'Support ticket not found'; END IF;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id', m.id, 'sender_type', m.sender_type, 'is_internal_note', m.is_internal_note,
    'body', m.body, 'created_at', m.created_at,
    'sender_name', COALESCE(p.full_name, m.sender_type)
  ) ORDER BY m.created_at ASC), '[]'::jsonb) INTO v_msgs
  FROM public.support_ticket_messages m LEFT JOIN public.profiles p ON p.id = m.sender_id
  WHERE m.ticket_id = p_ticket_id;

  RETURN jsonb_build_object('ticket', v_ticket, 'messages', v_msgs);
END;
$$;

CREATE OR REPLACE FUNCTION public.staff_manage_ticket(p_payload JSONB)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_actor UUID := auth.uid();
  v_action TEXT := COALESCE(p_payload ->> 'action', '');
  v_ticket_id UUID := NULLIF(p_payload ->> 'ticket_id', '')::uuid;
  v_ref TEXT := 'TKT-' || UPPER(SUBSTRING(REPLACE(gen_random_uuid()::text, '-', ''), 1, 6));
  v_ticket RECORD;
  v_is_owner BOOLEAN := public.app_has_role('owner');
BEGIN
  IF v_actor IS NULL OR NOT public.app_is_staff_active(v_actor) OR NOT public.app_is_mfa_verified() THEN
    RAISE EXCEPTION 'Active staff MFA (aal2) session required';
  END IF;

  IF v_action = 'create' THEN
    IF NOT public.app_has_permission('support:create') THEN RAISE EXCEPTION 'Missing support:create permission'; END IF;
    INSERT INTO public.support_tickets (ticket_ref, customer_id, order_id, subject, description, category, priority, status, assigned_to, created_by)
    VALUES (
      v_ref, NULLIF(p_payload ->> 'customer_id', '')::uuid, NULLIF(p_payload ->> 'order_id', '')::uuid,
      trim(COALESCE(p_payload ->> 'subject', '')), trim(COALESCE(p_payload ->> 'description', '')),
      COALESCE(NULLIF(p_payload ->> 'category', ''), 'general_enquiry'),
      COALESCE(NULLIF(p_payload ->> 'priority', ''), 'normal'),
      'assigned', v_actor, v_actor
    ) RETURNING id INTO v_ticket_id;

  ELSIF v_action IN ('reply', 'internal_note') THEN
    IF NOT public.app_has_permission('support:respond') THEN RAISE EXCEPTION 'Missing support:respond permission'; END IF;
    SELECT * INTO v_ticket FROM public.support_tickets WHERE id = v_ticket_id FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Ticket not found'; END IF;

    INSERT INTO public.support_ticket_messages (ticket_id, sender_id, sender_type, is_internal_note, body)
    VALUES (v_ticket_id, v_actor, CASE WHEN v_is_owner THEN 'owner' ELSE 'staff' END, (v_action = 'internal_note'), trim(COALESCE(p_payload ->> 'body', '')));

    UPDATE public.support_tickets
    SET first_response_at = COALESCE(first_response_at, CASE WHEN v_action = 'reply' THEN NOW() ELSE NULL END),
        status = CASE WHEN v_action = 'reply' AND status = 'open' THEN 'in_progress' ELSE status END
    WHERE id = v_ticket_id;

  ELSIF v_action = 'update_status' THEN
    IF NOT public.app_has_permission('support:resolve') THEN RAISE EXCEPTION 'Missing support:resolve permission'; END IF;
    SELECT * INTO v_ticket FROM public.support_tickets WHERE id = v_ticket_id FOR UPDATE;
    UPDATE public.support_tickets
    SET status = COALESCE(NULLIF(p_payload ->> 'status', ''), status),
        assigned_to = COALESCE(NULLIF(p_payload ->> 'assigned_to', '')::uuid, assigned_to),
        resolution_summary = COALESCE(NULLIF(p_payload ->> 'resolution_summary', ''), resolution_summary),
        resolved_at = CASE WHEN (p_payload ->> 'status') IN ('resolved','closed') THEN NOW() ELSE resolved_at END
    WHERE id = v_ticket_id;
    INSERT INTO public.support_ticket_history (ticket_id, actor_id, action, from_status, to_status, note)
    VALUES (v_ticket_id, v_actor, 'status_change', v_ticket.status, p_payload ->> 'status', p_payload ->> 'resolution_summary');
  ELSE
    RAISE EXCEPTION 'Unsupported ticket action %', v_action;
  END IF;

  INSERT INTO public.audit_logs (actor_id, action, entity_type, entity_id, reason)
  VALUES (v_actor, 'staff_ticket_' || v_action, 'support_tickets', v_ticket_id::text, p_payload ->> 'status');
  UPDATE public.staff_profiles SET last_activity_at = NOW() WHERE user_id = v_actor;
  RETURN v_ticket_id;
END;
$$;

-- Customer-safe minimal support submission (no internal notes leaked)
CREATE OR REPLACE FUNCTION public.storefront_create_support_ticket(p_payload JSONB)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_cust_id UUID := public.app_current_customer_id();
  v_ref TEXT := 'TKT-' || UPPER(SUBSTRING(REPLACE(gen_random_uuid()::text, '-', ''), 1, 6));
  v_id UUID;
BEGIN
  IF v_uid IS NULL OR v_cust_id IS NULL THEN
    RAISE EXCEPTION 'Please sign in as a customer to submit a support request';
  END IF;

  INSERT INTO public.support_tickets (ticket_ref, customer_id, order_id, subject, description, category, status, created_by)
  VALUES (
    v_ref, v_cust_id, NULLIF(p_payload ->> 'order_id', '')::uuid,
    trim(COALESCE(p_payload ->> 'subject', 'Customer Enquiry')),
    trim(COALESCE(p_payload ->> 'description', '')),
    COALESCE(NULLIF(p_payload ->> 'category', ''), 'general_enquiry'),
    'open', v_uid
  ) RETURNING id INTO v_id;

  INSERT INTO public.notifications (category, title, message, entity_type, entity_id, action_url)
  VALUES ('support', 'New Support Ticket ' || v_ref, LEFT(trim(COALESCE(p_payload ->> 'subject', '')), 120), 'support_tickets', v_id::text, '/staff/support/' || v_id::text);

  RETURN jsonb_build_object('id', v_id, 'ticket_ref', v_ref, 'status', 'open');
END;
$$;

-- Staff notifications, activity, performance reports & safe self-profile update
CREATE OR REPLACE FUNCTION public.staff_mark_notification_read(
  p_notification_id UUID DEFAULT NULL,
  p_mark_all BOOLEAN DEFAULT FALSE
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_uid UUID := auth.uid();
BEGIN
  IF v_uid IS NULL OR NOT public.app_is_staff_active(v_uid) THEN
    RAISE EXCEPTION 'Active staff session required';
  END IF;
  IF p_mark_all THEN
    UPDATE public.notifications SET is_read = TRUE, read_at = NOW()
    WHERE (recipient_user_id = v_uid OR recipient_user_id IS NULL) AND NOT is_read;
  ELSIF p_notification_id IS NOT NULL THEN
    UPDATE public.notifications SET is_read = TRUE, read_at = NOW()
    WHERE id = p_notification_id AND (recipient_user_id = v_uid OR recipient_user_id IS NULL OR public.app_has_role('owner'));
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION public.staff_get_reports(p_params JSONB DEFAULT '{}'::jsonb)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_team BOOLEAN := public.app_has_role('owner') OR public.app_has_permission('reports:team_read');
  v_start TIMESTAMPTZ := COALESCE(NULLIF(p_params ->> 'from', '')::timestamptz, NOW() - INTERVAL '30 days');
  v_end TIMESTAMPTZ := COALESCE(NULLIF(p_params ->> 'to', '')::timestamptz, NOW());
  v_rows JSONB;
BEGIN
  IF NOT (v_team OR public.app_has_permission('reports:self_read')) THEN
    RAISE EXCEPTION 'Missing reports permission';
  END IF;

  SELECT COALESCE(jsonb_agg(row_to_json(rep)), '[]'::jsonb) INTO v_rows
  FROM (
    SELECT
      sp.user_id, sp.staff_code, trim(sp.first_name || ' ' || sp.last_name) AS staff_name,
      sp.designation, sp.department, sp.status,
      (SELECT COUNT(*) FROM public.staff_tasks t WHERE t.assigned_to = sp.user_id AND t.created_at BETWEEN v_start AND v_end) AS tasks_assigned,
      (SELECT COUNT(*) FROM public.staff_tasks t WHERE t.assigned_to = sp.user_id AND t.status = 'completed' AND t.completed_at BETWEEN v_start AND v_end) AS tasks_completed,
      (SELECT COUNT(*) FROM public.staff_tasks t WHERE t.assigned_to = sp.user_id AND t.status IN ('pending','assigned','in_progress','blocked') AND t.due_at < NOW()) AS tasks_overdue,
      (SELECT ROUND(AVG(EXTRACT(EPOCH FROM (t.completed_at - t.created_at)) / 3600.0)::numeric, 2) FROM public.staff_tasks t WHERE t.assigned_to = sp.user_id AND t.status = 'completed' AND t.completed_at BETWEEN v_start AND v_end) AS avg_task_hours,
      (SELECT COUNT(*) FROM public.audit_logs a WHERE a.actor_id = sp.user_id AND a.action LIKE 'staff_order_%' AND a.created_at BETWEEN v_start AND v_end) AS order_actions,
      (SELECT COUNT(*) FROM public.inventory_movements im WHERE im.actor_id = sp.user_id AND im.created_at BETWEEN v_start AND v_end) AS inventory_ops,
      (SELECT COUNT(*) FROM public.support_tickets st WHERE st.assigned_to = sp.user_id AND st.status IN ('resolved','closed') AND st.resolved_at BETWEEN v_start AND v_end) AS tickets_resolved
    FROM public.staff_profiles sp
    WHERE v_team OR sp.user_id = v_uid
    ORDER BY sp.first_name
  ) rep;

  RETURN jsonb_build_object(
    'timezone', 'Asia/Kolkata',
    'from', v_start,
    'to', v_end,
    'attendance_hr_metrics', 'Not collected (outside Phase 3 scope)',
    'rows', v_rows
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.staff_update_my_profile(p_payload JSONB)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_uid UUID := auth.uid();
BEGIN
  IF v_uid IS NULL OR NOT public.app_is_staff_active(v_uid) THEN
    RAISE EXCEPTION 'Active staff session required';
  END IF;

  UPDATE public.profiles
  SET full_name = COALESCE(NULLIF(trim(p_payload ->> 'full_name'), ''), full_name),
      phone = COALESCE(NULLIF(trim(p_payload ->> 'mobile'), ''), phone),
      avatar_url = COALESCE(NULLIF(trim(p_payload ->> 'avatar_url'), ''), avatar_url),
      preferred_theme = COALESCE(NULLIF(p_payload ->> 'preferred_theme', ''), preferred_theme),
      preferred_locale = COALESCE(NULLIF(p_payload ->> 'preferred_locale', ''), preferred_locale)
  WHERE id = v_uid;

  UPDATE public.staff_profiles
  SET mobile = COALESCE(NULLIF(trim(p_payload ->> 'mobile'), ''), mobile),
      avatar_url = COALESCE(NULLIF(trim(p_payload ->> 'avatar_url'), ''), avatar_url),
      last_activity_at = NOW()
  WHERE user_id = v_uid;
END;
$$;

-- ----------------------------------------------------------------------------
-- SECTION 8: GRANTS, SCHEMA VERSION & POST-MIGRATION VERIFICATION
-- ----------------------------------------------------------------------------
REVOKE ALL ON FUNCTION public.staff_get_my_access() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.admin_create_staff_invitation(JSONB) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.staff_activate_invitation(TEXT, TEXT) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.admin_set_staff_status(UUID, TEXT, TEXT) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.admin_update_staff_profile(JSONB) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.admin_upsert_role(JSONB) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.admin_set_staff_permission_override(UUID, TEXT, TEXT, TEXT) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.staff_get_dashboard_payload() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.staff_list_orders(JSONB) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.staff_get_order_detail(UUID) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.staff_assign_order(UUID, UUID, TEXT, TEXT, TEXT) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.staff_process_order(JSONB) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.staff_list_products(JSONB) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.staff_save_product_operation(JSONB) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.staff_list_inventory(JSONB) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.staff_inventory_operation(JSONB) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.staff_list_customers(JSONB) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.staff_get_customer_detail(UUID) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.staff_list_shipments() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.staff_manage_shipment(JSONB) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.staff_list_returns() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.staff_inspect_return(JSONB) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.staff_list_tasks(JSONB) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.staff_upsert_task(JSONB) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.staff_transition_task(UUID, TEXT, TEXT) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.staff_list_tickets(JSONB) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.staff_get_ticket_detail(UUID) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.staff_manage_ticket(JSONB) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.storefront_create_support_ticket(JSONB) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.staff_mark_notification_read(UUID, BOOLEAN) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.staff_get_reports(JSONB) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.staff_update_my_profile(JSONB) FROM PUBLIC;

GRANT EXECUTE ON FUNCTION
  public.staff_get_my_access(),
  public.admin_create_staff_invitation(JSONB),
  public.staff_activate_invitation(TEXT, TEXT),
  public.admin_set_staff_status(UUID, TEXT, TEXT),
  public.admin_update_staff_profile(JSONB),
  public.admin_upsert_role(JSONB),
  public.admin_set_staff_permission_override(UUID, TEXT, TEXT, TEXT),
  public.staff_get_dashboard_payload(),
  public.staff_list_orders(JSONB),
  public.staff_get_order_detail(UUID),
  public.staff_assign_order(UUID, UUID, TEXT, TEXT, TEXT),
  public.staff_process_order(JSONB),
  public.staff_list_products(JSONB),
  public.staff_save_product_operation(JSONB),
  public.staff_list_inventory(JSONB),
  public.staff_inventory_operation(JSONB),
  public.staff_list_customers(JSONB),
  public.staff_get_customer_detail(UUID),
  public.staff_list_shipments(),
  public.staff_manage_shipment(JSONB),
  public.staff_list_returns(),
  public.staff_inspect_return(JSONB),
  public.staff_list_tasks(JSONB),
  public.staff_upsert_task(JSONB),
  public.staff_transition_task(UUID, TEXT, TEXT),
  public.staff_list_tickets(JSONB),
  public.staff_get_ticket_detail(UUID),
  public.staff_manage_ticket(JSONB),
  public.storefront_create_support_ticket(JSONB),
  public.staff_mark_notification_read(UUID, BOOLEAN),
  public.staff_get_reports(JSONB),
  public.staff_update_my_profile(JSONB)
TO authenticated;

INSERT INTO public.schema_versions (version, description)
VALUES ('3.0.0-phase3', 'Phase 3 Staff Panel, granular RBAC overrides, support tickets, tasks, and RLS hardening')
ON CONFLICT (version) DO NOTHING;

-- Post-migration verification queries (run & inspect results):
-- SELECT version, applied_at FROM public.schema_versions ORDER BY applied_at DESC;
-- SELECT COUNT(*) AS staff_profiles_count FROM public.staff_profiles;
-- SELECT COUNT(*) AS granular_permissions_count FROM public.permissions;
-- SELECT policyname, cmd FROM pg_policies WHERE schemaname = 'public' AND cmd = 'ALL' AND policyname LIKE '%admin_all';
