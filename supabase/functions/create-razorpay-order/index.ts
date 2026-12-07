import { serve } from "https://deno.land/std@0.224.0/http/server.ts";
import {
  authorizeOrderCaller,
  buildCorsHeaders,
  getRazorpayCredentials,
  getSupabaseAdmin,
  jsonResponse,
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

    const { userId } = await authorizeOrderCaller(sbAdmin, req, order, guestToken);

    if (order.payment_status === "captured") {
      return jsonResponse({ error: "Order payment is already captured" }, 409, cors);
    }

    const { data: items } = await sbAdmin
      .from("order_items")
      .select("product_id, variant_id, sku_snapshot, product_title_snapshot, qty, line_total_paise")
      .eq("order_id", order.id);

    // Return existing unpaid Razorpay order if amount matches (safe retry)
    const { data: existingRp } = await sbAdmin
      .from("razorpay_orders")
      .select("razorpay_order_id, amount_paise, currency, status")
      .eq("order_id", order.id)
      .in("status", ["created", "attempted"])
      .order("created_at", { ascending: false })
      .limit(1)
      .maybeSingle();

    const { keyId, authHeader, isTestMode } = getRazorpayCredentials();

    if (existingRp && Number(existingRp.amount_paise) === Number(order.total_paise)) {
      return jsonResponse({
        razorpay_order_id: existingRp.razorpay_order_id,
        amount_paise: existingRp.amount_paise,
        currency: existingRp.currency,
        order_number: order.order_number,
        key_id: keyId,
        is_test_mode: isTestMode,
      }, 200, cors);
    }

    const rzpRes = await fetch("https://api.razorpay.com/v1/orders", {
      method: "POST",
      headers: {
        Authorization: authHeader,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        amount: Number(order.total_paise),
        currency: order.currency || "INR",
        receipt: order.order_number,
        notes: {
          internal_order_id: order.id,
          order_number: order.order_number,
          customer_id: String(order.customer_id || ""),
          user_id: String(userId || "guest"),
        },
      }),
    });

    const rzpData = await rzpRes.json();
    if (!rzpRes.ok || !rzpData?.id) {
      return jsonResponse({ error: rzpData?.error?.description || "Failed to create Razorpay Order" }, 502, cors);
    }

    await sbAdmin.from("razorpay_orders").insert({
      order_id: order.id,
      customer_id: order.customer_id,
      user_id: userId,
      razorpay_order_id: rzpData.id,
      amount_paise: Number(order.total_paise),
      currency: "INR",
      receipt: order.order_number,
      status: "created",
      is_test_mode: isTestMode,
      items_snapshot: items || [],
      notes_json: rzpData.notes || {},
    });

    await sbAdmin.from("payment_records").update({ razorpay_order_id: rzpData.id }).eq("order_id", order.id);

    await sbAdmin.from("payment_attempts").insert({
      order_id: order.id,
      customer_id: order.customer_id,
      user_id: userId,
      razorpay_order_id: rzpData.id,
      method: "razorpay",
      amount_paise: Number(order.total_paise),
      currency: "INR",
      status: "initiated",
    });

    return jsonResponse({
      razorpay_order_id: rzpData.id,
      amount_paise: Number(order.total_paise),
      currency: "INR",
      order_number: order.order_number,
      key_id: keyId,
      is_test_mode: isTestMode,
    }, 200, cors);
  } catch (err) {
    const msg = err instanceof Error ? err.message : "Unexpected error";
    const status = msg === "Unauthorized order access" ? 403 : 400;
    return jsonResponse({ error: msg }, status, cors);
  }
});
