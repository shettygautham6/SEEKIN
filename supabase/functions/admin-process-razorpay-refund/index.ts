import { serve } from "https://deno.land/std@0.224.0/http/server.ts";
import {
  buildCorsHeaders,
  getRazorpayCredentials,
  getSupabaseAdmin,
  jsonResponse,
  sendOrderEmailIfConfigured,
} from "../_shared/razorpay.ts";

serve(async (req) => {
  const cors = buildCorsHeaders(req);
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });

  try {
    const authHeader = req.headers.get("authorization") || "";
    const jwt = authHeader.startsWith("Bearer ") ? authHeader.slice(7).trim() : "";
    if (!jwt) return jsonResponse({ error: "Missing owner authorization header" }, 401, cors);

    // Check AAL2 MFA claim from verified JWT payload
    const claims = JSON.parse(atob(jwt.split(".")[1] || ""));
    if (claims?.aal !== "aal2") {
      return jsonResponse({ error: "Owner TOTP MFA (aal2) verification is required for refunds" }, 403, cors);
    }

    const sbAdmin = getSupabaseAdmin();
    const { data: userData } = await sbAdmin.auth.getUser(jwt);
    const uid = userData?.user?.id;
    if (!uid) return jsonResponse({ error: "Invalid session" }, 401, cors);

    const { data: ownerRole } = await sbAdmin
      .from("user_roles")
      .select("roles!inner(code)")
      .eq("user_id", uid);
    const isOwner = (ownerRole || []).some((r: { roles?: { code?: string } }) => r.roles?.code === "owner");
    if (!isOwner) return jsonResponse({ error: "Only Store Owner can trigger Razorpay refunds" }, 403, cors);

    const body = await req.json();
    const paymentId = String(body?.payment_id || "").trim();
    const amountPaise = Number(body?.amount_paise || 0);
    const reason = String(body?.reason || "Owner approved refund").trim();
    if (!paymentId || !Number.isInteger(amountPaise) || amountPaise <= 0) {
      return jsonResponse({ error: "Valid payment_id and positive integer amount_paise required" }, 400, cors);
    }

    const { data: payRec } = await sbAdmin
      .from("payment_records")
      .select("id, order_id, razorpay_payment_id, amount_paise, status, orders(order_number)")
      .eq("id", paymentId)
      .single();

    if (!payRec?.razorpay_payment_id) {
      return jsonResponse({ error: "Payment does not have an associated Razorpay Payment ID" }, 400, cors);
    }

    const { authHeader: rzpAuth } = getRazorpayCredentials();
    const rzpRes = await fetch(
      `https://api.razorpay.com/v1/payments/${encodeURIComponent(payRec.razorpay_payment_id)}/refund`,
      {
        method: "POST",
        headers: { Authorization: rzpAuth, "Content-Type": "application/json" },
        body: JSON.stringify({ amount: amountPaise, notes: { reason, order_id: payRec.order_id } }),
      }
    );
    const rzpData = await rzpRes.json();
    if (!rzpRes.ok || !rzpData?.id) {
      return jsonResponse({ error: rzpData?.error?.description || "Razorpay refund API error" }, 502, cors);
    }

    const { data: recRes, error: recErr } = await sbAdmin.rpc("backend_record_razorpay_refund", {
      p_payload: {
        payment_id: payRec.id,
        razorpay_refund_id: rzpData.id,
        amount_paise: amountPaise,
        provider_status: rzpData.status || "processed",
        reason,
        actor_id: uid,
      },
    });
    if (recErr) throw new Error(recErr.message);

    const ordNum = (Array.isArray(payRec.orders) ? payRec.orders[0] : payRec.orders)?.order_number || "";
    if (ordNum) {
      await sendOrderEmailIfConfigured(sbAdmin, {
        orderId: payRec.order_id,
        orderNumber: ordNum,
        subject: `Refund Initiated for Order ${ordNum} — SNEAKIN`,
        summaryText: `A refund (${rzpData.id}) has been processed for your order ${ordNum}.`,
      });
    }

    return jsonResponse({ ...recRes, razorpay_refund_id: rzpData.id }, 200, cors);
  } catch (err) {
    return jsonResponse({ error: err instanceof Error ? err.message : "Refund error" }, 400, cors);
  }
});
