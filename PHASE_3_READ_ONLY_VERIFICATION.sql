-- Step 2. Run block A on the existing SEEKIN database.
-- Run block B separately only when all three phase3_tables in A are true.
-- Return the JSON result of each block. Neither block changes database data.

-- BLOCK A BEGIN
WITH routine_specs(key, signature, marker) AS (
  VALUES
    ('settings_inspection', 'public.app_inspect_checkout_settings()', 'ready'),
    ('wholesale_quote_minimum', 'public.storefront_quote_checkout(jsonb)', 'minimum total quantity of 20 units'),
    ('wholesale_quote_state_fallback', 'public.storefront_quote_checkout(jsonb)',
      $marker$COALESCE(NULLIF(v_pin.state, ''), NULLIF(v_state, ''), v_origin_state)$marker$),
    ('wholesale_order_mode', 'public.storefront_place_order(jsonb)', 'v_checkout_mode'),
    ('wholesale_bulk_cart', 'public.storefront_sync_cart(jsonb,text)', 'LEAST(500,'),
    ('owner_payment_guard', 'public.admin_verify_manual_payment(uuid,text,text,text)',
      $marker$public.app_require_admin_perm('finance:verify_payment', TRUE)$marker$),
    ('owner_refund_guard', 'public.admin_record_refund(uuid,bigint,text,text)',
      $marker$public.app_require_admin_perm('finance:refund', TRUE)$marker$),
    ('finance_owner_lock', 'public.app_has_permission(text)', 'IF v_owner_only THEN'),
    ('mfa_required_by_guard', 'public.app_require_admin_perm(text,boolean)', 'p_require_mfa AND NOT public.app_is_mfa_verified()'),
    ('mfa_aal2', 'public.app_is_mfa_verified()', $marker$= 'aal2'$marker$),
    ('staff_inventory_location_scope', 'public.staff_list_inventory(jsonb)', 'sla.location_id = ib.location_id'),
    ('staff_inventory_movement_scope', 'public.staff_list_inventory(jsonb)', 'sla.location_id = im.location_id'),
    ('staff_inventory_cost_redaction', 'public.staff_list_inventory(jsonb)', 'CASE WHEN v_can_cost THEN ib.avg_cost_paise ELSE NULL END'),
    ('staff_inventory_mfa', 'public.staff_list_inventory(jsonb)',
      $marker$public.app_require_admin_perm('inventory:read', TRUE)$marker$)
), routines AS (
  SELECT *, to_regprocedure(signature) AS oid FROM routine_specs
), address_matches AS (
  SELECT a.customer_id, a.label, a.is_default, c.profile_id
  FROM public.addresses a
  JOIN public.customers c ON c.id = a.customer_id
  WHERE a.line1 ILIKE '%Demo Residency%' OR a.line2 ILIKE '%Demo Residency%'
), table_policies AS (
  SELECT schemaname, tablename, policyname, permissive, roles, cmd, qual, with_check
  FROM pg_policies
  WHERE (schemaname = 'storage' AND tablename = 'objects')
     OR (schemaname = 'public' AND tablename IN
       ('inventory_balances', 'inventory_movements', 'manual_payment_submissions'))
)
SELECT jsonb_build_object(
  'postgres_version', current_setting('server_version'),
  'schema_versions', (SELECT jsonb_agg(jsonb_build_object('version', version, 'applied_at', applied_at)
                                      ORDER BY applied_at DESC, version) FROM public.schema_versions),
  'phase3_tables', jsonb_build_object(
    'staff_profiles', to_regclass('public.staff_profiles') IS NOT NULL,
    'staff_location_assignments', to_regclass('public.staff_location_assignments') IS NOT NULL,
    'staff_permission_overrides', to_regclass('public.staff_permission_overrides') IS NOT NULL),
  'routine_checks', (SELECT jsonb_object_agg(key, jsonb_build_object(
    'exists', oid IS NOT NULL,
    'marker_present', COALESCE(strpos(pg_get_functiondef(oid), marker) > 0, false),
    'authenticated_execute', has_function_privilege('authenticated', oid, 'EXECUTE'),
    'anon_execute', has_function_privilege('anon', oid, 'EXECUTE'))) FROM routines),
  'cart_quantity_constraint', (SELECT pg_get_constraintdef(oid) FROM pg_constraint
    WHERE conrelid = to_regclass('public.cart_items') AND conname = 'cart_items_qty_check'),
  'permission_count', (SELECT count(*) FROM public.permissions),
  'role_grants', (SELECT COALESCE(jsonb_agg(jsonb_build_object('role', r.code, 'perm', p.code)
                                             ORDER BY r.code, p.code), '[]'::jsonb)
    FROM public.role_permissions rp
    JOIN public.roles r ON r.id = rp.role_id
    JOIN public.permissions p ON p.id = rp.permission_id
    WHERE p.code IN ('inventory:read', 'inventory:adjust', 'inventory:transfer', 'inventory:receive',
                     'catalogue:cost_read', 'finance:verify_payment', 'finance:refund')),
  'legacy_all_policies', (SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'schema', schemaname, 'table', tablename, 'name', policyname)), '[]'::jsonb)
    FROM pg_policies WHERE cmd = 'ALL' AND right(policyname, 10) = '_admin_all'
      AND (schemaname = 'public' OR (schemaname = 'storage' AND tablename = 'objects'))),
  'rls_enabled', (SELECT jsonb_object_agg(n.nspname || '.' || c.relname, c.relrowsecurity)
    FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE c.oid IN (to_regclass('public.inventory_balances'), to_regclass('public.inventory_movements'),
                    to_regclass('public.manual_payment_submissions'), to_regclass('storage.objects'))),
  'policies', (SELECT COALESCE(jsonb_agg(to_jsonb(p) ORDER BY schemaname, tablename, policyname), '[]'::jsonb)
               FROM table_policies p),
  'bucket_privacy', (SELECT jsonb_object_agg(id, b.public) FROM storage.buckets b
                     WHERE id IN ('private-documents', 'product-media')),
  'address_cleanup_impact', (SELECT jsonb_build_object(
    'matching_addresses', count(*), 'affected_customers', count(DISTINCT customer_id),
    'matches_linked_to_login_profiles', count(*) FILTER (WHERE profile_id IS NOT NULL),
    'matches_with_default_flag', count(*) FILTER (WHERE is_default),
    'matches_with_other_labels', count(*) FILTER (WHERE label NOT ILIKE '%Demo Residency%'))
    FROM address_matches),
  'address_inbound_foreign_keys', (SELECT COALESCE(jsonb_agg(jsonb_build_object(
     'table', conrelid::regclass::text, 'constraint', conname, 'definition', pg_get_constraintdef(oid))), '[]'::jsonb)
     FROM pg_constraint WHERE contype = 'f' AND confrelid = 'public.addresses'::regclass),
  'custom_address_delete_triggers', (SELECT COALESCE(jsonb_agg(tgname ORDER BY tgname), '[]'::jsonb)
     FROM pg_trigger WHERE tgrelid = 'public.addresses'::regclass AND NOT tgisinternal AND (tgtype & 8) <> 0)
) AS seekin_read_only_verification;
-- BLOCK A END

