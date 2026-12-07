import { serve } from "https://deno.land/std@0.224.0/http/server.ts";
import {
  authorizeOrderCaller,
  buildCorsHeaders,
  getRazorpayCredentials,
  getSupabaseAdmin,
  hmacSha256Hex,
  jsonResponse,
  sendOrderEmailIfConfigured,
  timingSafeEqualHex,
} from "../_shared/razorpay.ts";

serve(async (req) => {
  const cors = buildCorsHeaders(req);
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });

  try {
    const body = await req.json();
    const orderId = String(body?.order_id || "").trim();
    const guestToken = body?.guest_access_token ? String(body.guest_access_token) : null;
    if (!orderId) return jsonResponse({ error: "order_id is required" }, 400, cors);

    const sbAdmin = getSupabaseAdmin();
    const { data: order, error: ordErr } = await sbAdmin
      .from("orders")
      .select("id, order_number, customer_id, total_paise, currency, order_status, payment_status, guest_access_token_hash")
      .eq("id", orderId)
      .single();

    if (ordErr || !order) return jsonResponse({ error: "Order not found" }, 404, cors);
    await authorizeOrderCaller(sbAdmin, req, order, guestToken);

    if (body?.action === "failed" || body?.action === "cancelled") {
      const { data: failRes, error: failErr } = await sbAdmin.rpc("backend_mark_razorpay_payment_failed", {
        p_payload: {
          order_id: order.id,
          razorpay_order_id: body?.razorpay_order_id || null,
          razorpay_payment_id: body?.razorpay_payment_id || null,
          status: body.action,
          error_code: body?.error_code || null,
          error_description: body?.error_description || null,
          raw_payload: body,
        },
      });
      if (failErr) throw new Error(failErr.message);
      return jsonResponse(failRes, 200, cors);
    }

    const rzpOrderId = String(body?.razorpay_order_id || "").trim();
    const rzpPayId = String(body?.razorpay_payment_id || "").trim();
    const rzpSig = String(body?.razorpay_signature || "").trim();
    if (!rzpOrderId || !rzpPayId || !rzpSig) {
      return jsonResponse({ error: "Missing razorpay_order_id, razorpay_payment_id, or razorpay_signature" }, 400, cors);
    }

    const { data: mappedRp } = await sbAdmin
      .from("razorpay_orders")
      .select("order_id, amount_paise")
      .eq("razorpay_order_id", rzpOrderId)
      .maybeSingle();

    if (!mappedRp || mappedRp.order_id !== order.id) {
      return jsonResponse({ error: "Razorpay order mapping mismatch" }, 400, cors);
    }

    const { keySecret, authHeader, isTestMode } = getRazorpayCredentials();
    const expectedSig = await hmacSha256Hex(keySecret, `${rzpOrderId}|${rzpPayId}`);
    if (!timingSafeEqualHex(expectedSig, rzpSig)) {
      await sbAdmin.from("payment_attempts").insert({
        order_id: order.id,
        customer_id: order.customer_id,
        razorpay_order_id: rzpOrderId,
        razorpay_payment_id: rzpPayId,
        amount_paise: Number(order.total_paise),
        status: "verification_failed",
        error_code: "SIGNATURE_MISMATCH",
        error_description: "Razorpay HMAC signature mismatch",
      });
      return jsonResponse({ error: "Invalid payment signature" }, 401, cors);
    }

    // Authoritative server fetch from Razorpay API
    const payRes = await fetch(`https://api.razorpay.com/v1/payments/${encodeURIComponent(rzpPayId)}`, {
      headers: { Authorization: authHeader },
    });
    const payData = await payRes.json();
    if (!payRes.ok || !payData?.id) {
      return jsonResponse({ error: payData?.error?.description || "Unable to fetch Razorpay payment details" }, 502, cors);
    }

    if (
      payData.order_id !== rzpOrderId ||
      Number(payData.amount) !== Number(order.total_paise) ||
      String(payData.currency || "").toUpperCase() !== "INR" ||
      !["authorized", "captured"].includes(String(payData.status || "").toLowerCase())
    ) {
      await sbAdmin.rpc("backend_mark_razorpay_payment_failed", {
        p_payload: {
          order_id: order.id,
          razorpay_order_id: rzpOrderId,
          razorpay_payment_id: rzpPayId,
          status: "failed",
          error_code: "AMOUNT_OR_STATUS_MISMATCH",
          error_description: `Provider status=${payData.status}, amount=${payData.amount}`,
          raw_payload: payData,
        },
      });
      return jsonResponse({ error: "Payment amount, currency, or provider status failed server validation" }, 400, cors);
    }

    const { data: confirmRes, error: confirmErr } = await sbAdmin.rpc("backend_confirm_razorpay_payment", {
      p_payload: {
        order_id: order.id,
        razorpay_order_id: rzpOrderId,
        razorpay_payment_id: rzpPayId,
        amount_paise: Number(payData.amount),
        currency: payData.currency,
        method_detail: payData.method || "razorpay",
        provider_status: payData.status,
        source: "checkout_verify",
        is_test_mode: isTestMode,
        raw_payload: payData,
      },
    });
    if (confirmErr) throw new Error(confirmErr.message);

    if (!confirmRes?.duplicate) {
      await sendOrderEmailIfConfigured(sbAdmin, {
        orderId: order.id,
        orderNumber: order.order_number,
        subject: `Order Confirmed: ${order.order_number} — SNEAKIN`,
        summaryText: `Your payment (${rzpPayId}) was verified cleanly and order ${order.order_number} is now confirmed.`,
      });
    }

    return jsonResponse(confirmRes, 200, cors);
  } catch (err) {
    const msg = err instanceof Error ? err.message : "Verification error";
    const status = msg === "Unauthorized order access" ? 403 : 400;
    return jsonResponse({ error: msg }, status, cors);
  }
});
