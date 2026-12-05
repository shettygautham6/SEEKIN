import { callRpc, formatDbError, requireClient, runQuery } from "./adminApi.js";

export async function fetchHomePayload() {
  return callRpc("storefront_get_home_payload");
}

export async function browseProducts(params = {}) {
  return callRpc("storefront_browse_products", { p_params: params });
}

export async function fetchProductDetail(slug) {
  return callRpc("storefront_get_product_detail", { p_slug: slug });
}

export async function checkPincode(pincode) {
  return callRpc("storefront_check_pincode", { p_pincode: pincode });
}

export async function resolveVariants(variantIds = []) {
  if (!variantIds.length) return [];
  return callRpc("storefront_resolve_variants", { p_variant_ids: variantIds });
}

export async function fetchPublicOffers() {
  return callRpc("storefront_get_public_offers");
}

export async function syncServerCart(items = [], mode = "merge") {
  return callRpc("storefront_sync_cart", { p_guest_items: items, p_mode: mode });
}

export async function syncServerWishlist(items = [], mode = "merge") {
  return callRpc("storefront_sync_wishlist", { p_guest_items: items, p_mode: mode });
}

export async function quoteCheckout(payload) {
  return callRpc("storefront_quote_checkout", { p_payload: payload });
}

export async function placeStorefrontOrder(payload) {
  return callRpc("storefront_place_order", { p_payload: payload });
}

export async function submitManualUpiProof(payload) {
  return callRpc("storefront_submit_manual_upi_proof", { p_payload: payload });
}

export async function lookupGuestOrder(orderNumber, accessToken) {
  return callRpc("storefront_lookup_guest_order", {
    p_order_number: orderNumber,
    p_access_token: accessToken,
  });
}

export async function cancelCustomerOrder(orderId, reason, guestAccessToken = null) {
  return callRpc("storefront_cancel_order", {
    p_order_id: orderId,
    p_reason: reason,
    p_guest_access_token: guestAccessToken,
  });
}

export async function requestCustomerReturn({ orderId, returnType, reason, items, guestAccessToken = null }) {
  return callRpc("storefront_request_return", {
    p_order_id: orderId,
    p_return_type: returnType,
    p_reason: reason,
    p_items: items,
    p_guest_access_token: guestAccessToken,
  });
}

export async function submitCustomerReview({ productId, rating, title, body }) {
  return callRpc("storefront_submit_review", {
    p_product_id: productId,
    p_rating: rating,
    p_title: title,
    p_body: body,
  });
}

export async function ensureCustomerAccount() {
  return callRpc("storefront_ensure_customer_profile");
}

export async function fetchMyCustomerProfile(userId) {
  const sb = requireClient();
  await ensureCustomerAccount();
  const [profile, customer, b2b] = await Promise.all([
    runQuery(sb.from("profiles").select("*").eq("id", userId).single()),
    runQuery(sb.from("customers").select("*").eq("profile_id", userId).single()),
    runQuery(sb.from("business_accounts").select("*").maybeSingle()),
  ]);
  return { profile, customer, b2b };
}

export async function updateMyCustomerProfile({ userId, customerId, fullName, phone, marketingConsent, preferredTheme, preferredLocale }) {
  const sb = requireClient();
  await Promise.all([
    runQuery(
      sb
        .from("profiles")
        .update({ full_name: fullName, phone: phone || null, preferred_theme: preferredTheme, preferred_locale: preferredLocale })
        .eq("id", userId)
    ),
    runQuery(
      sb
        .from("customers")
        .update({ full_name: fullName, phone: phone || null, marketing_consent: Boolean(marketingConsent) })
        .eq("id", customerId)
    ),
  ]);
}

export async function fetchMyAddresses() {
  const sb = requireClient();
  await ensureCustomerAccount();
  return runQuery(sb.from("addresses").select("*").order("is_default", { ascending: false }).order("created_at", { ascending: false }));
}

export async function saveCustomerAddress({ id, customerId, values }) {
  const sb = requireClient();
  if (values.is_default) {
    await runQuery(sb.from("addresses").update({ is_default: false }).eq("customer_id", customerId));
  }
  if (id) {
    return runQuery(sb.from("addresses").update(values).eq("id", id));
  }
  return runQuery(sb.from("addresses").insert({ ...values, customer_id: customerId }));
}

export async function deleteCustomerAddress(id) {
  const sb = requireClient();
  return runQuery(sb.from("addresses").delete().eq("id", id));
}

export async function fetchMyOrders() {
  const sb = requireClient();
  await ensureCustomerAccount();
  return runQuery(
    sb
      .from("orders")
      .select("id, order_number, order_status, payment_status, fulfilment_status, total_paise, is_demo_order, reservation_expires_at, created_at")
      .order("created_at", { ascending: false })
  );
}

export async function fetchMyOrderDetail(orderId) {
  const sb = requireClient();
  const [order, items, addresses, payments, submissions, history, shipments, invoices, returns] =
    await Promise.all([
      runQuery(sb.from("orders").select("*").eq("id", orderId).single()),
      runQuery(sb.from("order_items").select("*").eq("order_id", orderId)),
      runQuery(sb.from("order_addresses").select("*").eq("order_id", orderId)),
      runQuery(sb.from("payment_records").select("*").eq("order_id", orderId).order("recorded_at", { ascending: false })),
      runQuery(sb.from("manual_payment_submissions").select("*").eq("order_id", orderId).order("attempt_number", { ascending: false })),
      runQuery(sb.from("order_status_history").select("*").eq("order_id", orderId).order("created_at", { ascending: true })),
      runQuery(sb.from("shipments").select("*, tracking_events(*)").eq("order_id", orderId)),
      runQuery(sb.from("invoices").select("*, invoice_items(*)").eq("order_id", orderId)),
      runQuery(sb.from("returns").select("*, return_items(*)").eq("order_id", orderId)),
    ]);
  return { order, items, addresses, payments, submissions, history, shipments, invoices, returns };
}

const ALLOWED_PROOF_MIME = new Set(["image/jpeg", "image/png", "image/webp", "application/pdf"]);
const MAX_PROOF_BYTES = 5 * 1024 * 1024;

export async function uploadManualUpiProofFile(userId, orderId, file) {
  const sb = requireClient();
  if (!userId) throw new Error("Sign in to upload screenshot files; guests can submit UTR reference.");
  if (!ALLOWED_PROOF_MIME.has(file.type)) {
    throw new Error("Only JPEG, PNG, WebP, or PDF proof files are supported.");
  }
  if (file.size > MAX_PROOF_BYTES) {
    throw new Error("Proof file exceeds 5 MB limit.");
  }
  const safeName = file.name.replace(/[^a-zA-Z0-9._-]/g, "_");
  const path = `payment-proofs/${userId}/${orderId}/${Date.now()}-${safeName}`;
  const { error } = await sb.storage.from("private-documents").upload(path, file, {
    contentType: file.type,
    upsert: false,
  });
  if (error) throw new Error(formatDbError(error));
  return path;
}
