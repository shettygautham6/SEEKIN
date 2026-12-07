-- Pending review. Apply only after the Phase 3 support RPC is deployed.
BEGIN;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.schema_versions WHERE version = '3.0.0-phase3')
     OR to_regprocedure('public.storefront_create_support_ticket(jsonb)') IS NULL THEN
    RAISE EXCEPTION 'The Phase 3 support RPC must be installed first';
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION public.storefront_create_support_ticket(p_payload JSONB)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_cust_id UUID := public.app_current_customer_id();
  v_order_id UUID := NULLIF(p_payload ->> 'order_id', '')::uuid;
  v_ref TEXT := 'TKT-' || UPPER(SUBSTRING(REPLACE(gen_random_uuid()::text, '-', ''), 1, 6));
  v_id UUID;
BEGIN
  IF v_uid IS NULL OR v_cust_id IS NULL THEN
    RAISE EXCEPTION 'Please sign in as a customer to submit a support request';
  END IF;

  IF v_order_id IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.orders o WHERE o.id = v_order_id AND o.customer_id = v_cust_id
  ) THEN
    RAISE EXCEPTION 'This order cannot be linked to your support request';
  END IF;

  INSERT INTO public.support_tickets (ticket_ref, customer_id, order_id, subject, description, category, status, created_by)
  VALUES (
    v_ref, v_cust_id, v_order_id,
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

COMMIT;