-- BLOCK B BEGIN
WITH eligible_profiles AS (
  SELECT p.id, p.is_active
  FROM public.profiles p
  WHERE EXISTS (
    SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id = ur.role_id
    WHERE ur.user_id = p.id AND ur.is_active
      AND (r.code IN ('owner', 'staff_manager', 'staff_inventory', 'staff_orders', 'staff_support')
           OR NOT r.is_system)
  )
)
SELECT jsonb_build_object(
  'backfill', (SELECT jsonb_build_object(
    'eligible_profiles', count(*),
    'missing_staff_profile', count(*) FILTER (WHERE sp.user_id IS NULL),
    'active_profiles_with_active_staff', count(*) FILTER (WHERE p.is_active AND sp.status = 'active'),
    'status_mismatch_review', count(*) FILTER (
      WHERE sp.user_id IS NOT NULL AND (p.is_active IS DISTINCT FROM (sp.status = 'active'))))
    FROM eligible_profiles p LEFT JOIN public.staff_profiles sp ON sp.user_id = p.id),
  'scoped_staff', (SELECT jsonb_build_object(
    'active_scoped', count(*) FILTER (WHERE sp.status = 'active' AND sp.enforce_location_scope),
    'active_scoped_without_active_location', count(*) FILTER (WHERE sp.status = 'active'
      AND sp.enforce_location_scope AND NOT EXISTS (
        SELECT 1 FROM public.staff_location_assignments sla
        JOIN public.stock_locations sl ON sl.id = sla.location_id
        WHERE sla.user_id = sp.user_id AND sl.is_active)))
    FROM public.staff_profiles sp),
  'sensitive_overrides', (SELECT COALESCE(jsonb_agg(to_jsonb(o) ORDER BY code, effect), '[]'::jsonb)
    FROM (SELECT p.code, spo.effect, count(*)
          FROM public.staff_permission_overrides spo
          JOIN public.permissions p ON p.id = spo.permission_id
          WHERE p.code IN ('inventory:read', 'catalogue:cost_read', 'finance:verify_payment', 'finance:refund')
          GROUP BY p.code, spo.effect) o)
) AS seekin_phase3_backfill_verification;
-- BLOCK B END
