/**
 * Razorpay Test-Mode client helper (STRICTLY rzp_test_* or Academic Demo Simulation).
 * NEVER stores or reads RAZORPAY_KEY_SECRET in browser code, and NEVER permits rzp_live_*.
 */

export function getRazorpayTestKey() {
  const raw = String(import.meta.env?.VITE_RAZORPAY_TEST_KEY_ID || "").trim();
  if (!raw || !raw.startsWith("rzp_test_")) return "";
  return raw;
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
