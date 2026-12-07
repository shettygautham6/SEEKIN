-- Apply after 3.0.0-phase3. This migration changes access rules only.
BEGIN;

DO $$
DECLARE
  v_payment_definition text;
  v_refund_definition text;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.schema_versions WHERE version = '3.0.0-phase3'
  ) THEN
    RAISE EXCEPTION 'Apply the Phase 3 staff upgrade before the access hardening migration';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM storage.buckets AS b WHERE b.id = 'private-documents' AND NOT b.public
  ) THEN
    RAISE EXCEPTION 'Expected a private private-documents Storage bucket';
  END IF;

  v_payment_definition := pg_get_functiondef(
    'public.admin_verify_manual_payment(uuid,text,text,text)'::regprocedure
  );
  v_refund_definition := pg_get_functiondef(
    'public.admin_record_refund(uuid,bigint,text,text)'::regprocedure
  );

  IF strpos(v_payment_definition, 'public.app_require_admin_perm(''finance:verify_payment'', TRUE)') = 0
     OR strpos(v_refund_definition, 'public.app_require_admin_perm(''finance:refund'', TRUE)') = 0 THEN
    RAISE EXCEPTION 'Expected Phase 3 owner finance permission and MFA guards on both RPCs';
  END IF;
END;
$$;

-- The owner Admin inventory and dashboard still use these tables and joins.
-- Staff use staff_list_inventory for location-scoped, cost-redacted reads.
DROP POLICY IF EXISTS inventory_balances_admin_select ON public.inventory_balances;
CREATE POLICY inventory_balances_admin_select ON public.inventory_balances
  FOR SELECT TO authenticated
  USING (public.app_has_role('owner') AND public.app_is_mfa_verified());

DROP POLICY IF EXISTS inventory_movements_admin_select ON public.inventory_movements;
CREATE POLICY inventory_movements_admin_select ON public.inventory_movements
  FOR SELECT TO authenticated
  USING (public.app_has_role('owner') AND public.app_is_mfa_verified());

-- Keep the RPCs callable by the signed-in owner through PostgREST.
-- The Phase 3 permission resolver denies the finance permissions to other roles.
REVOKE EXECUTE ON FUNCTION public.admin_verify_manual_payment(uuid, text, text, text)
  FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.admin_record_refund(uuid, bigint, text, text)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_verify_manual_payment(uuid, text, text, text)
  TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_record_refund(uuid, bigint, text, text)
  TO authenticated;

-- Keep proof metadata visible to its customer and the MFA-verified owner.
DROP POLICY IF EXISTS manual_pay_sub_self_or_admin_select ON public.manual_payment_submissions;
CREATE POLICY manual_pay_sub_self_or_admin_select ON public.manual_payment_submissions
  FOR SELECT TO authenticated
  USING (
    customer_id = public.app_current_customer_id()
    OR (public.app_has_role('owner') AND public.app_is_mfa_verified())
  );

-- Retain customer uploads and reads within their own proof folder.
-- Phase 2's additional orders/sellers read clauses granted broader access.
DROP POLICY IF EXISTS seekin_private_docs_customer_proof_select ON storage.objects;
CREATE POLICY seekin_private_docs_customer_proof_select ON storage.objects
  FOR SELECT TO authenticated
  USING (
    bucket_id = 'private-documents'
    AND (storage.foldername(name))[1] = 'payment-proofs'
    AND (storage.foldername(name))[2] = auth.uid()::text
  );

DROP POLICY IF EXISTS seekin_private_docs_owner_select ON storage.objects;
CREATE POLICY seekin_private_docs_owner_select ON storage.objects
  FOR SELECT TO authenticated
  USING (
    bucket_id = 'private-documents'
    AND public.app_has_role('owner')
    AND public.app_is_mfa_verified()
  );

INSERT INTO public.schema_versions (version, description)
VALUES ('3.0.1-access-hardening', 'Restrict direct inventory and private payment proof access')
ON CONFLICT (version) DO NOTHING;

COMMIT;
