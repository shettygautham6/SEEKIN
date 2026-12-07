-- ============================================================================
-- SNEAKIN — Step 8: Razorpay Payment Gateway, GST, Invoices & Production Config
-- File: step_8_payments_gst_prod.sql
-- Version: 4.0.0-step8-payments-gst
-- Safety Rules:
--   * Strictly additive, idempotent, non-destructive. Preserves all live data.
--   * Review carefully and execute manually in Supabase SQL Editor.
--   * NEVER store RAZORPAY_KEY_SECRET, RAZORPAY_WEBHOOK_SECRET, or SMTP secrets in SQL tables.
-- ============================================================================

BEGIN;

-- ----------------------------------------------------------------------------
-- 1. RAZORPAY ORDER TRACKING, ATTEMPTS & IDEMPOTENT WEBHOOK LOGS
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.razorpay_orders (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id UUID NOT NULL REFERENCES public.orders(id) ON DELETE CASCADE,
  customer_id UUID REFERENCES public.customers(id) ON DELETE SET NULL,
  user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  razorpay_order_id TEXT NOT NULL UNIQUE,
  amount_paise BIGINT NOT NULL CHECK (amount_paise > 0),
  currency TEXT NOT NULL DEFAULT 'INR' CHECK (currency = 'INR'),
  receipt TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'created' CHECK (status IN ('created', 'attempted', 'paid', 'failed', 'expired')),
  is_test_mode BOOLEAN NOT NULL DEFAULT TRUE,
  items_snapshot JSONB NOT NULL DEFAULT '[]'::jsonb,
  notes_json JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_razorpay_orders_order_id ON public.razorpay_orders(order_id);

CREATE TABLE IF NOT EXISTS public.payment_attempts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id UUID NOT NULL REFERENCES public.orders(id) ON DELETE CASCADE,
  customer_id UUID REFERENCES public.customers(id) ON DELETE SET NULL,
  user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  razorpay_order_id TEXT,
  razorpay_payment_id TEXT,
  method TEXT,
  amount_paise BIGINT NOT NULL DEFAULT 0 CHECK (amount_paise >= 0),
  currency TEXT NOT NULL DEFAULT 'INR',
  status TEXT NOT NULL CHECK (status IN ('initiated', 'authorized', 'captured', 'failed', 'cancelled', 'verification_failed')),
  error_code TEXT,
  error_description TEXT,
  provider_payload JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_payment_attempts_order_id ON public.payment_attempts(order_id, created_at DESC);

CREATE TABLE IF NOT EXISTS public.webhook_events (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  provider TEXT NOT NULL DEFAULT 'razorpay',
  event_id TEXT NOT NULL UNIQUE,
  event_type TEXT NOT NULL,
  razorpay_order_id TEXT,
  razorpay_payment_id TEXT,
  signature_verified BOOLEAN NOT NULL DEFAULT FALSE,
  processing_status TEXT NOT NULL DEFAULT 'received' CHECK (processing_status IN ('received', 'processed', 'duplicate_ignored', 'failed')),
  payload_json JSONB NOT NULL,
  error_message TEXT,
  processed_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_webhook_events_payment_id ON public.webhook_events(razorpay_payment_id);

-- ----------------------------------------------------------------------------
-- 2. ADDITIVE EXTENSIONS TO EXISTING PAYMENTS, REFUNDS, RECONCILIATION & INVOICES
-- ----------------------------------------------------------------------------
ALTER TABLE public.payment_records ADD COLUMN IF NOT EXISTS razorpay_order_id TEXT;
ALTER TABLE public.payment_records ADD COLUMN IF NOT EXISTS razorpay_payment_id TEXT;
ALTER TABLE public.payment_records ADD COLUMN IF NOT EXISTS razorpay_signature_verified BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE public.payment_records ADD COLUMN IF NOT EXISTS payment_method_detail TEXT;
ALTER TABLE public.payment_records ADD COLUMN IF NOT EXISTS currency TEXT NOT NULL DEFAULT 'INR';
ALTER TABLE public.payment_records ADD COLUMN IF NOT EXISTS raw_provider_status TEXT;
ALTER TABLE public.payment_records ADD COLUMN IF NOT EXISTS captured_at TIMESTAMPTZ;

CREATE UNIQUE INDEX IF NOT EXISTS uq_payment_records_razorpay_payment_id
  ON public.payment_records(razorpay_payment_id)
  WHERE razorpay_payment_id IS NOT NULL;

ALTER TABLE public.payment_records DROP CONSTRAINT IF EXISTS payment_records_method_check;
ALTER TABLE public.payment_records
  ADD CONSTRAINT payment_records_method_check
  CHECK (method IN ('demo_manual', 'cod', 'bank_transfer', 'upi_demo', 'card_demo', 'razorpay_manual_upi', 'razorpay_test', 'razorpay'));

ALTER TABLE public.refunds ADD COLUMN IF NOT EXISTS razorpay_refund_id TEXT;
ALTER TABLE public.refunds ADD COLUMN IF NOT EXISTS provider_status TEXT;
ALTER TABLE public.refunds ADD COLUMN IF NOT EXISTS refund_mode TEXT DEFAULT 'manual';

CREATE UNIQUE INDEX IF NOT EXISTS uq_refunds_razorpay_refund_id
  ON public.refunds(razorpay_refund_id)
  WHERE razorpay_refund_id IS NOT NULL;

ALTER TABLE public.reconciliation_records DROP CONSTRAINT IF EXISTS reconciliation_records_source_type_check;
ALTER TABLE public.reconciliation_records
  ADD CONSTRAINT reconciliation_records_source_type_check
  CHECK (source_type IN ('demo_payment', 'razorpay_test', 'razorpay_live', 'cod', 'bank_transfer', 'supplier_payable', 'seller_liability'));

CREATE SEQUENCE IF NOT EXISTS public.live_invoice_seq START 1001;

ALTER TABLE public.invoices ADD COLUMN IF NOT EXISTS customer_gstin TEXT;
ALTER TABLE public.invoices ADD COLUMN IF NOT EXISTS buyer_name_snapshot TEXT;
ALTER TABLE public.invoices ADD COLUMN IF NOT EXISTS seller_address_snapshot TEXT;
ALTER TABLE public.invoices ADD COLUMN IF NOT EXISTS discount_paise BIGINT NOT NULL DEFAULT 0;
ALTER TABLE public.invoices ADD COLUMN IF NOT EXISTS shipping_paise BIGINT NOT NULL DEFAULT 0;
ALTER TABLE public.invoices ADD COLUMN IF NOT EXISTS cgst_total_paise BIGINT NOT NULL DEFAULT 0;
ALTER TABLE public.invoices ADD COLUMN IF NOT EXISTS sgst_total_paise BIGINT NOT NULL DEFAULT 0;
ALTER TABLE public.invoices ADD COLUMN IF NOT EXISTS igst_total_paise BIGINT NOT NULL DEFAULT 0;
ALTER TABLE public.invoices ADD COLUMN IF NOT EXISTS is_void BOOLEAN NOT NULL DEFAULT FALSE;

CREATE UNIQUE INDEX IF NOT EXISTS uq_invoices_active_order_id
  ON public.invoices(order_id)
  WHERE is_void = FALSE;

-- ----------------------------------------------------------------------------
-- 3. NON-SECRET BUSINESS PROFILE, INVOICE & NOTIFICATION SETTINGS
-- ----------------------------------------------------------------------------
INSERT INTO public.settings (key, value_json, is_configured, is_public_safe, description)
VALUES
  (
    'business_profile',
    jsonb_build_object(
      'legal_name', 'SNEAKIN Retail',
      'brand_name', 'SNEAKIN — Best or Nothing',
      'address', '',
      'support_email', '',
      'support_phone', '',
      'website_url', ''
    ),
    FALSE,
    TRUE,
    'Public business profile used on order confirmations, invoices, and customer care headers'
  ),
  (
    'invoice_config',
    jsonb_build_object(
      'prefix', 'INV',
      'demo_prefix', 'INV-DEMO',
      'auto_issue_on_paid', TRUE,
      'auto_issue_on_cod', TRUE,
      'footer_note', 'All transactions follow SNEAKIN INR & GST billing policies.'
    ),
    TRUE,
    FALSE,
    'Invoice numbering prefix and automatic issuance rules'
  ),
  (
    'notification_config',
    jsonb_build_object(
      'email_provider', 'queued_only',
      'sender_name', 'SNEAKIN Orders',
      'sender_email', '',
      'send_order_confirmation', TRUE,
      'send_payment_receipt', TRUE,
      'send_refund_notice', TRUE
    ),
    TRUE,
    FALSE,
    'Non-secret transactional email preferences (API/SMTP credentials live strictly in Edge Function secrets)'
  )
ON CONFLICT (key) DO NOTHING;

-- ----------------------------------------------------------------------------
-- 4. RLS POLICIES (CUSTOMER READ-OWN, OWNER AUDIT, SERVICE_ROLE BACKEND ONLY)
-- ----------------------------------------------------------------------------
ALTER TABLE public.razorpay_orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payment_attempts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.webhook_events ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS razorpay_orders_customer_select ON public.razorpay_orders;
CREATE POLICY razorpay_orders_customer_select ON public.razorpay_orders
  FOR SELECT TO authenticated
  USING (
    user_id = auth.uid()
    OR EXISTS (
      SELECT 1 FROM public.customers c
      WHERE c.id = razorpay_orders.customer_id AND c.profile_id = auth.uid()
    )
    OR (public.app_has_role('owner') AND public.app_is_mfa_verified())
  );

DROP POLICY IF EXISTS payment_attempts_customer_select ON public.payment_attempts;
CREATE POLICY payment_attempts_customer_select ON public.payment_attempts
  FOR SELECT TO authenticated
  USING (
    user_id = auth.uid()
    OR EXISTS (
      SELECT 1 FROM public.customers c
      WHERE c.id = payment_attempts.customer_id AND c.profile_id = auth.uid()
    )
    OR (public.app_has_role('owner') AND public.app_is_mfa_verified())
  );

DROP POLICY IF EXISTS webhook_events_owner_select ON public.webhook_events;
CREATE POLICY webhook_events_owner_select ON public.webhook_events
  FOR SELECT TO authenticated
  USING (public.app_has_role('owner') AND public.app_is_mfa_verified());

-- ----------------------------------------------------------------------------
-- 5. ATOMIC INVOICE ISSUANCE, STOREFRONT PLACEMENT & SERVER VERIFICATION RPCs
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.backend_issue_order_invoice(p_order_id UUID)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_inv_id UUID;
  v_order RECORD;
  v_gst RECORD;
  v_biz RECORD;
  v_inv_cfg RECORD;
  v_cust RECORD;
  v_ship_addr RECORD;
  v_prefix TEXT;
  v_inv_number TEXT;
  v_issuer_name TEXT;
  v_cgst BIGINT := 0;
  v_sgst BIGINT := 0;
  v_igst BIGINT := 0;
BEGIN
  SELECT id INTO v_inv_id FROM public.invoices WHERE order_id = p_order_id AND is_void = FALSE LIMIT 1;
  IF FOUND THEN
    RETURN v_inv_id;
  END IF;

  SELECT * INTO v_order FROM public.orders WHERE id = p_order_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Order % not found for invoice issuance', p_order_id;
  END IF;

  SELECT * INTO v_gst FROM public.settings WHERE key = 'gst_config';
  SELECT * INTO v_biz FROM public.settings WHERE key = 'business_profile';
  SELECT * INTO v_inv_cfg FROM public.settings WHERE key = 'invoice_config';
  SELECT * INTO v_cust FROM public.customers WHERE id = v_order.customer_id;
  SELECT * INTO v_ship_addr FROM public.order_addresses WHERE order_id = p_order_id AND address_type = 'shipping' LIMIT 1;

  v_prefix := CASE
    WHEN v_order.is_demo_order THEN COALESCE(NULLIF(v_inv_cfg.value_json ->> 'demo_prefix', ''), 'INV-DEMO')
    ELSE COALESCE(NULLIF(v_inv_cfg.value_json ->> 'prefix', ''), 'INV')
  END;

  v_inv_number := v_prefix || '-' || to_char(NOW(), 'YYYY') || '-' ||
    CASE WHEN v_order.is_demo_order THEN nextval('public.demo_invoice_seq')::text ELSE nextval('public.live_invoice_seq')::text END;

  v_issuer_name := COALESCE(NULLIF(trim(v_biz.value_json ->> 'legal_name'), ''), 'SNEAKIN Retail');
  IF COALESCE((v_gst.value_json ->> 'is_gst_registered')::boolean, FALSE) THEN
    v_issuer_name := v_issuer_name || ' (GSTIN ' || COALESCE(NULLIF(v_gst.value_json ->> 'gstin', ''), 'UNVERIFIED') || ')';
  END IF;
  IF v_order.is_demo_order THEN
    v_issuer_name := v_issuer_name || ' • DEMO';
  END IF;

  SELECT COALESCE(SUM(cgst_paise), 0), COALESCE(SUM(sgst_paise), 0), COALESCE(SUM(igst_paise), 0)
  INTO v_cgst, v_sgst, v_igst
  FROM public.order_items WHERE order_id = p_order_id;

  INSERT INTO public.invoices (
    invoice_number, order_id, issuer_name, issuer_gstin, buyer_gstin, customer_gstin,
    buyer_name_snapshot, seller_address_snapshot, place_of_supply_state,
    subtotal_paise, discount_paise, shipping_paise, tax_paise,
    cgst_total_paise, sgst_total_paise, igst_total_paise, total_paise, is_demo_invoice
  )
  VALUES (
    v_inv_number,
    v_order.id,
    v_issuer_name,
    NULLIF(trim(COALESCE(v_gst.value_json ->> 'gstin', '')), ''),
    v_order.billing_gstin,
    v_order.billing_gstin,
    COALESCE(v_ship_addr.recipient_name, v_cust.full_name, 'Customer'),
    NULLIF(trim(COALESCE(v_biz.value_json ->> 'address', '')), ''),
    v_order.place_of_supply_state,
    GREATEST(0, v_order.subtotal_paise - v_order.discount_paise - CASE WHEN v_order.tax_inclusive THEN v_order.tax_paise ELSE 0 END),
    v_order.discount_paise,
    v_order.shipping_paise,
    v_order.tax_paise,
    v_cgst,
    v_sgst,
    v_igst,
    v_order.total_paise,
    v_order.is_demo_order
  )
  RETURNING id INTO v_inv_id;

  INSERT INTO public.invoice_items (
    invoice_id, order_item_id, sku_snapshot, description_snapshot, hsn_snapshot,
    qty, taxable_paise, cgst_paise, sgst_paise, igst_paise, line_total_paise
  )
  SELECT v_inv_id, oi.id, oi.sku_snapshot, oi.product_title_snapshot || ' — ' || oi.variant_label_snapshot,
         oi.hsn_snapshot, oi.qty, oi.taxable_paise, oi.cgst_paise, oi.sgst_paise, oi.igst_paise, oi.line_total_paise
  FROM public.order_items oi WHERE oi.order_id = p_order_id;

  RETURN v_inv_id;
END;
$$;

-- Server-verified Razorpay payment confirmation (ONLY callable by trusted Edge Functions via service_role)
CREATE OR REPLACE FUNCTION public.backend_confirm_razorpay_payment(p_payload JSONB)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_order_id UUID := NULLIF(p_payload ->> 'order_id', '')::uuid;
  v_rp_order_id TEXT := NULLIF(trim(COALESCE(p_payload ->> 'razorpay_order_id', '')), '');
  v_rp_pay_id TEXT := NULLIF(trim(COALESCE(p_payload ->> 'razorpay_payment_id', '')), '');
  v_amount BIGINT := COALESCE((p_payload ->> 'amount_paise')::bigint, -1);
  v_currency TEXT := UPPER(COALESCE(p_payload ->> 'currency', 'INR'));
  v_method_detail TEXT := NULLIF(trim(COALESCE(p_payload ->> 'method_detail', '')), '');
  v_provider_status TEXT := LOWER(COALESCE(p_payload ->> 'provider_status', 'captured'));
  v_source TEXT := COALESCE(p_payload ->> 'source', 'checkout_verify');
  v_is_test BOOLEAN := COALESCE((p_payload ->> 'is_test_mode')::boolean, TRUE);
  v_order RECORD;
  v_pay RECORD;
  v_res RECORD;
  v_bal RECORD;
  v_oi RECORD;
  v_needed INTEGER;
  v_take INTEGER;
  v_inv_id UUID;
BEGIN
  IF v_order_id IS NULL OR v_rp_order_id IS NULL OR v_rp_pay_id IS NULL THEN
    RAISE EXCEPTION 'order_id, razorpay_order_id, and razorpay_payment_id are required';
  END IF;

  IF v_currency <> 'INR' THEN
    RAISE EXCEPTION 'Currency mismatch: expected INR, got %', v_currency;
  END IF;

  SELECT * INTO v_order FROM public.orders WHERE id = v_order_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Order % not found', v_order_id;
  END IF;

  IF v_amount <> v_order.total_paise THEN
    RAISE EXCEPTION 'Payment amount mismatch (% vs order %)', v_amount, v_order.total_paise;
  END IF;

  -- Idempotency guard: already captured under the same payment ID
  IF v_order.payment_status = 'captured' AND EXISTS (
    SELECT 1 FROM public.payment_records pr WHERE pr.order_id = v_order.id AND pr.razorpay_payment_id = v_rp_pay_id AND pr.status = 'captured'
  ) THEN
    SELECT id INTO v_inv_id FROM public.invoices WHERE order_id = v_order.id AND is_void = FALSE LIMIT 1;
    RETURN jsonb_build_object(
      'ok', TRUE,
      'duplicate', TRUE,
      'order_id', v_order.id,
      'order_number', v_order.order_number,
      'payment_status', v_order.payment_status,
      'order_status', v_order.order_status,
      'invoice_id', v_inv_id
    );
  END IF;

  -- Commit active reservations OR allocate available stock safely if expired
  IF EXISTS (SELECT 1 FROM public.reservations WHERE reference_key = v_order.id::text AND status = 'active') THEN
    FOR v_res IN
      SELECT * FROM public.reservations WHERE reference_key = v_order.id::text AND status = 'active'
      ORDER BY variant_id, location_id FOR UPDATE
    LOOP
      SELECT id, on_hand_qty, reserved_qty, avg_cost_paise INTO v_bal
      FROM public.inventory_balances WHERE variant_id = v_res.variant_id AND location_id = v_res.location_id FOR UPDATE;

      UPDATE public.inventory_balances
      SET reserved_qty = GREATEST(0, reserved_qty - v_res.qty),
          on_hand_qty = on_hand_qty - v_res.qty,
          updated_at = NOW()
      WHERE id = v_bal.id;

      UPDATE public.reservations SET status = 'committed', updated_at = NOW() WHERE id = v_res.id;

      INSERT INTO public.inventory_movements (
        variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, reference_id, reason
      )
      VALUES (
        v_res.variant_id, v_res.location_id, 'sale', -v_res.qty, v_bal.avg_cost_paise,
        'order', v_order.id::text, 'Razorpay verified (' || v_source || ') order ' || v_order.order_number
      );
    END LOOP;
  ELSIF v_order.order_status = 'pending_payment' THEN
    FOR v_oi IN SELECT variant_id, qty, sku_snapshot FROM public.order_items WHERE order_id = v_order.id ORDER BY variant_id
    LOOP
      v_needed := v_oi.qty;
      FOR v_bal IN
        SELECT id, location_id, on_hand_qty, reserved_qty, avg_cost_paise
        FROM public.inventory_balances WHERE variant_id = v_oi.variant_id AND (on_hand_qty - reserved_qty) > 0
        ORDER BY location_id FOR UPDATE
      LOOP
        EXIT WHEN v_needed <= 0;
        v_take := LEAST(v_needed, v_bal.on_hand_qty - v_bal.reserved_qty);
        UPDATE public.inventory_balances SET on_hand_qty = on_hand_qty - v_take, updated_at = NOW() WHERE id = v_bal.id;
        INSERT INTO public.inventory_movements (
          variant_id, location_id, movement_type, qty_delta, unit_cost_paise, reference_type, reference_id, reason
        )
        VALUES (
          v_oi.variant_id, v_bal.location_id, 'sale', -v_take, v_bal.avg_cost_paise,
          'order', v_order.id::text, 'Razorpay late verification (' || v_source || ') order ' || v_order.order_number
        );
        v_needed := v_needed - v_take;
      END LOOP;
      IF v_needed > 0 THEN
        RAISE EXCEPTION 'Insufficient concurrent stock for SKU %', v_oi.sku_snapshot;
      END IF;
    END LOOP;
  END IF;

  UPDATE public.razorpay_orders SET status = 'paid', updated_at = NOW() WHERE razorpay_order_id = v_rp_order_id;

  SELECT * INTO v_pay FROM public.payment_records WHERE order_id = v_order.id ORDER BY recorded_at DESC LIMIT 1 FOR UPDATE;
  IF FOUND THEN
    UPDATE public.payment_records
    SET method = CASE WHEN v_is_test THEN 'razorpay_test' ELSE 'razorpay' END,
        provider_ref = v_rp_pay_id,
        razorpay_order_id = v_rp_order_id,
        razorpay_payment_id = v_rp_pay_id,
        razorpay_signature_verified = TRUE,
        payment_method_detail = v_method_detail,
        raw_provider_status = v_provider_status,
        status = 'captured',
        is_demo = v_is_test,
        captured_at = NOW(),
        recorded_at = NOW()
    WHERE id = v_pay.id;
  ELSE
    INSERT INTO public.payment_records (
      order_id, method, provider_ref, razorpay_order_id, razorpay_payment_id,
      razorpay_signature_verified, payment_method_detail, raw_provider_status,
      amount_paise, currency, status, is_demo, captured_at
    )
    VALUES (
      v_order.id, CASE WHEN v_is_test THEN 'razorpay_test' ELSE 'razorpay' END,
      v_rp_pay_id, v_rp_order_id, v_rp_pay_id, TRUE, v_method_detail, v_provider_status,
      v_order.total_paise, 'INR', 'captured', v_is_test, NOW()
    );
  END IF;

  UPDATE public.orders
  SET payment_status = 'captured',
      order_status = CASE WHEN order_status = 'pending_payment' THEN 'confirmed' ELSE order_status END,
      updated_at = NOW()
  WHERE id = v_order.id;

  INSERT INTO public.payment_attempts (
    order_id, customer_id, razorpay_order_id, razorpay_payment_id,
    method, amount_paise, currency, status, provider_payload
  )
  VALUES (
    v_order.id, v_order.customer_id, v_rp_order_id, v_rp_pay_id,
    COALESCE(v_method_detail, 'razorpay'), v_amount, v_currency, 'captured',
    COALESCE(p_payload -> 'raw_payload', '{}'::jsonb)
  );

  v_inv_id := public.backend_issue_order_invoice(v_order.id);

  INSERT INTO public.order_status_history (order_id, from_status, to_status, note)
  VALUES (
    v_order.id,
    v_order.order_status,
    CASE WHEN v_order.order_status = 'pending_payment' THEN 'confirmed' ELSE v_order.order_status END,
    'Server-verified Razorpay payment ' || v_rp_pay_id || ' (' || v_source || ')'
  );

  INSERT INTO public.reconciliation_records (
    source_type, reference_id, expected_paise, settled_paise, status, notes
  )
  VALUES (
    CASE WHEN v_is_test THEN 'razorpay_test' ELSE 'razorpay_live' END,
    v_rp_pay_id,
    v_order.total_paise,
    v_amount,
    'matched',
    'Verified order ' || v_order.order_number || ' via ' || v_source
  );

  INSERT INTO public.notifications (category, title, message, entity_type, entity_id, dedupe_key, channel, delivery_status)
  VALUES (
    'order',
    'Payment Confirmed for ' || v_order.order_number,
    'Razorpay Payment ' || v_rp_pay_id || ' verified (' || v_order.total_paise || ' paise)',
    'orders', v_order.id::text, 'rzp-paid-' || v_rp_pay_id, 'in_app', 'unread'
  ) ON CONFLICT (dedupe_key) DO NOTHING;

  RETURN jsonb_build_object(
    'ok', TRUE,
    'duplicate', FALSE,
    'order_id', v_order.id,
    'order_number', v_order.order_number,
    'payment_status', 'captured',
    'order_status', CASE WHEN v_order.order_status = 'pending_payment' THEN 'confirmed' ELSE v_order.order_status END,
    'invoice_id', v_inv_id
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.backend_mark_razorpay_payment_failed(p_payload JSONB)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_order_id UUID := NULLIF(p_payload ->> 'order_id', '')::uuid;
  v_rp_order_id TEXT := NULLIF(trim(COALESCE(p_payload ->> 'razorpay_order_id', '')), '');
  v_rp_pay_id TEXT := NULLIF(trim(COALESCE(p_payload ->> 'razorpay_payment_id', '')), '');
  v_status TEXT := CASE WHEN (p_payload ->> 'status') = 'cancelled' THEN 'cancelled' ELSE 'failed' END;
  v_err_code TEXT := NULLIF(p_payload ->> 'error_code', '');
  v_err_desc TEXT := COALESCE(NULLIF(p_payload ->> 'error_description', ''), 'Payment failed or cancelled');
  v_order RECORD;
BEGIN
  SELECT * INTO v_order FROM public.orders WHERE id = v_order_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Order % not found', v_order_id;
  END IF;

  -- Never downgrade already captured orders
  IF v_order.payment_status = 'captured' THEN
    RETURN jsonb_build_object('ok', TRUE, 'ignored', TRUE, 'reason', 'Order already captured');
  END IF;

  UPDATE public.orders
  SET payment_status = 'failed', updated_at = NOW()
  WHERE id = v_order.id;

  IF v_rp_order_id IS NOT NULL THEN
    UPDATE public.razorpay_orders SET status = 'failed', updated_at = NOW() WHERE razorpay_order_id = v_rp_order_id;
  END IF;

  INSERT INTO public.payment_attempts (
    order_id, customer_id, razorpay_order_id, razorpay_payment_id,
    amount_paise, status, error_code, error_description, provider_payload
  )
  VALUES (
    v_order.id, v_order.customer_id, v_rp_order_id, v_rp_pay_id,
    v_order.total_paise, v_status, v_err_code, v_err_desc, COALESCE(p_payload -> 'raw_payload', '{}'::jsonb)
  );

  RETURN jsonb_build_object('ok', TRUE, 'order_id', v_order.id, 'payment_status', 'failed');
END;
$$;

CREATE OR REPLACE FUNCTION public.backend_record_razorpay_refund(p_payload JSONB)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_payment_id UUID := NULLIF(p_payload ->> 'payment_id', '')::uuid;
  v_rp_refund_id TEXT := NULLIF(trim(COALESCE(p_payload ->> 'razorpay_refund_id', '')), '');
  v_amount BIGINT := COALESCE((p_payload ->> 'amount_paise')::bigint, 0);
  v_reason TEXT := COALESCE(NULLIF(trim(p_payload ->> 'reason'), ''), 'Customer refund');
  v_actor UUID := NULLIF(p_payload ->> 'actor_id', '')::uuid;
  v_pay RECORD;
  v_refund_id UUID;
BEGIN
  IF v_payment_id IS NULL OR v_amount <= 0 THEN
    RAISE EXCEPTION 'Valid payment_id and positive amount_paise required';
  END IF;

  IF v_rp_refund_id IS NOT NULL THEN
    SELECT id INTO v_refund_id FROM public.refunds WHERE razorpay_refund_id = v_rp_refund_id;
    IF FOUND THEN
      RETURN jsonb_build_object('ok', TRUE, 'duplicate', TRUE, 'refund_id', v_refund_id);
    END IF;
  END IF;

  SELECT * INTO v_pay FROM public.payment_records WHERE id = v_payment_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Payment record % not found', v_payment_id;
  END IF;

  INSERT INTO public.refunds (
    payment_id, order_id, amount_paise, reason, status,
    razorpay_refund_id, provider_status, refund_mode, idempotency_key, created_by
  )
  VALUES (
    v_pay.id, v_pay.order_id, v_amount, v_reason, 'recorded',
    v_rp_refund_id, COALESCE(p_payload ->> 'provider_status', 'processed'), 'razorpay', v_rp_refund_id, v_actor
  )
  RETURNING id INTO v_refund_id;

  UPDATE public.orders
  SET payment_status = CASE
    WHEN (SELECT COALESCE(SUM(amount_paise), 0) FROM public.refunds WHERE order_id = v_pay.order_id AND status = 'recorded') >= v_pay.amount_paise
    THEN 'refunded' ELSE 'partially_refunded'
  END,
  updated_at = NOW()
  WHERE id = v_pay.order_id;

  RETURN jsonb_build_object('ok', TRUE, 'duplicate', FALSE, 'refund_id', v_refund_id, 'order_id', v_pay.order_id);
END;
$$;

CREATE OR REPLACE FUNCTION public.storefront_get_public_business_info()
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_biz RECORD;
  v_gst RECORD;
  v_ship RECORD;
BEGIN
  SELECT value_json INTO v_biz FROM public.settings WHERE key = 'business_profile';
  SELECT value_json INTO v_gst FROM public.settings WHERE key = 'gst_config';
  SELECT value_json INTO v_ship FROM public.settings WHERE key = 'shipping_config';
  RETURN jsonb_build_object(
    'business_profile', COALESCE(v_biz.value_json, '{}'::jsonb),
    'gst_summary', jsonb_build_object(
      'origin_state', COALESCE(v_gst.value_json ->> 'origin_state', ''),
      'is_gst_registered', COALESCE((v_gst.value_json ->> 'is_gst_registered')::boolean, FALSE),
      'tax_inclusive', COALESCE((v_gst.value_json ->> 'tax_inclusive')::boolean, TRUE),
      'demo_mode', COALESCE((v_gst.value_json ->> 'demo_mode')::boolean, TRUE)
    ),
    'live_razorpay_enabled', COALESCE((v_ship.value_json ->> 'live_razorpay_enabled')::boolean, FALSE)
  );
END;
$$;

-- Restrict privileged backend RPCs strictly to service_role (Edge Functions)
REVOKE ALL ON FUNCTION public.backend_issue_order_invoice(UUID) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.backend_confirm_razorpay_payment(JSONB) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.backend_mark_razorpay_payment_failed(JSONB) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.backend_record_razorpay_refund(JSONB) FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION public.backend_issue_order_invoice(UUID) TO service_role;
GRANT EXECUTE ON FUNCTION public.backend_confirm_razorpay_payment(JSONB) TO service_role;
GRANT EXECUTE ON FUNCTION public.backend_mark_razorpay_payment_failed(JSONB) TO service_role;
GRANT EXECUTE ON FUNCTION public.backend_record_razorpay_refund(JSONB) TO service_role;

REVOKE ALL ON FUNCTION public.storefront_get_public_business_info() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.storefront_get_public_business_info() TO anon, authenticated;

-- ----------------------------------------------------------------------------
-- 6. EXPAND storefront_place_order PAYMENT METHOD SUPPORT TO INCLUDE 'razorpay'
--    (Preserves all existing COD, Manual UPI & Wholesale behaviors identically)
-- ----------------------------------------------------------------------------
DO $$
DECLARE
  v_def TEXT;
  v_new TEXT;
BEGIN
  v_def := pg_get_functiondef('public.storefront_place_order(jsonb)'::regprocedure);
  IF position('razorpay_manual_upi' IN v_def) > 0 AND position('''razorpay''' IN v_def) = 0 THEN
    v_new := replace(
      v_def,
      'IF v_method NOT IN (''cod'', ''razorpay_manual_upi'') THEN',
      'IF v_method NOT IN (''cod'', ''razorpay_manual_upi'', ''razorpay'', ''razorpay_test'') THEN'
    );
    v_new := replace(
      v_new,
      'IF v_method = ''razorpay_manual_upi'' THEN',
      'IF v_method IN (''razorpay_manual_upi'', ''razorpay'', ''razorpay_test'') THEN'
    );
    EXECUTE v_new;
  END IF;
END;
$$;

-- Schema version stamp
INSERT INTO public.schema_versions (version, description)
VALUES ('4.0.0-step8-payments-gst', 'Step 8: Razorpay order/payment/webhook tables, server verification & refund RPCs, invoice snapshots, and business settings')
ON CONFLICT (version) DO NOTHING;

COMMIT;
