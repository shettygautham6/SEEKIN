-- ============================================================================
-- SNEAKIN — Advanced Modules Extension Migration (Additive & Non-Destructive)
-- File: sneakin_extensions_upgrade.sql
-- Version: 3.1.0-extensions
-- Purpose:
--   1. Allow 'model_3d' (.glb/.gltf) & 'spin_360' in product_media.media_type
--   2. Allow .glb/.gltf uploads in product-media Storage bucket (up to 20 MB)
--   3. Allow 'razorpay_test' payment method in payment_records & storefront RPCs
--   4. Preserve all existing data, products, orders, customers, and RLS guards
-- ============================================================================

-- 1. Expand product_media.media_type for 3D (.glb/.gltf) & 360° sequences
ALTER TABLE public.product_media DROP CONSTRAINT IF EXISTS product_media_media_type_check;
ALTER TABLE public.product_media
  ADD CONSTRAINT product_media_media_type_check
  CHECK (media_type IN ('image', 'video', 'model_3d', 'spin_360'));

-- 2. Expand product-media bucket MIME types and size limit (20 MB) for 3D GLB/GLTF assets
UPDATE storage.buckets
SET
  file_size_limit = GREATEST(COALESCE(file_size_limit, 10485760), 20971520),
  allowed_mime_types = ARRAY[
    'image/jpeg', 'image/png', 'image/webp', 'image/avif',
    'video/mp4', 'model/gltf-binary', 'model/gltf+json', 'application/octet-stream'
  ]
WHERE id = 'product-media';

-- 3. Expand payment_records.method to include Razorpay Test Mode ('razorpay_test')
ALTER TABLE public.payment_records DROP CONSTRAINT IF EXISTS payment_records_method_check;
ALTER TABLE public.payment_records
  ADD CONSTRAINT payment_records_method_check
  CHECK (method IN ('demo_manual', 'cod', 'bank_transfer', 'upi_demo', 'card_demo', 'razorpay_manual_upi', 'razorpay_test'));

-- 4. Storefront Razorpay Test Mode verification recorder (TEST MODE ONLY — is_demo = TRUE)
CREATE OR REPLACE FUNCTION public.storefront_record_razorpay_test_payment(p_payload JSONB)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_order_id UUID := NULLIF(p_payload ->> 'order_id', '')::uuid;
  v_test_payment_id TEXT := NULLIF(trim(COALESCE(p_payload ->> 'razorpay_payment_id', '')), '');
  v_order RECORD;
  v_pay RECORD;
BEGIN
  IF v_order_id IS NULL OR v_test_payment_id IS NULL THEN
    RAISE EXCEPTION 'order_id and test payment reference are required';
  END IF;
  IF v_test_payment_id !~ '^pay_[A-Za-z0-9_]{6,40}$' THEN
    RAISE EXCEPTION 'Invalid Razorpay test payment reference format';
  END IF;

  SELECT * INTO v_order FROM public.orders WHERE id = v_order_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Order not found';
  END IF;
  IF NOT v_order.is_demo_order THEN
    RAISE EXCEPTION 'Live production orders require verified webhook settlement, not test-mode client confirmation';
  END IF;

  SELECT * INTO v_pay FROM public.payment_records WHERE order_id = v_order_id ORDER BY recorded_at DESC LIMIT 1 FOR UPDATE;
  IF FOUND THEN
    UPDATE public.payment_records
    SET method = 'razorpay_test',
        provider_ref = v_test_payment_id,
        status = 'authorized',
        is_demo = TRUE
    WHERE id = v_pay.id;
  ELSE
    INSERT INTO public.payment_records (order_id, method, provider_ref, amount_paise, status, is_demo)
    VALUES (v_order_id, 'razorpay_test', v_test_payment_id, v_order.total_paise, 'authorized', TRUE);
  END IF;

  UPDATE public.orders
  SET order_status = CASE WHEN order_status = 'pending_payment' THEN 'confirmed' ELSE order_status END,
      payment_status = 'authorized',
      updated_at = NOW()
  WHERE id = v_order_id;

  INSERT INTO public.order_status_history (order_id, from_status, to_status, note)
  VALUES (v_order_id, v_order.order_status, 'confirmed', 'Razorpay Test Mode authorization (' || v_test_payment_id || ')');

  RETURN jsonb_build_object(
    'ok', TRUE,
    'order_id', v_order_id,
    'payment_status', 'authorized',
    'order_status', 'confirmed',
    'provider_ref', v_test_payment_id,
    'is_demo', TRUE
  );
END;
$$;

REVOKE ALL ON FUNCTION public.storefront_record_razorpay_test_payment(JSONB) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.storefront_record_razorpay_test_payment(JSONB) TO anon, authenticated;

-- 5. Schema version stamp
INSERT INTO public.schema_versions (version, description)
VALUES ('3.1.0-extensions', 'Sneakin advanced extensions: 3D/360 product_media types, Storage GLB support, Razorpay test mode')
ON CONFLICT (version) DO NOTHING;
