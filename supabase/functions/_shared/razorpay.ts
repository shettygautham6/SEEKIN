import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";

export function buildCorsHeaders(req: Request): Record<string, string> {
  const origin = req.headers.get("origin") || "";
  const configured = (Deno.env.get("APP_URL") || "").trim().replace(/\/+$/, "");
  const extra = (Deno.env.get("ALLOWED_ORIGINS") || "")
    .split(",")
    .map((s) => s.trim().replace(/\/+$/, ""))
    .filter(Boolean);
  const allowed = new Set(
    [configured, ...extra, "http://localhost:5173", "http://127.0.0.1:5173", "http://localhost:5174"].filter(Boolean)
  );
  const allowOrigin = origin && allowed.has(origin) ? origin : configured || origin || "*";
  return {
    "Access-Control-Allow-Origin": allowOrigin,
    "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type, x-razorpay-signature, x-razorpay-event-id",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Vary": "Origin",
  };
}

export function jsonResponse(body: unknown, status = 200, cors: Record<string, string> = {}) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json", ...cors },
  });
}

export function getCanonicalBackendAppUrl(): string {
  const url = (Deno.env.get("APP_URL") || Deno.env.get("SITE_URL") || "").trim().replace(/\/+$/, "");
  return /^https?:\/\//i.test(url) ? url : "";
}

export function getSupabaseAdmin() {
  const url = Deno.env.get("SUPABASE_URL") || "";
  const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || "";
  if (!url || !key) throw new Error("Missing SUPABASE_URL or SUPABASE_SERVICE_ROLE_KEY");
  return createClient(url, key, { auth: { persistSession: false } });
}

export function getRazorpayCredentials() {
  const keyId = (Deno.env.get("RAZORPAY_KEY_ID") || "").trim();
  const keySecret = (Deno.env.get("RAZORPAY_KEY_SECRET") || "").trim();
  if (!keyId || !keySecret) {
    throw new Error("Razorpay backend credentials (RAZORPAY_KEY_ID / RAZORPAY_KEY_SECRET) are not configured");
  }
  return {
    keyId,
    keySecret,
    isTestMode: keyId.startsWith("rzp_test_"),
    authHeader: `Basic ${btoa(`${keyId}:${keySecret}`)}`,
  };
}

export async function hmacSha256Hex(secret: string, message: string): Promise<string> {
  const enc = new TextEncoder();
  const key = await crypto.subtle.importKey(
    "raw",
    enc.encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"]
  );
  const sig = await crypto.subtle.sign("HMAC", key, enc.encode(message));
  return [...new Uint8Array(sig)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

export async function sha256Hex(message: string): Promise<string> {
  const buf = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(message));
  return [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

export function timingSafeEqualHex(a: string, b: string): boolean {
  const left = a.trim().toLowerCase();
  const right = b.trim().toLowerCase();
  if (left.length === 0 || left.length !== right.length) return false;
  let diff = 0;
  for (let i = 0; i < left.length; i += 1) {
    diff |= left.charCodeAt(i) ^ right.charCodeAt(i);
  }
  return diff === 0;
}

export function decodeJwtPayload(jwt: string): Record<string, unknown> | null {
  try {
    const rawSegment = jwt.split(".")[1] || "";
    if (!rawSegment) return null;
    const base64 = rawSegment.replace(/-/g, "+").replace(/_/g, "/");
    const padded = base64.padEnd(Math.ceil(base64.length / 4) * 4, "=");
    return JSON.parse(atob(padded)) as Record<string, unknown>;
  } catch {
    return null;
  }
}

export function escapeHtml(value: unknown): string {
  return String(value ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#39;");
}

export async function authorizeOrderCaller(
  sbAdmin: ReturnType<typeof createClient>,
  req: Request,
  order: Record<string, unknown>,
  guestAccessToken?: string | null
): Promise<{ userId: string | null }> {
  const authHeader = req.headers.get("authorization") || "";
  if (authHeader.startsWith("Bearer ")) {
    const jwt = authHeader.slice(7).trim();
    if (jwt) {
      const { data: userData } = await sbAdmin.auth.getUser(jwt);
      const uid = userData?.user?.id || null;
      if (uid && order.customer_id) {
        const { data: cust } = await sbAdmin
          .from("customers")
          .select("id, profile_id")
          .eq("id", order.customer_id)
          .maybeSingle();
        if (cust?.profile_id === uid) {
          return { userId: uid };
        }
      }
    }
  }

  if (guestAccessToken && typeof order.guest_access_token_hash === "string") {
    const incomingHash = await sha256Hex(guestAccessToken.trim());
    if (timingSafeEqualHex(incomingHash, order.guest_access_token_hash)) {
      return { userId: null };
    }
  }

  throw new Error("Unauthorized order access");
}

export async function sendOrderEmailIfConfigured(
  sbAdmin: ReturnType<typeof createClient>,
  params: { orderId: string; orderNumber: string; subject: string; summaryText: string }
) {
  const resendKey = (Deno.env.get("RESEND_API_KEY") || "").trim();
  const appUrl = getCanonicalBackendAppUrl();

  const [{ data: order }, { data: notifCfg }] = await Promise.all([
    sbAdmin.from("orders").select("id, order_number, customer_id, customers(email, full_name)").eq("id", params.orderId).maybeSingle(),
    sbAdmin.from("settings").select("value_json").eq("key", "notification_config").maybeSingle(),
  ]);

  const customer = Array.isArray(order?.customers) ? order.customers[0] : order?.customers;
  const recipientEmail = customer?.email;
  const senderEmail = (
    notifCfg?.value_json?.sender_email ||
    Deno.env.get("SENDER_EMAIL") ||
    Deno.env.get("RESEND_FROM_EMAIL") ||
    ""
  ).trim();
  const senderName = (notifCfg?.value_json?.sender_name || "SNEAKIN Orders").trim();

  if (!resendKey || !recipientEmail || !senderEmail) {
    return { sent: false, reason: "Email transport or sender not configured; recorded in-app notification." };
  }

  const fromHeader = senderEmail.includes("<") && senderEmail.includes(">")
    ? senderEmail
    : `${senderName} <${senderEmail}>`;
  const orderUrl = appUrl ? `${appUrl}/account/orders/${params.orderId}` : `/account/orders/${params.orderId}`;
  const trackUrl = appUrl ? `${appUrl}/track-order` : `/track-order`;

  const res = await fetch("https://api.resend.com/emails", {
    method: "POST",
    headers: {
      Authorization: `Bearer ${resendKey}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      from: fromHeader,
      to: [recipientEmail],
      subject: params.subject,
      html: `<p>Hi ${escapeHtml(customer?.full_name || "Customer")},</p><p>${escapeHtml(params.summaryText)}</p><p><a href="${escapeHtml(orderUrl)}">View Order & Invoice</a> • <a href="${escapeHtml(trackUrl)}">Track Order</a></p>`,
    }),
  });
  return { sent: res.ok, status: res.status };
}
