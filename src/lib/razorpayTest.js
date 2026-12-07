import { supabase } from "./supabase.js";

/**
 * Razorpay client helper supporting both:
 *   1. Secure backend-verified Razorpay Gateway (Edge Functions: create-razorpay-order & verify-razorpay-payment)
 *   2. Academic Test-Mode Sandbox simulation when live/backend gateway is not active.
 *
 * NEVER reads or bundles RAZORPAY_KEY_SECRET or RAZORPAY_WEBHOOK_SECRET in client code.
 */

export function getRazorpayTestKey() {
  const raw = String(import.meta.env?.VITE_RAZORPAY_TEST_KEY_ID || "").trim();
  if (!raw || !raw.startsWith("rzp_test_")) return "";
  return raw;
}

export function getRazorpayPublicKey({ liveEnabled = false } = {}) {
  if (liveEnabled) {
    const liveKey = String(import.meta.env?.VITE_RAZORPAY_LIVE_KEY_ID || "").trim();
    if (liveKey.startsWith("rzp_live_")) return liveKey;
  }
  return getRazorpayTestKey();
}

export function isRazorpayTestConfigured() {
  return Boolean(getRazorpayTestKey());
}

export function loadRazorpayCheckoutScript() {
  if (typeof window === "undefined") return Promise.resolve(false);
  if (window.Razorpay) return Promise.resolve(true);
  return new Promise((resolve) => {
    const script = document.createElement("script");
    script.src = "https://checkout.razorpay.com/v1/checkout.js";
    script.async = true;
    script.onload = () => resolve(true);
    script.onerror = () => resolve(false);
    document.body.appendChild(script);
  });
}

export function createSimulatedRazorpayTestPayment(orderNumber) {
  const suffix = Math.random().toString(36).slice(2, 10).toUpperCase();
  return {
    razorpay_payment_id: `pay_TEST_${suffix}`,
    razorpay_order_id: `order_TEST_${orderNumber || suffix}`,
    simulated: true,
  };
}

export function validateRazorpayPaymentSummary(order, payment) {
  if (!order || !payment) return { valid: false, reason: "Missing order or payment payload" };
  if (Number(payment.amount) !== Number(order.total_paise)) {
    return { valid: false, reason: "Amount mismatch against order total" };
  }
  if (String(payment.currency || "").toUpperCase() !== "INR") {
    return { valid: false, reason: "Unsupported currency" };
  }
  if (!["authorized", "captured"].includes(String(payment.status || "").toLowerCase())) {
    return { valid: false, reason: "Payment status is not authorized or captured" };
  }
  return { valid: true };
}

export async function createRazorpayOrderViaEdge({ orderId, guestAccessToken = null }) {
  if (!supabase) throw new Error("Supabase client unavailable");
  const { data, error } = await supabase.functions.invoke("create-razorpay-order", {
    body: { order_id: orderId, guest_access_token: guestAccessToken },
  });
  if (error) throw new Error(error.message || "Failed to initialize Razorpay order");
  if (data?.error) throw new Error(data.error);
  return data;
}

export async function verifyRazorpayPaymentViaEdge(payload) {
  if (!supabase) throw new Error("Supabase client unavailable");
  const { data, error } = await supabase.functions.invoke("verify-razorpay-payment", {
    body: payload,
  });
  if (error) throw new Error(error.message || "Payment verification failed");
  if (data?.error) throw new Error(data.error);
  return data;
}

export async function triggerRazorpayRefundViaEdge({ paymentId, amountPaise, reason }) {
  if (!supabase) throw new Error("Supabase client unavailable");
  const { data, error } = await supabase.functions.invoke("admin-process-razorpay-refund", {
    body: { payment_id: paymentId, amount_paise: amountPaise, reason },
  });
  if (error) throw new Error(error.message || "Refund processing failed");
  if (data?.error) throw new Error(data.error);
  return data;
}
