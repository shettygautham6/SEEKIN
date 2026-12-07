import { serve } from "https://deno.land/std@0.224.0/http/server.ts";
import {
  getRazorpayCredentials,
  getSupabaseAdmin,
  hmacSha256Hex,
  jsonResponse,
  sendOrderEmailIfConfigured,
  sha256Hex,
  timingSafeEqualHex,
} from "../_shared/razorpay.ts";

serve(async (req) => {
  if (req.method !== "POST") return jsonResponse({ error: "Method not allowed" }, 405);

  try {
    const webhookSecret = (Deno.env.get("RAZORPAY_WEBHOOK_SECRET") || "").trim();
    if (!webhookSecret) return jsonResponse({ error: "RAZORPAY_WEBHOOK_SECRET not configured" }, 500);

    const rawBody = await req.text();
    const signature = req.headers.get("x-razorpay-signature") || "";
    const expectedSig = await hmacSha256Hex(webhookSecret, rawBody);
    if (!timingSafeEqualHex(expectedSig, signature)) {
      return jsonResponse({ error: "Invalid webhook signature" }, 401);
    }

    const payload = JSON.parse(rawBody);
    const eventType = String(payload?.event || "unknown");
    const payEntity = payload?.payload?.payment?.entity;
    const refundEntity = payload?.payload?.refund?.entity;
    const rpOrderId = payEntity?.order_id || payload?.payload?.order?.entity?.id || null;
    const rpPayId = payEntity?.id || refundEntity?.payment_id || null;
    const eventId = req.headers.get("x-razorpay-event-id") || (await sha256Hex(rawBody));

    const sbAdmin = getSupabaseAdmin();
    const { data: insertedEvent } = await sbAdmin
      .from("webhook_events")
      .upsert(
        {
          provider: "razorpay",
          event_id: eventId,
          event_type: eventType,
          razorpay_order_id: rpOrderId,
          razorpay_payment_id: rpPayId,
          signature_verified: true,
          processing_status: "received",
          payload_json: payload,
        },
        { onConflict: "event_id", ignoreDuplicates: true }
      )
      .select("id")
      .maybeSingle();

    if (!insertedEvent) {
      return jsonResponse({ ok: true, duplicate: true, event_id: eventId }, 200);
    }

    const { isTestMode } = getRazorpayCredentials();

    if ((eventType === "payment.captured" || eventType === "order.paid") && rpOrderId && rpPayId) {
      const { data: mappedRp } = await sbAdmin
        .from("razorpay_orders")
        .select("order_id, order_number:orders(order_number)")
        .eq("razorpay_order_id", rpOrderId)
        .maybeSingle();

      if (mappedRp?.order_id) {
        const { data: confirmRes, error: confirmErr } = await sbAdmin.rpc("backend_confirm_razorpay_payment", {
          p_payload: {
            order_id: mappedRp.order_id,
            razorpay_order_id: rpOrderId,
            razorpay_payment_id: rpPayId,
            amount_paise: Number(payEntity?.amount || 0),
            currency: payEntity?.currency || "INR",
            method_detail: payEntity?.method || "razorpay",
            provider_status: payEntity?.status || "captured",
            source: `webhook:${eventType}`,
            is_test_mode: isTestMode,
            raw_payload: payload,
          },
        });
        if (confirmErr) throw new Error(confirmErr.message);

        if (!confirmRes?.duplicate && confirmRes?.order_number) {
          await sendOrderEmailIfConfigured(sbAdmin, {
            orderId: mappedRp.order_id,
            orderNumber: confirmRes.order_number,
            subject: `Payment Confirmed: ${confirmRes.order_number} — SNEAKIN`,
            summaryText: `Webhook payment verification succeeded for order ${confirmRes.order_number} (${rpPayId}).`,
          });
        }
      }
    } else if (eventType === "payment.failed" && rpOrderId) {
      const { data: mappedRp } = await sbAdmin
        .from("razorpay_orders")
        .select("order_id")
        .eq("razorpay_order_id", rpOrderId)
        .maybeSingle();
      if (mappedRp?.order_id) {
        await sbAdmin.rpc("backend_mark_razorpay_payment_failed", {
          p_payload: {
            order_id: mappedRp.order_id,
            razorpay_order_id: rpOrderId,
            razorpay_payment_id: rpPayId,
            status: "failed",
            error_code: payEntity?.error_code || "WEBHOOK_FAILED",
            error_description: payEntity?.error_description || "Payment failed at Razorpay",
            raw_payload: payload,
          },
        });
      }
    } else if (eventType === "refund.processed" && refundEntity?.id && rpPayId) {
      const { data: payRec } = await sbAdmin
        .from("payment_records")
        .select("id")
        .eq("razorpay_payment_id", rpPayId)
        .maybeSingle();
      if (payRec?.id) {
        await sbAdmin.rpc("backend_record_razorpay_refund", {
          p_payload: {
            payment_id: payRec.id,
            razorpay_refund_id: refundEntity.id,
            amount_paise: Number(refundEntity.amount || 0),
            provider_status: refundEntity.status || "processed",
            reason: "Razorpay webhook refund.processed",
          },
        });
      }
    }

    await sbAdmin
      .from("webhook_events")
      .update({ processing_status: "processed", processed_at: new Date().toISOString() })
      .eq("event_id", eventId);

    return jsonResponse({ ok: true, event_id: eventId, event_type: eventType }, 200);
  } catch (err) {
    return jsonResponse({ error: err instanceof Error ? err.message : "Webhook processing error" }, 500);
  }
});
